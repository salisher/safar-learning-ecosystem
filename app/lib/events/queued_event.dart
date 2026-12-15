import 'package:uuid/uuid.dart';

/// Event types the backend accepts (`EventType` in backend/app/schemas/events.py).
const eventTypes = <String>{
  'stimulus_shown',
  'tap',
  'response',
  'audio_captured',
  'skip',
  'quit',
  'retry',
  'hint',
  'mood',
  'setting_changed',
  'complete',
};

/// The exact `activity_version` the app sends for each activity it may log: the
/// "activity_version strings" table in docs/activity-signal-map.md (2026-11-03). The
/// keys are the backend's `REGISTERED_ACTIVITIES` minus the server-only
/// `tutor_confidence`. If a payload changes, that table changes first, then this map.
const activityVersions = <String, String>{
  'stars_not_clouds': '2.0.0',
  'watch_the_pond': '2.0.0',
  'read_and_answer': '2.0.0',
  'how_does_she_feel': '2.0.0',
  'oops_try_again': '1.1.0',
  'follow_instructions': '1.1.0',
  'story_and_questions': '1.1.0',
  'wait_for_the_bell': '1.0.0',
  'copy_the_pattern': '1.0.0',
  'speak_this_line': '2.0.0',
  'name_the_picture': '1.0.0',
  'which_word': '1.0.0',
  'retell_the_story': '1.0.0',
  'chat_with_a_character': '1.0.0',
  'what_would_you_do': '1.0.0',
  'about_me': '1.0.0',
  'level_choice': '1.0.0',
  'sensory_setup': '1.0.0',
};

const _uuid = Uuid();

/// One event in the shared event schema v0 (PROJECT.md §6).
///
/// [QueuedEvent.create] takes `activity_version` from [activityVersions], so an
/// activity can never be logged under a version that isn't in the signal map.
///
/// The `event_id` is made here, on the tablet, the moment the event happens, so a
/// re-send after a lost response is de-duplicated by the server. There is no `source`
/// field: the server marks every app event as `game` itself.
class QueuedEvent {
  const QueuedEvent({
    required this.eventId,
    required this.childId,
    required this.sessionId,
    required this.activityRunId,
    required this.activity,
    required this.activityVersion,
    required this.eventType,
    required this.tsClient,
    required this.payload,
  });

  factory QueuedEvent.create({
    required String childId,
    required String sessionId,
    required String activityRunId,
    required String activity,
    required String eventType,
    Map<String, dynamic> payload = const {},
    DateTime? at,
    String? eventId,
  }) {
    final activityVersion = activityVersions[activity];
    if (activityVersion == null) {
      throw ArgumentError.value(
        activity,
        'activity',
        'not a registered activity',
      );
    }
    if (!eventTypes.contains(eventType)) {
      throw ArgumentError.value(eventType, 'eventType', 'not an event type');
    }
    return QueuedEvent(
      eventId: eventId ?? _uuid.v4(),
      childId: childId,
      sessionId: sessionId,
      activityRunId: activityRunId,
      activity: activity,
      activityVersion: activityVersion,
      eventType: eventType,
      tsClient: (at ?? DateTime.now()).toUtc(),
      payload: payload,
    );
  }

  final String eventId;
  final String childId;
  final String sessionId;
  final String activityRunId;
  final String activity;
  final String activityVersion;
  final String eventType;
  final DateTime tsClient;
  final Map<String, dynamic> payload;

  /// The exact wire shape for `POST /events/batch`.
  Map<String, dynamic> toJson() => {
    'event_id': eventId,
    'child_id': childId,
    'session_id': sessionId,
    'activity_run_id': activityRunId,
    'activity': activity,
    'activity_version': activityVersion,
    'event_type': eventType,
    'ts_client': tsClient.toIso8601String(),
    'payload': payload,
  };

  factory QueuedEvent.fromJson(Map<String, dynamic> json) => QueuedEvent(
    eventId: json['event_id'] as String,
    childId: json['child_id'] as String,
    sessionId: json['session_id'] as String,
    activityRunId: json['activity_run_id'] as String,
    activity: json['activity'] as String,
    activityVersion: json['activity_version'] as String,
    eventType: json['event_type'] as String,
    tsClient: DateTime.parse(json['ts_client'] as String),
    payload: Map<String, dynamic>.from(json['payload'] as Map),
  );
}
