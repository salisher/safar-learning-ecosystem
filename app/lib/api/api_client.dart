import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../auth/token_store.dart';
import 'admin_models.dart';
import 'dashboard_models.dart';
import 'models.dart';

enum ApiErrorKind {
  /// No response at all: offline, DNS, timeout, connection refused.
  network,

  /// 401: no token, a bad or expired token, or a refused OTP code.
  unauthorized,

  /// 403: signed in, but not allowed.
  forbidden,

  /// 422: the server's validation refused the request body.
  validation,

  /// 429: rate limited.
  rateLimited,

  /// 5xx (including 503 "can't send SMS").
  server,

  /// Anything else.
  other,
}

/// One message from a 422 response: where in the request body, and what's wrong.
class FieldError {
  const FieldError(this.path, this.message, {this.type});

  /// The body location without the leading "body", e.g. ["date_of_birth"] or
  /// ["consent", "terms"]. Empty for an error about the body as a whole.
  final List<String> path;
  final String message;
  final String? type;

  /// Parses FastAPI's 422 body: {"detail": [{"loc": [...], "msg": "..."}]} or
  /// {"detail": "..."}.
  static List<FieldError> parse(Object? body) {
    final detail = body is Map ? body['detail'] : null;
    if (detail is String) return [FieldError(const [], detail)];
    if (detail is! List) return const [];
    return [
      for (final d in detail)
        if (d is Map)
          FieldError(
            [
              for (final part in (d['loc'] as List? ?? const []).skip(1))
                part.toString(),
            ],
            (d['msg'] ?? '').toString(),
            type: d['type'] is String ? d['type'] as String : null,
          ),
    ];
  }
}

class ApiException implements Exception {
  const ApiException(
    this.kind, {
    this.statusCode,
    this.fieldErrors = const [],
    this.detail,
  });

  final ApiErrorKind kind;
  final int? statusCode;

  /// For a 422: the server's validation messages. Kept out of [toString], because
  /// a message can quote what was typed.
  final List<FieldError> fieldErrors;

  /// Optional plain-text server reason (e.g. 403/409). Kept out of [toString].
  final String? detail;

  /// Worth retrying later without any change to the request.
  bool get isTransient =>
      kind == ApiErrorKind.network ||
      kind == ApiErrorKind.server ||
      kind == ApiErrorKind.rateLimited;

  // No response body or request data here on purpose: they can hold a phone number,
  // and errors end up in logs (PROJECT.md privacy rule: no personal data in logs).
  @override
  String toString() => 'ApiException(${kind.name}, status $statusCode)';
}

/// Outcome of trying to trade the refresh token for a new pair.
enum RefreshResult {
  /// New tokens are saved (by this call or a concurrent one).
  refreshed,

  /// The server refused the refresh token: the session is over.
  rejected,

  /// No answer (offline, 5xx): try again later, keep the session.
  unavailable,

  /// A session change overtook the request and the replacement was revoked.
  discarded,
}

/// Thin typed wrapper over the backend, and the only owner of the session tokens.
///
/// Authenticated calls read the tokens from [TokenStore] each time. Shortly before
/// the access token expires, or when a call comes back 401, the client trades the
/// refresh token at `POST /auth/refresh` and retries once. Refreshes are serialised:
/// the server rotates the refresh token on every use and treats a replayed one as
/// theft (it signs the user out everywhere), so only one refresh is ever in flight
/// and a caller holding an already-replaced access token just picks up the new one.
/// The session ends only when the server refuses the refresh itself.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required this.tokenStore,
    this.onSessionEnded,
    Dio? dio,
    Duration connectTimeout = const Duration(seconds: 10),
    Duration receiveTimeout = const Duration(seconds: 20),
    this.publicRequestTimeout = const Duration(seconds: 25),
    this.refreshMargin = const Duration(minutes: 10),
    DateTime Function()? now,
  }) : _dio = dio ?? Dio(),
       _now = now ?? DateTime.now {
    _dio.options
      ..baseUrl = baseUrl
      ..connectTimeout = connectTimeout
      ..receiveTimeout = receiveTimeout
      ..sendTimeout = const Duration(seconds: 20)
      ..contentType = Headers.jsonContentType
      ..responseType = ResponseType.json;
  }

  final Dio _dio;
  final TokenStore tokenStore;

  /// Called after the session ended because the server refused the refresh token.
  /// The tokens are already cleared.
  final void Function()? onSessionEnded;

  /// Refresh this long before the access token expires.
  final Duration refreshMargin;
  final Duration publicRequestTimeout;
  final DateTime Function() _now;

  Future<RefreshResult>? _refreshing;
  Future<void>? _storageChanges;
  int _sessionEpoch = 0;

  Future<T> _changeStorage<T>(Future<T> Function() change) {
    final previous = _storageChanges;
    final task = previous == null ? change() : previous.then((_) => change());
    late final Future<void> settled;
    settled = task
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .whenComplete(() {
          if (identical(_storageChanges, settled)) _storageChanges = null;
        });
    _storageChanges = settled;
    return task;
  }

  Dio get dio => _dio;

  Future<OtpRequestResult> requestOtp(String phone) async {
    final data = await _public('/auth/otp/request', {'phone': phone});
    return OtpRequestResult.fromJson(data);
  }

  /// Checks the code and saves the new session's tokens.
  Future<TokenResult> verifyOtp(String phone, String code) async {
    final epoch = _sessionEpoch;
    final data = await _public('/auth/otp/verify', {
      'phone': phone,
      'code': code,
    });
    final tokens = TokenResult.fromJson(data);
    final saved = await _changeStorage(() async {
      if (epoch != _sessionEpoch) return false;
      _sessionEpoch++;
      _refreshing = null;
      await _save(tokens);
      return true;
    });
    if (!saved) {
      unawaited(_revoke(tokens.refreshToken));
      throw const ApiException(ApiErrorKind.unauthorized);
    }
    return tokens;
  }

  /// Ends the session: clears the tokens and revokes the refresh token on the server
  /// (best effort; an offline sign-out still signs out on the device).
  Future<void> logout() async {
    final refreshing = _refreshing;
    _refreshing = null;
    _sessionEpoch++;
    final refreshToken = await _changeStorage(() async {
      final token = (await tokenStore.read())?.refreshToken;
      await tokenStore.clear();
      return token;
    });
    // A rotation finishing after sign-out revokes its replacement itself.
    if (await refreshing != RefreshResult.discarded)
      await _revoke(refreshToken);
  }

  Future<void> _revoke(String? refreshToken) async {
    if (refreshToken == null) return;
    try {
      await _public('/auth/logout', {'refresh_token': refreshToken});
    } on ApiException {
      // Offline or already revoked: nothing more to do here.
    }
  }

  Future<CurrentUser> me() async {
    final data = await _authed((o) => _dio.get('/auth/me', options: o));
    return CurrentUser.fromJson(data);
  }

  Future<StaffDirectoryPage> staffDirectory(StaffDirectoryQuery query) async =>
      StaffDirectoryPage.fromJson(
        await _authed(
          (options) => _dio.get(
            '/admin/staff',
            queryParameters: query.toJson(),
            options: options,
          ),
        ),
      );

  Future<StaffSummary> staffSummary() async => StaffSummary.fromJson(
    await _authed(
      (options) => _dio.get('/admin/staff/summary', options: options),
    ),
  );

  Future<StaffAccount> staffDetails(String id) async => StaffAccount.fromJson(
    await _authed((options) => _dio.get('/admin/staff/$id', options: options)),
  );

  Future<CurrentUser> createStaff(CreateStaffRequest request) async =>
      CurrentUser.fromJson(await postJson('/users', request.toJson()));

  Future<StaffAccount> deactivateStaff(
    String id,
    DeactivateStaffRequest request,
  ) async => StaffAccount.fromJson(
    await postJson('/admin/staff/$id/deactivate', request.toJson()),
  );

  Future<ReviewWorkspace> adminReviewWorkspace() async =>
      ReviewWorkspace.fromJson(
        await _authed(
          (options) => _dio.get('/admin/reviews/queues', options: options),
        ),
      );

  /// `POST /events/batch`. [events] are already in the wire shape (see
  /// `QueuedEvent.toJson`); the client never sends `source`.
  Future<EventBatchResult> postEventBatch(
    List<Map<String, dynamic>> events,
  ) async {
    final data = await postJson('/events/batch', {'events': events});
    return EventBatchResult.fromJson(data);
  }

  /// An authenticated JSON POST, for endpoints without a typed method yet.
  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body, {
    String? idempotencyKey,
  }) => _authed((o) {
    if (idempotencyKey != null) {
      o.headers!['Idempotency-Key'] = idempotencyKey;
    }
    return _dio.post(path, data: body, options: o);
  });

  /// `GET /onboarding/options` (no sign-in needed). [schoolQuery] filters the school
  /// list by name.
  Future<OnboardingOptions> onboardingOptions({String? schoolQuery}) async {
    try {
      final q = schoolQuery?.trim();
      final response = await _dio.get<Map<String, dynamic>>(
        '/onboarding/options',
        queryParameters: {if (q != null && q.isNotEmpty) 'q': q},
      );
      return OnboardingOptions.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  /// `GET /me/children`: the children the signed-in user can see.
  Future<List<ChildSummary>> myChildren() async {
    final data = await _authedList((o) => _dio.get('/me/children', options: o));
    return [
      for (final c in data) ChildSummary.fromJson(c as Map<String, dynamic>),
    ];
  }

  Future<GuardianProfile?> guardianProfile() async {
    try {
      final data = await _authed(
        (o) => _dio.get('/me/guardian-profile', options: o),
      );
      return GuardianProfile.fromJson(data);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Week1Progress> week1Progress(String childId) async =>
      Week1Progress.fromJson(
        await _authed(
          (o) => _dio.get('/children/$childId/week1-progress', options: o),
        ),
      );

  Future<TodaySchedule> today(String childId) async => TodaySchedule.fromJson(
    await _authed((o) => _dio.get('/children/$childId/today', options: o)),
  );

  /// `GET /children/{childId}/plan` — returns `null` when no active plan exists yet (404).
  Future<PracticePlan?> plan(String childId) async {
    try {
      return PracticePlan.fromJson(
        await _authed((o) => _dio.get('/children/$childId/plan', options: o)),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// `GET /catalog/activities/{activity}` — fetches the latest manifest, or a
  /// specific pinned `contentVersion` when resuming an active run.
  Future<ActivityManifest> activityManifest(
    String activity, {
    String? contentVersion,
  }) async => ActivityManifest.fromJson(
    await _authed(
      (o) => _dio.get(
        '/catalog/activities/$activity',
        queryParameters: contentVersion == null
            ? null
            : {'content_version': contentVersion},
        options: o,
      ),
    ),
  );

  Future<List<CareTeamMember>> careTeam(String childId) async => [
    for (final row in await _authedList(
      (o) => _dio.get('/children/$childId/care-team', options: o),
    ))
      CareTeamMember.fromJson(row as Map<String, dynamic>),
  ];

  Future<void> grantCareTeam(String childId, String role, String phone) async {
    await postJson('/children/$childId/care-team', {
      'role': role,
      'phone': phone,
    });
  }

  Future<void> revokeCareTeam(String childId, String grantId) async {
    await _authed(
      (o) => _dio.delete('/children/$childId/care-team/$grantId', options: o),
    );
  }

  Future<void> restoreCareTeam(String childId, String grantId) async {
    await postJson('/children/$childId/care-team/$grantId/restore', const {});
  }

  Future<List<RecentActivity>> recentActivities(String childId) async => [
    for (final row in await _authedList(
      (o) => _dio.get('/children/$childId/recent-activities', options: o),
    ))
      RecentActivity.fromJson(row as Map<String, dynamic>),
  ];

  Future<LearningHistory> learningHistory(
    String childId, {
    int? days,
    int? limit,
  }) async => LearningHistory.fromJson(
    await _authed(
      (o) => _dio.get(
        '/children/$childId/learning-history',
        queryParameters: {'days': ?days, 'limit': ?limit},
        options: o,
      ),
    ),
  );

  Future<List<PracticeAssignment>> assignments(String childId) async => [
    for (final row in await _authedList(
      (o) => _dio.get('/children/$childId/assignments', options: o),
    ))
      PracticeAssignment.fromJson(row as Map<String, dynamic>),
  ];

  Future<List<ActivityManifest>> practiceGames() async => [
    for (final row in await _authedList(
      (o) => _dio.get('/practice-games', options: o),
    ))
      ActivityManifest.fromJson(row as Map<String, dynamic>),
  ];

  Future<void> assignGame(
    String childId,
    String activity,
    DateTime? dueDate,
  ) async {
    await postJson('/children/$childId/assignments', {
      'activity': activity,
      if (dueDate != null)
        'due_date': dueDate.toIso8601String().split('T').first,
    });
  }

  Future<List<TeacherClassSummary>> teacherClasses() async => [
    for (final row in await _authedList(
      (o) => _dio.get('/classes', options: o),
    ))
      TeacherClassSummary.fromJson(row as Map<String, dynamic>),
  ];

  Future<TeacherClassSummary> createTeacherClass(String name) async =>
      TeacherClassSummary.fromJson(await postJson('/classes', {'name': name}));

  Future<TeacherClassDetail> teacherClassDetail(String classId) async =>
      TeacherClassDetail.fromJson(
        await _authed((o) => _dio.get('/classes/$classId', options: o)),
      );

  Future<TeacherClassMember> addClassMember(
    String classId,
    String childId,
  ) async => TeacherClassMember.fromJson(
    await postJson('/classes/$classId/members', {'child_id': childId}),
  );

  Future<void> removeClassMember(String classId, String memberId) async {
    await _authedAny(
      (o) => _dio.delete('/classes/$classId/members/$memberId', options: o),
    );
  }

  Future<ClassAssignmentBatchResult> assignGameToClass(
    String classId, {
    required String activity,
    required List<String> childIds,
    DateTime? dueDate,
    required String idempotencyKey,
  }) async => ClassAssignmentBatchResult.fromJson(
    await postJson('/classes/$classId/assignments', {
      'activity': activity,
      'child_ids': childIds,
      if (dueDate != null)
        'due_date': dueDate.toIso8601String().split('T').first,
    }, idempotencyKey: idempotencyKey),
  );

  Future<List<StaffAuditEntry>> staffUserAudit(String userId) async => [
    for (final row in await _authedList(
      (o) => _dio.get('/users/$userId/audit', options: o),
    ))
      StaffAuditEntry.fromJson(row as Map<String, dynamic>),
  ];

  Future<List<SafetyFlagItem>> safetyFlags({String status = 'open'}) async => [
    for (final row in await _authedList(
      (o) => _dio.get(
        '/safety-flags',
        queryParameters: {'status': status},
        options: o,
      ),
    ))
      SafetyFlagItem.fromJson(row as Map<String, dynamic>),
  ];

  Future<SafetyFlagItem> reviewSafetyFlag(
    String flagId, {
    required String status,
    String? note,
  }) async => SafetyFlagItem.fromJson(
    await _authed(
      (o) => _dio.patch(
        '/safety-flags/$flagId',
        data: {'status': status, 'note': ?note},
        options: o,
      ),
    ),
  );

  Future<List<SupportSignalItem>> supportSignals({
    String status = 'pending_review',
  }) async => [
    for (final row in await _authedList(
      (o) => _dio.get(
        '/support-signals',
        queryParameters: {'status': status},
        options: o,
      ),
    ))
      SupportSignalItem.fromJson(row as Map<String, dynamic>),
  ];

  Future<SupportSignalItem> reviewSupportSignal(
    String signalId, {
    required String status,
  }) async => SupportSignalItem.fromJson(
    await _authed(
      (o) => _dio.patch(
        '/support-signals/$signalId',
        data: {'status': status},
        options: o,
      ),
    ),
  );

  Future<AdminAuditPage> adminAuditEvents({
    String? actionType,
    String? staffUserId,
    String? childId,
    DateTime? dateFrom,
    DateTime? dateTo,
    int limit = 25,
    int offset = 0,
  }) async => AdminAuditPage.fromJson(
    await _authed(
      (o) => _dio.get(
        '/admin/audit-events',
        queryParameters: {
          'action_type': ?actionType,
          'staff_user_id': ?staffUserId,
          'child_id': ?childId,
          if (dateFrom != null)
            'date_from': dateFrom.toIso8601String().split('T').first,
          if (dateTo != null)
            'date_to': dateTo.toIso8601String().split('T').first,
          'limit': limit,
          'offset': offset,
        },
        options: o,
      ),
    ),
  );

  Future<List<ContentVersionItem>> adminContentVersions({
    String? activity,
    String? status,
  }) async => [
    for (final row in await _authedList(
      (o) => _dio.get(
        '/admin/content-versions',
        queryParameters: {'activity': ?activity, 'status': ?status},
        options: o,
      ),
    ))
      ContentVersionItem.fromJson(row as Map<String, dynamic>),
  ];

  Future<ContentVersionItem> createContentDraft({
    required String activity,
    required String contentVersion,
    List<String>? locales,
  }) async => ContentVersionItem.fromJson(
    await postJson('/admin/content-versions', {
      'activity': activity,
      'content_version': contentVersion,
      'locales': ?locales,
    }),
  );

  Future<ContentVersionItem> approveContentVersion(
    String versionId, {
    required String note,
  }) async => ContentVersionItem.fromJson(
    await postJson('/admin/content-versions/$versionId/approve', {
      'note': note,
    }),
  );

  Future<ContentVersionItem> publishContentVersion(String versionId) async =>
      ContentVersionItem.fromJson(
        await postJson('/admin/content-versions/$versionId/publish', const {}),
      );

  Future<List<TeacherAssignmentItem>> teacherAssignments({
    String bucket = 'all',
    String? classId,
    String? activity,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async => [
    for (final row in await _authedList(
      (o) => _dio.get(
        '/teacher/assignments',
        queryParameters: {
          'bucket': bucket,
          'class_id': ?classId,
          'activity': ?activity,
          'date_from': ?dateFrom?.toIso8601String().split('T').first,
          'date_to': ?dateTo?.toIso8601String().split('T').first,
        },
        options: o,
      ),
    ))
      TeacherAssignmentItem.fromJson(row as Map<String, dynamic>),
  ];

  Future<TeacherAssignmentItem> rescheduleTeacherAssignment(
    String assignmentId, {
    DateTime? dueDate,
    String? reason,
  }) async => TeacherAssignmentItem.fromJson(
    await _authed(
      (o) => _dio.patch(
        '/teacher/assignments/$assignmentId',
        data: {
          'due_date': dueDate?.toIso8601String().split('T').first,
          'reason': ?reason,
        },
        options: o,
      ),
    ),
  );

  Future<TeacherAssignmentItem> cancelTeacherAssignment(
    String assignmentId, {
    String? reason,
  }) async => TeacherAssignmentItem.fromJson(
    await postJson('/teacher/assignments/$assignmentId/cancel', {
      'reason': ?reason,
    }),
  );

  Future<PracticeCoverageSummary> teacherPracticeCoverage({
    String? classId,
    String? activity,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async => PracticeCoverageSummary.fromJson(
    await _authed(
      (o) => _dio.get(
        '/teacher/practice-coverage',
        queryParameters: {
          'class_id': ?classId,
          'activity': ?activity,
          if (dateFrom != null)
            'date_from': dateFrom.toIso8601String().split('T').first,
          if (dateTo != null)
            'date_to': dateTo.toIso8601String().split('T').first,
        },
        options: o,
      ),
    ),
  );

  Future<List<PracticeGoalItem>> practiceGoals(
    String childId, {
    String? status,
  }) async => [
    for (final row in await _authedList(
      (o) => _dio.get(
        '/children/$childId/practice-goals',
        queryParameters: {'status': ?status},
        options: o,
      ),
    ))
      PracticeGoalItem.fromJson(row as Map<String, dynamic>),
  ];

  Future<PracticeGoalItem> createPracticeGoal(
    String childId, {
    required String title,
    String? suggestedActivity,
    DateTime? followUpDate,
    String? note,
  }) async => PracticeGoalItem.fromJson(
    await postJson('/children/$childId/practice-goals', {
      'title': title,
      'suggested_activity': ?suggestedActivity,
      if (followUpDate != null)
        'follow_up_date': followUpDate.toIso8601String().split('T').first,
      'note': ?note,
    }),
  );

  Future<PracticeGoalItem> updatePracticeGoal(
    String childId,
    String goalId, {
    String? status,
    String? note,
  }) async => PracticeGoalItem.fromJson(
    await _authed(
      (o) => _dio.patch(
        '/children/$childId/practice-goals/$goalId',
        data: {'status': ?status, 'note': ?note},
        options: o,
      ),
    ),
  );

  Future<List<PracticeNoteItem>> practiceNotes(
    String childId, {
    String? status,
  }) async => [
    for (final row in await _authedList(
      (o) => _dio.get(
        '/children/$childId/practice-notes',
        queryParameters: {'status': ?status},
        options: o,
      ),
    ))
      PracticeNoteItem.fromJson(row as Map<String, dynamic>),
  ];

  Future<PracticeNoteItem> createPracticeNote(
    String childId, {
    String? activity,
    required String whatHelped,
    required String tryNext,
  }) async => PracticeNoteItem.fromJson(
    await postJson('/children/$childId/practice-notes', {
      'activity': ?activity,
      'what_helped': whatHelped,
      'try_next': tryNext,
    }),
  );

  Future<PracticeNoteItem> updatePracticeNoteDraft(
    String childId,
    String noteId, {
    String? activity,
    required String whatHelped,
    required String tryNext,
  }) async => PracticeNoteItem.fromJson(
    await _authed(
      (o) => _dio.patch(
        '/children/$childId/practice-notes/$noteId',
        data: {
          'activity': activity,
          'what_helped': whatHelped,
          'try_next': tryNext,
        },
        options: o,
      ),
    ),
  );

  Future<PracticeNoteItem> sharePracticeNote(
    String childId,
    String noteId,
  ) async => PracticeNoteItem.fromJson(
    await postJson('/children/$childId/practice-notes/$noteId/share', const {}),
  );

  Future<List<SharedPracticeNote>> sharedPracticeNotes(String childId) async =>
      [
        for (final row in await _authedList(
          (o) =>
              _dio.get('/children/$childId/shared-practice-notes', options: o),
        ))
          SharedPracticeNote.fromJson(row as Map<String, dynamic>),
      ];

  Future<AudioConsentStatus> audioConsentStatus(String childId) async =>
      AudioConsentStatus.fromJson(
        await _authed(
          (o) => _dio.get('/children/$childId/audio-consent', options: o),
        ),
      );

  Future<MediaUploadTicket> requestMediaUploadUrl({
    required String childId,
    required String activityRunId,
    required String clipKey,
    String kind = 'audio',
    String contentType = 'audio/wav',
  }) async => MediaUploadTicket.fromJson(
    await postJson('/media/upload-url', {
      'child_id': childId,
      'activity_run_id': activityRunId,
      'kind': kind,
      'clip_key': clipKey,
      'content_type': contentType,
    }),
  );

  Future<void> uploadMediaContent(
    String mediaObjectId, {
    required Uint8List bytes,
    String contentType = 'audio/wav',
  }) async {
    await _authed(
      (o) => _dio.put(
        '/media/$mediaObjectId/content',
        data: bytes,
        options: o.copyWith(contentType: contentType),
      ),
    );
  }

  Future<MediaAttachment> attachMediaObject(
    String mediaObjectId, {
    int? durationMs,
    String? promptLocale,
  }) async => MediaAttachment.fromJson(
    await postJson('/media/$mediaObjectId/attach', {
      'duration_ms': ?durationMs,
      'prompt_locale': ?promptLocale,
    }),
  );

  Future<SpeechTranscript> speechTranscript(
    String childId,
    String mediaId,
  ) async => SpeechTranscript.fromJson(
    await _authed(
      (o) =>
          _dio.get('/children/$childId/speech/$mediaId/transcript', options: o),
    ),
  );

  Future<List<SpeechReview>> speechReviews(String childId) async {
    final path = '/children/$childId/speech/reviews';
    final rows = await _authedList((o) => _dio.get(path, options: o));
    return [
      for (final row in rows)
        SpeechReview.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<Uint8List> speechAudio(String childId, String mediaId) async {
    final path = '/children/$childId/speech/$mediaId/audio';
    final bytes = await _authedAny(
      (o) =>
          _dio.get(path, options: o.copyWith(responseType: ResponseType.bytes)),
    );
    return Uint8List.fromList(bytes as List<int>);
  }

  Future<void> rateSpeech(String childId, String mediaId, String rating) async {
    await _authed(
      (o) => _dio.put(
        '/children/$childId/speech/$mediaId/rating',
        data: {'rating': rating},
        options: o,
      ),
    );
  }

  Future<PracticeReview> practiceReview(String childId) async =>
      PracticeReview.fromJson(
        await _authed(
          (o) => _dio.get('/children/$childId/practice-review', options: o),
        ),
      );

  Future<void> overridePlan(
    String childId,
    List<PlanModuleWeight> modules,
    String reason,
  ) async {
    await _authed(
      (o) => _dio.put(
        '/children/$childId/plan',
        options: o,
        data: {
          'modules': [
            for (final item in modules)
              {'module': item.module, 'weight': item.weight},
          ],
          'rationale': {'reason': reason},
        },
      ),
    );
  }

  Future<String> startSession(String childId, int? mood) async {
    final data = await postJson('/sessions', {
      'child_id': childId,
      'mood_before': ?mood,
    });
    return data['id'] as String;
  }

  Future<void> endSession(String sessionId, int? mood) async {
    await _authed(
      (o) => _dio.patch(
        '/sessions/$sessionId',
        data: {'mood_after': ?mood},
        options: o,
      ),
    );
  }

  Future<String> startRun({
    required String sessionId,
    required String activity,
    required String version,
    required int? dayIndex,
    List<String>? trialOrder,
  }) async {
    final data = await postJson('/activity-runs', {
      'session_id': sessionId,
      'activity': activity,
      'activity_version': version,
      'day_index': ?dayIndex,
      'trial_order': ?trialOrder,
    });
    return data['id'] as String;
  }

  Future<List<String>> assignedResponseIds(String runId) async => [
    for (final id in await _authedList(
      (o) =>
          _dio.get('/activity-runs/$runId/assigned-response-ids', options: o),
    ))
      id as String,
  ];

  Future<void> endRun(String runId, String status) async {
    await _authed(
      (o) => _dio.patch(
        '/activity-runs/$runId',
        data: {'status': status},
        options: o,
      ),
    );
  }

  /// `POST /onboarding`. A 422 carries [ApiException.fieldErrors].
  Future<OnboardingResult> onboard(Map<String, dynamic> body) async {
    final data = await postJson('/onboarding', body);
    return OnboardingResult.fromJson(data);
  }

  /// `PATCH /children/{childId}`. A 422 carries [ApiException.fieldErrors].
  Future<Map<String, dynamic>> updateChild(
    String childId,
    Map<String, dynamic> patch,
  ) =>
      _authed((o) => _dio.patch('/children/$childId', data: patch, options: o));

  /// `POST /children/{childId}/consent`.
  Future<Map<String, dynamic>> updateConsent(
    String childId, {
    required bool audio,
    required bool video,
    required bool teacherShare,
    String version = '1.0',
  }) => _authed(
    (o) => _dio.post(
      '/children/$childId/consent',
      data: {
        'version': version,
        'audio': audio,
        'video': video,
        'teacher_share': teacherShare,
      },
      options: o,
    ),
  );

  /// Trades the refresh token for a new pair now. Concurrent callers share one
  /// request. [staleAccessToken] is the access token the caller found wanting: if
  /// the stored one is already different, someone else refreshed and no request is
  /// made.
  Future<RefreshResult> refresh({String? staleAccessToken}) {
    if (_refreshing case final pending?) return pending;
    final epoch = _sessionEpoch;
    final pending = _doRefresh(staleAccessToken, epoch);
    _refreshing = pending.whenComplete(() {
      if (epoch == _sessionEpoch) _refreshing = null;
    });
    return _refreshing!;
  }

  Future<RefreshResult> _doRefresh(String? staleAccessToken, int epoch) async {
    final current = await tokenStore.read();
    if (current == null || epoch != _sessionEpoch)
      return RefreshResult.rejected;
    if (staleAccessToken != null && current.accessToken != staleAccessToken) {
      return RefreshResult.refreshed;
    }
    final refreshToken = current.refreshToken;
    if (refreshToken == null) return RefreshResult.rejected;
    try {
      final data = await _public('/auth/refresh', {
        'refresh_token': refreshToken,
      });
      final tokens = TokenResult.fromJson(data);
      final saved = await _changeStorage(() async {
        if (epoch != _sessionEpoch) return false;
        await _save(tokens);
        return true;
      });
      if (!saved) {
        await _revoke(tokens.refreshToken);
        return RefreshResult.discarded;
      }
      return RefreshResult.refreshed;
    } on ApiException catch (e) {
      return switch (e.kind) {
        ApiErrorKind.unauthorized ||
        ApiErrorKind.validation => RefreshResult.rejected,
        _ => RefreshResult.unavailable,
      };
    }
  }

  Future<void> _save(TokenResult t) => tokenStore.write(
    StoredTokens(
      accessToken: t.accessToken,
      refreshToken: t.refreshToken,
      accessExpiresAt: _now().toUtc().add(Duration(seconds: t.expiresIn)),
    ),
  );

  Future<void> _endSession(int epoch) => _changeStorage(() async {
    if (epoch != _sessionEpoch) return;
    final refreshToken = (await tokenStore.read())?.refreshToken;
    _sessionEpoch++;
    _refreshing = null;
    await tokenStore.clear();
    onSessionEnded?.call();
    unawaited(_revoke(refreshToken));
  });

  Future<Map<String, dynamic>> _public(
    String path,
    Map<String, dynamic> body,
  ) async {
    final cancel = CancelToken();
    try {
      final response = await _dio
          .post<Map<String, dynamic>>(path, data: body, cancelToken: cancel)
          .timeout(
            publicRequestTimeout,
            onTimeout: () {
              cancel.cancel();
              throw const ApiException(ApiErrorKind.network);
            },
          );
      return response.data ?? const {};
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<Map<String, dynamic>> _authed(
    Future<Response<dynamic>> Function(Options options) call,
  ) async => (await _authedAny(call) as Map<String, dynamic>?) ?? const {};

  Future<List<dynamic>> _authedList(
    Future<Response<dynamic>> Function(Options options) call,
  ) async => (await _authedAny(call) as List<dynamic>?) ?? const [];

  Future<Object?> _authedAny(
    Future<Response<dynamic>> Function(Options options) call,
  ) async {
    final epoch = _sessionEpoch;
    const ended = ApiException(ApiErrorKind.unauthorized, statusCode: 401);
    if (_storageChanges case final pending?) await pending;
    var tokens = await tokenStore.read();
    if (tokens == null || epoch != _sessionEpoch) throw ended;
    final expires = tokens.accessExpiresAt;
    RefreshResult? proactive;
    if (expires != null &&
        !_now().toUtc().isBefore(expires.subtract(refreshMargin))) {
      proactive = await refresh(staleAccessToken: tokens.accessToken);
      if (epoch != _sessionEpoch) throw ended;
      if (proactive == RefreshResult.rejected) {
        await _endSession(epoch);
        throw ended;
      }
      // Unavailable: carry on, the current access token may still be good.
      tokens = await tokenStore.read() ?? tokens;
    }

    if (epoch != _sessionEpoch) throw ended;
    try {
      return await _call(call, tokens.accessToken);
    } on ApiException catch (e) {
      if (e.kind != ApiErrorKind.unauthorized) rethrow;
      if (epoch != _sessionEpoch || proactive == RefreshResult.unavailable)
        rethrow;
      if (proactive == RefreshResult.refreshed) {
        await _endSession(epoch);
        rethrow;
      }
      final result = await refresh(staleAccessToken: tokens.accessToken);
      if (epoch != _sessionEpoch) throw ended;
      switch (result) {
        case RefreshResult.discarded:
          throw ended;
        case RefreshResult.rejected:
          await _endSession(epoch);
          rethrow;
        case RefreshResult.unavailable:
          rethrow; // keep the session; the caller retries later
        case RefreshResult.refreshed:
          final fresh = await tokenStore.read();
          if (epoch != _sessionEpoch) throw ended;
          if (fresh == null) rethrow;
          try {
            return await _call(call, fresh.accessToken);
          } on ApiException catch (retryError) {
            if (retryError.kind == ApiErrorKind.unauthorized) {
              await _endSession(epoch);
            }
            rethrow;
          }
      }
    }
  }

  Future<Object?> _call(
    Future<Response<dynamic>> Function(Options options) call,
    String accessToken,
  ) async {
    try {
      final response =
          await call(Options(headers: {'Authorization': 'Bearer $accessToken'}))
              .timeout(
                publicRequestTimeout,
                onTimeout: () {
                  throw const ApiException(ApiErrorKind.network);
                },
              );
      return response.data;
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  static ApiException _toApiException(DioException e) {
    final status = e.response?.statusCode;
    if (status == null) {
      return const ApiException(ApiErrorKind.network);
    }
    final kind = switch (status) {
      401 => ApiErrorKind.unauthorized,
      403 => ApiErrorKind.forbidden,
      422 => ApiErrorKind.validation,
      429 => ApiErrorKind.rateLimited,
      >= 500 => ApiErrorKind.server,
      _ => ApiErrorKind.other,
    };
    final body = e.response?.data;
    final detail =
        (status == 403 || status == 409) &&
            body is Map &&
            body['detail'] is String
        ? (body['detail'] as String).trim()
        : null;
    return ApiException(
      kind,
      statusCode: status,
      fieldErrors: kind == ApiErrorKind.validation
          ? FieldError.parse(body)
          : const [],
      detail: detail != null && detail.isNotEmpty ? detail : null,
    );
  }
}
