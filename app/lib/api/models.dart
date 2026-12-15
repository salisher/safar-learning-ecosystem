/// Typed request/response models for the endpoints this app uses.
/// Field names match the backend's OpenAPI schemas (`/openapi.json`).
library;

/// `POST /auth/otp/request` → `OtpRequestOut`.
class OtpRequestResult {
  const OtpRequestResult({required this.sent, this.devCode});

  final bool sent;

  /// Development only: the server returns the code so the app can be tried without SMS.
  final String? devCode;

  factory OtpRequestResult.fromJson(Map<String, dynamic> json) =>
      OtpRequestResult(
        sent: json['sent'] as bool,
        devCode: json['dev_code'] as String?,
      );
}

/// `POST /auth/otp/verify` and `POST /auth/refresh` → `TokenOut`.
class TokenResult {
  const TokenResult({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.userId,
    required this.role,
  });

  final String accessToken;

  /// Rotates on every refresh: always keep the newest one.
  final String refreshToken;

  /// Access-token lifetime, in seconds.
  final int expiresIn;
  final String userId;
  final String role;

  factory TokenResult.fromJson(Map<String, dynamic> json) => TokenResult(
    accessToken: json['access_token'] as String,
    refreshToken: json['refresh_token'] as String,
    expiresIn: json['expires_in'] as int,
    userId: json['user_id'] as String,
    role: json['role'] as String,
  );
}

/// `GET /auth/me` → `UserOut`.
class CurrentUser {
  const CurrentUser({
    required this.id,
    required this.role,
    required this.phone,
    this.name,
    this.guardianId,
    required this.isActive,
  });

  final String id;
  final String role;
  final String phone;
  final String? name;
  final String? guardianId;
  final bool isActive;

  factory CurrentUser.fromJson(Map<String, dynamic> json) => CurrentUser(
    id: json['id'] as String,
    role: json['role'] as String,
    phone: json['phone'] as String,
    name: json['name'] as String?,
    guardianId: json['guardian_id'] as String?,
    isActive: json['is_active'] as bool,
  );
}

/// One event the server refused, and why. It will be refused again if re-sent.
class RejectedEvent {
  const RejectedEvent({required this.eventId, required this.reason});

  final String eventId;

  /// `unregistered_activity` or `no_access`.
  final String reason;

  factory RejectedEvent.fromJson(Map<String, dynamic> json) => RejectedEvent(
    eventId: json['event_id'] as String,
    reason: json['reason'] as String,
  );
}

/// `POST /events/batch` → `EventBatchResult`.
class EventBatchResult {
  const EventBatchResult({
    required this.accepted,
    required this.duplicates,
    required this.rejected,
    this.rejectedEvents = const [],
  });

  final int accepted;
  final int duplicates;
  final int rejected;

  /// Which events were refused. Everything else in the batch was stored (accepted)
  /// or already stored (duplicate).
  final List<RejectedEvent> rejectedEvents;

  int get total => accepted + duplicates + rejected;

  factory EventBatchResult.fromJson(Map<String, dynamic> json) =>
      EventBatchResult(
        accepted: json['accepted'] as int,
        duplicates: json['duplicates'] as int,
        rejected: (json['rejected'] as int?) ?? 0,
        rejectedEvents: [
          for (final r in (json['rejected_events'] as List?) ?? const [])
            RejectedEvent.fromJson(r as Map<String, dynamic>),
        ],
      );

  @override
  String toString() =>
      'accepted $accepted, duplicates $duplicates, rejected $rejected';
}

/// A school from `GET /onboarding/options`.
class SchoolOption {
  const SchoolOption({
    required this.id,
    required this.name,
    required this.area,
  });

  final String id;
  final String name;
  final String area;

  factory SchoolOption.fromJson(Map<String, dynamic> json) => SchoolOption(
    id: json['id'] as String,
    name: json['name'] as String,
    area: json['area'] as String,
  );
}

/// `GET /onboarding/options` → `OptionsOut`: the keys each onboarding choice may take.
/// Labels for them live in the app's ARB files, keyed by these values.
class OnboardingOptions {
  const OnboardingOptions({
    required this.areas,
    required this.relationships,
    required this.grades,
    required this.languages,
    required this.genders,
    required this.avatars,
    required this.schools,
  });

  final List<String> areas;
  final List<String> relationships;
  final List<String> grades;
  final List<String> languages;
  final List<String> genders;
  final List<String> avatars;
  final List<SchoolOption> schools;

  static List<String> _strings(Object? v) => [
    for (final s in (v as List?) ?? const []) s as String,
  ];

  factory OnboardingOptions.fromJson(Map<String, dynamic> json) =>
      OnboardingOptions(
        areas: _strings(json['areas']),
        relationships: _strings(json['relationships']),
        grades: _strings(json['grades']),
        languages: _strings(json['languages']),
        genders: _strings(json['genders']),
        avatars: _strings(json['avatars']),
        schools: [
          for (final s in (json['schools'] as List?) ?? const [])
            SchoolOption.fromJson(s as Map<String, dynamic>),
        ],
      );
}

/// One child from `GET /me/children`.
class ChildSummary {
  const ChildSummary({
    required this.id,
    required this.name,
    required this.dateOfBirth,
    required this.ageBand,
    this.avatar,
    required this.schooling,
    required this.homeLanguages,
  });

  final String id;
  final String name;
  final String dateOfBirth;

  /// `5_7`, `8_10` or `11_12`.
  final String ageBand;
  final String? avatar;
  final String schooling;
  final List<String> homeLanguages;

  factory ChildSummary.fromJson(Map<String, dynamic> json) => ChildSummary(
    id: json['id'] as String,
    name: json['name'] as String,
    dateOfBirth: json['date_of_birth'] as String,
    ageBand: json['age_band'] as String,
    avatar: json['avatar'] as String?,
    schooling: json['schooling'] as String,
    homeLanguages: [
      for (final l in (json['home_languages'] as List?) ?? const [])
        l as String,
    ],
  );
}

/// `POST /onboarding` → `OnboardingOut`.
class OnboardingResult {
  const OnboardingResult({
    required this.guardianId,
    required this.childId,
    required this.ageBand,
  });

  final String guardianId;
  final String childId;
  final String ageBand;

  factory OnboardingResult.fromJson(Map<String, dynamic> json) =>
      OnboardingResult(
        guardianId: json['guardian_id'] as String,
        childId: json['child_id'] as String,
        ageBand: json['age_band'] as String,
      );
}

class GuardianProfile {
  const GuardianProfile(this.name, this.relationship);

  final String name;
  final String relationship;

  factory GuardianProfile.fromJson(Map<String, dynamic> json) =>
      GuardianProfile(json['name'] as String, json['relationship'] as String);
}

class Week1Progress {
  const Week1Progress(this.totalDays, this.completedDayIndices);

  final int totalDays;
  final Set<int> completedDayIndices;

  factory Week1Progress.fromJson(Map<String, dynamic> json) => Week1Progress(
    json['total_days'] as int,
    Set.unmodifiable((json['completed_day_indices'] as List).cast<int>()),
  );
}

class TodaySchedule {
  const TodaySchedule(
    this.phase,
    this.dayIndex,
    this.activities,
    this.reoffer, {
    this.finishedActivities = const [],
    this.assignments = const [],
    this.resumableRun,
    this.planId,
    this.recheckSequence,
  });

  final String phase;
  final int? dayIndex;
  final List<String> activities;
  final List<String> reoffer;
  final List<String> finishedActivities;
  final List<PracticeAssignment> assignments;
  final ResumableRun? resumableRun;
  final String? planId;
  final int? recheckSequence;

  factory TodaySchedule.fromJson(Map<String, dynamic> json) => TodaySchedule(
    json['phase'] as String,
    json['day_index'] as int?,
    List<String>.from(json['activities'] as List),
    List<String>.from((json['reoffer'] as List?) ?? const []),
    planId: json['plan_id'] as String?,
    recheckSequence: json['recheck_sequence'] as int?,
    assignments: [
      for (final item in (json['assignments'] as List?) ?? const [])
        PracticeAssignment.fromJson(item as Map<String, dynamic>),
    ],
    finishedActivities: List<String>.from(
      (json['finished_activities'] as List?) ?? const [],
    ),
    resumableRun: switch (json['resumable_run']) {
      final Map<String, dynamic> run => ResumableRun.fromJson(run),
      _ => null,
    },
  );
}

class ResumableRun {
  const ResumableRun({
    required this.sessionId,
    required this.runId,
    required this.activity,
    required this.version,
    this.contentVersion,
    required this.trialOrder,
    required this.acceptedEventIds,
  });

  final String sessionId;
  final String runId;
  final String activity;
  final String version;
  final String? contentVersion;
  final List<String> trialOrder;
  final Set<String> acceptedEventIds;

  factory ResumableRun.fromJson(Map<String, dynamic> json) => ResumableRun(
    sessionId: json['session_id'] as String,
    runId: json['run_id'] as String,
    activity: json['activity'] as String,
    version: json['activity_version'] as String,
    contentVersion: json['content_version'] as String?,
    trialOrder: List<String>.from((json['trial_order'] as List?) ?? const []),
    acceptedEventIds: Set<String>.from(json['accepted_event_ids'] as List),
  );
}

/// Versioned activity & stimulus catalog manifest (`GET /catalog/activities/{activity}`).
class ActivityManifest {
  const ActivityManifest({
    required this.activity,
    required this.activityVersion,
    required this.contentVersion,
    required this.reviewStatus,
    required this.locales,
    required this.timing,
    required this.assets,
    required this.trialSchema,
  });

  final String activity;
  final String activityVersion;
  final String contentVersion;
  final String reviewStatus;
  final List<String> locales;
  final Map<String, dynamic> timing;
  final Map<String, dynamic> assets;
  final Map<String, dynamic> trialSchema;

  Map<String, dynamic> toJson() => {
    'activity': activity,
    'activity_version': activityVersion,
    'content_version': contentVersion,
    'review_status': reviewStatus,
    'locales': locales,
    'timing': timing,
    'assets': assets,
    'trial_schema': trialSchema,
  };

  factory ActivityManifest.fromJson(Map<String, dynamic> json) =>
      ActivityManifest(
        activity: json['activity'] as String,
        activityVersion: json['activity_version'] as String,
        contentVersion: json['content_version'] as String,
        reviewStatus: json['review_status'] as String,
        locales: List<String>.from((json['locales'] as List?) ?? const []),
        timing: Map<String, dynamic>.from(
          (json['timing'] as Map?) ?? const <String, dynamic>{},
        ),
        assets: Map<String, dynamic>.from(
          (json['assets'] as Map?) ?? const <String, dynamic>{},
        ),
        trialSchema: Map<String, dynamic>.from(
          (json['trial_schema'] as Map?) ?? const <String, dynamic>{},
        ),
      );
}

class PlanModuleWeight {
  const PlanModuleWeight({required this.module, required this.weight});

  final String module;
  final double weight;

  factory PlanModuleWeight.fromJson(Map<String, dynamic> json) =>
      PlanModuleWeight(
        module: json['module'] as String,
        weight: (json['weight'] as num).toDouble(),
      );
}

/// `GET /children/{id}/plan` → `PlanOut`.
class PracticePlan {
  const PracticePlan({
    required this.id,
    required this.version,
    required this.status,
    required this.createdBy,
    required this.modules,
  });

  final String id;
  final int version;
  final String status;
  final String createdBy;
  final List<PlanModuleWeight> modules;

  factory PracticePlan.fromJson(Map<String, dynamic> json) => PracticePlan(
    id: json['id'] as String,
    version: json['version'] as int,
    status: json['status'] as String,
    createdBy: json['created_by'] as String,
    modules: [
      for (final m in (json['modules'] as List?) ?? const [])
        PlanModuleWeight.fromJson(m as Map<String, dynamic>),
    ],
  );
}

class PracticeAssignment {
  const PracticeAssignment({
    required this.id,
    required this.activity,
    required this.completed,
    this.dueDate,
  });

  final String id;
  final String activity;
  final bool completed;
  final DateTime? dueDate;

  factory PracticeAssignment.fromJson(Map<String, dynamic> json) =>
      PracticeAssignment(
        id: json['id'] as String,
        activity: json['activity'] as String,
        completed: json['status'] == 'completed',
        dueDate: DateTime.tryParse(json['due_date'] as String? ?? ''),
      );
}
