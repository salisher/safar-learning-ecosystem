import 'dart:convert';

import 'package:uuid/uuid.dart';

import 'api/models.dart';
import 'events/queued_event.dart';
import 'onboarding/onboarding_store.dart';

typedef RunFinish = ({
  String id,
  String status,
  String activity,
  String? assignmentId,
});
typedef SessionFinish = ({String sessionId, int? moodAfter});

/// Locally persisted active run context so a child can resume an in-progress
/// activity after an app restart or browser reload, even while offline.
class ActiveRun {
  const ActiveRun({
    required this.sessionId,
    required this.runId,
    required this.activity,
    required this.version,
    this.contentVersion,
    this.dayIndex,
    this.trialOrder,
    this.manifest,
    this.assignmentId,
  });

  final String sessionId;
  final String runId;
  final String activity;
  final String version;
  final String? contentVersion;
  final int? dayIndex;
  final List<String>? trialOrder;
  final ActivityManifest? manifest;
  final String? assignmentId;

  Map<String, dynamic> toJson() => {
    'session_id': sessionId,
    'run_id': runId,
    'activity': activity,
    'version': version,
    'content_version': contentVersion,
    'day_index': dayIndex,
    'trial_order': trialOrder,
    'manifest': manifest?.toJson(),
    'assignment_id': assignmentId,
  };

  factory ActiveRun.fromJson(Map<String, dynamic> json) => ActiveRun(
    sessionId: json['session_id'] as String,
    runId: json['run_id'] as String,
    activity: json['activity'] as String,
    version: json['version'] as String,
    contentVersion: json['content_version'] as String?,
    dayIndex: json['day_index'] as int?,
    trialOrder: (json['trial_order'] as List?)?.cast<String>(),
    assignmentId: json['assignment_id'] as String?,
    manifest: switch (json['manifest']) {
      final Map<String, dynamic> manifest => ActivityManifest.fromJson(
        manifest,
      ),
      _ => null,
    },
  );
}

/// Holds one unfinished start per endpoint and child, plus active run and
/// pending finish/session-end state. The body is stored with the key so a retry
/// cannot change the mood, day or randomized trial order.
class PlayStartStore {
  PlayStartStore(this.storage, this.childId);

  final OnboardingStore storage;
  final String childId;

  String _key(String name) => 'safar.play.$childId.$name';

  Future<String?> sessionId() => storage.read(_key('active-session'));

  Future<void> saveSession(String id) =>
      storage.write(_key('active-session'), id);

  Future<void> clearSession() => storage.delete(_key('active-session'));

  Future<ActiveRun?> activeRun() async {
    final saved = await storage.read(_key('active-run'));
    if (saved == null) return null;
    try {
      return ActiveRun.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> saveActiveRun(ActiveRun run) =>
      storage.write(_key('active-run'), jsonEncode(run.toJson()));

  Future<void> clearActiveRun() => storage.delete(_key('active-run'));

  Future<PlayStart?> pending(String endpoint) async {
    final saved = await storage.read(_key(endpoint));
    if (saved == null) return null;
    final json = jsonDecode(saved) as Map<String, dynamic>;
    return PlayStart(
      json['key'] as String,
      json['body'] as Map<String, dynamic>,
      skip: json['skip'] as bool,
    );
  }

  Future<PlayStart> prepare(
    String endpoint,
    Map<String, dynamic> body, {
    bool skip = false,
  }) async {
    final existing = await pending(endpoint);
    if (existing != null) return existing;
    final key = const Uuid().v4();
    await storage.write(
      _key(endpoint),
      jsonEncode({'key': key, 'body': body, 'skip': skip}),
    );
    return PlayStart(key, body, skip: skip);
  }

  Future<void> clear(String endpoint) => storage.delete(_key(endpoint));

  Future<(RunFinish, QueuedEvent?)?> pendingFinish() async {
    final saved = await storage.read(_key('finish-run'));
    if (saved == null) return null;
    final json = jsonDecode(saved) as Map<String, dynamic>;
    final event = json['event'] as Map<String, dynamic>?;
    return (
      (
        id: json['id'] as String,
        status: json['status'] as String,
        activity: json['activity'] as String,
        assignmentId: json['assignment_id'] as String?,
      ),
      event == null ? null : QueuedEvent.fromJson(event),
    );
  }

  Future<void> saveFinish(RunFinish run, QueuedEvent? event) => storage.write(
    _key('finish-run'),
    jsonEncode({
      'id': run.id,
      'status': run.status,
      'activity': run.activity,
      'assignment_id': run.assignmentId,
      'event': event?.toJson(),
    }),
  );

  Future<void> clearFinish() => storage.delete(_key('finish-run'));

  Future<SessionFinish?> pendingSessionEnd() async {
    final saved = await storage.read(_key('end-session'));
    if (saved == null) return null;
    final json = jsonDecode(saved) as Map<String, dynamic>;
    return (
      sessionId: json['session_id'] as String,
      moodAfter: json['mood_after'] as int?,
    );
  }

  Future<void> saveSessionEnd(SessionFinish end) => storage.write(
    _key('end-session'),
    jsonEncode({'session_id': end.sessionId, 'mood_after': end.moodAfter}),
  );

  Future<void> clearSessionEnd() => storage.delete(_key('end-session'));
}

class PlayStart {
  const PlayStart(this.key, this.body, {required this.skip});

  final String key;
  final Map<String, dynamic> body;
  final bool skip;
}
