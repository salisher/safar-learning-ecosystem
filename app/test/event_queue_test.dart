import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:safar/api/api_client.dart';
import 'package:safar/api/models.dart';
import 'package:safar/events/event_queue.dart';
import 'package:safar/events/event_store.dart';
import 'package:safar/events/queued_event.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

const _child = '11111111-1111-4111-8111-111111111111';
const _otherChild = '22222222-2222-4222-8222-222222222222';

/// A stand-in for `POST /events/batch` with the server's semantics: de-duplicates by
/// event_id, refuses events for children the caller can't play as (named in
/// `rejected_events`), and can be told to fail or to "lose" its response after storing.
class FakeEventServer {
  final stored = <String, Map<String, dynamic>>{};
  final batchSizes = <int>[];
  final refusedChildren = <String>{};
  final malformedIds = <String>{};

  /// Each call pops one: null = behave normally, otherwise throw this kind.
  final failures = <ApiErrorKind?>[];

  /// Store the events, then throw a network error (the response was lost).
  bool loseNextResponse = false;

  /// Leave `rejected_events` out of the next response (a confused server).
  bool omitRejectedList = false;

  Future<EventBatchResult> send(List<Map<String, dynamic>> events) async {
    batchSizes.add(events.length);
    if (failures.isNotEmpty) {
      final kind = failures.removeAt(0);
      if (kind != null) throw ApiException(kind);
    }
    if (events.any((e) => malformedIds.contains(e['event_id']))) {
      throw const ApiException(ApiErrorKind.validation, statusCode: 422);
    }
    var accepted = 0, duplicates = 0;
    final rejected = <RejectedEvent>[];
    for (final e in events) {
      if (refusedChildren.contains(e['child_id'])) {
        rejected.add(
          RejectedEvent(eventId: e['event_id'] as String, reason: 'no_access'),
        );
      } else if (stored.containsKey(e['event_id'])) {
        duplicates++;
      } else {
        stored[e['event_id'] as String] = e;
        accepted++;
      }
    }
    if (loseNextResponse) {
      loseNextResponse = false;
      throw const ApiException(ApiErrorKind.network);
    }
    final omit = omitRejectedList;
    omitRejectedList = false;
    return EventBatchResult(
      accepted: accepted,
      duplicates: duplicates,
      rejected: rejected.length,
      rejectedEvents: omit ? const [] : rejected,
    );
  }
}

QueuedEvent _event({String child = _child, int i = 0}) => QueuedEvent.create(
  childId: child,
  sessionId: '33333333-3333-4333-8333-333333333333',
  activityRunId: '44444444-4444-4444-8444-444444444444',
  activity: 'stars_not_clouds',
  eventType: 'response',
  payload: {'trial_type': 'go', 'responded': true, 'reaction_ms': 400 + i},
);

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late String dbPath;
  late FakeEventServer server;
  final opened = <EventStore>[];

  Future<EventStore> openStore() async {
    final store = await EventStore.open(dbPath, factory: databaseFactoryFfi);
    opened.add(store);
    return store;
  }

  Future<EventQueue> openQueue({int batchSize = 50}) async {
    final queue = EventQueue(
      store: await openStore(),
      send: server.send,
      batchSize: batchSize,
      debounce: const Duration(milliseconds: 1),
      backoffBase: const Duration(milliseconds: 5),
      backoffMax: const Duration(milliseconds: 40),
    );
    await queue.refreshCounts();
    return queue;
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('safar_queue_test');
    dbPath = p.join(dir.path, 'queue.db');
    server = FakeEventServer();
  });

  tearDown(() async {
    for (final s in opened) {
      await s.close();
    }
    opened.clear();
    await dir.delete(recursive: true);
  });

  group('QueuedEvent', () {
    test('gets a client UUID v4, UTC timestamp and no source field', () {
      final json = _event().toJson();
      expect(Uuid.isValidUUID(fromString: json['event_id'] as String), isTrue);
      expect(json['event_id'], isNot(_event().eventId));
      expect(json['ts_client'] as String, endsWith('Z'));
      expect(json.containsKey('source'), isFalse);
      expect(json.keys.toSet(), {
        'event_id',
        'child_id',
        'session_id',
        'activity_run_id',
        'activity',
        'activity_version',
        'event_type',
        'ts_client',
        'payload',
      });
    });

    test('round-trips through JSON', () {
      final e = _event();
      expect(QueuedEvent.fromJson(e.toJson()).toJson(), e.toJson());
    });

    test('uses the signal map activity_version strings', () {
      // docs/activity-signal-map.md, "activity_version strings" (2026-11-03).
      const v2 = {
        'stars_not_clouds',
        'watch_the_pond',
        'read_and_answer',
        'how_does_she_feel',
        'speak_this_line',
      };
      const v110 = {
        'oops_try_again',
        'follow_instructions',
        'story_and_questions',
      };
      expect(activityVersions.length, 18);
      for (final MapEntry(key: activity, value: version)
          in activityVersions.entries) {
        final expected = v2.contains(activity)
            ? '2.0.0'
            : v110.contains(activity)
            ? '1.1.0'
            : '1.0.0';
        expect(version, expected, reason: activity);
      }
      expect(_event().toJson()['activity_version'], '2.0.0');
      expect(
        QueuedEvent.create(
          childId: _child,
          sessionId: _child,
          activityRunId: _child,
          activity: 'oops_try_again',
          eventType: 'retry',
        ).activityVersion,
        '1.1.0',
      );
    });

    test('refuses unknown activities and event types', () {
      expect(
        () => QueuedEvent.create(
          childId: _child,
          sessionId: _child,
          activityRunId: _child,
          activity: 'tutor_confidence',
          eventType: 'tap',
        ),
        throwsArgumentError,
      );
      expect(
        () => QueuedEvent.create(
          childId: _child,
          sessionId: _child,
          activityRunId: _child,
          activity: 'stars_not_clouds',
          eventType: 'fail',
        ),
        throwsArgumentError,
      );
    });
  });

  test('events persist across an app restart and sync afterwards', () async {
    final first = await openQueue();
    final events = [for (var i = 0; i < 3; i++) _event(i: i)];
    for (final e in events) {
      await first.enqueue(e);
    }
    expect(first.pendingCount, 3);
    await first.store.close();
    opened.remove(first.store);

    final second = await openQueue();
    expect(second.pendingCount, 3);
    final outcome = await second.syncNow();

    expect(outcome.ok, isTrue);
    expect(outcome.delivered, 3);
    expect(second.pendingCount, 0);
    expect(server.stored.keys.toSet(), events.map((e) => e.eventId).toSet());
  });

  test('the same event stored twice is queued once', () async {
    final queue = await openQueue();
    final e = _event();
    await queue.enqueue(e);
    await queue.enqueue(e);
    expect(queue.pendingCount, 1);
  });

  test('sends in batches, oldest first', () async {
    final queue = await openQueue(batchSize: 50);
    final events = [for (var i = 0; i < 120; i++) _event(i: i)];
    for (final e in events) {
      await queue.enqueue(e);
    }

    final outcome = await queue.syncNow();

    expect(server.batchSizes, [50, 50, 20]);
    expect(outcome.delivered, 120);
    expect(
      server.stored.keys.toList(),
      events.map((e) => e.eventId).toList(),
      reason: 'insertion order is preserved',
    );
    expect(queue.pendingCount, 0);
  });

  for (final kind in [
    ApiErrorKind.network,
    ApiErrorKind.server,
    ApiErrorKind.rateLimited,
    ApiErrorKind.unauthorized,
    ApiErrorKind.other,
  ]) {
    test(
      'a ${kind.name} failure keeps every event and retries later',
      () async {
        final queue = await openQueue();
        final e = _event();
        await queue.enqueue(e);
        server.failures.add(kind);

        final failed = await queue.syncNow();

        expect(failed.ok, isFalse);
        expect(failed.error, kind);
        expect(queue.pendingCount, 1);
        expect(queue.consecutiveFailures, 1);
        expect(await queue.store.attemptsFor(e.eventId), 1);

        final retried = await queue.syncNow();
        expect(retried.ok, isTrue);
        expect(queue.pendingCount, 0);
        expect(queue.consecutiveFailures, 0);
        expect(server.stored, contains(e.eventId));
      },
    );
  }

  test('continuous play does not keep postponing automatic sync', () async {
    final queue = EventQueue(
      store: await openStore(),
      send: server.send,
      debounce: const Duration(milliseconds: 180),
    );
    addTearDown(queue.dispose);
    await queue.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await queue.syncNow();

    final first = _event();
    await queue.enqueue(first);
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
      await queue.enqueue(_event(i: i + 1));
    }
    expect(server.stored, contains(first.eventId));
    queue.stop();
    await queue.syncNow();
  });

  test('auto-sync retries with backoff until the server is back', () async {
    final queue = await openQueue();
    for (var i = 0; i < 5; i++) {
      await queue.enqueue(_event(i: i));
    }
    server.failures.addAll([
      ApiErrorKind.network,
      ApiErrorKind.network,
      ApiErrorKind.server,
    ]);

    await queue.start();
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (queue.pendingCount > 0 && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    queue.stop();

    expect(queue.pendingCount, 0);
    expect(server.stored.length, 5);
    expect(server.batchSizes.length, 4, reason: '3 failures, then success');
  });

  test('backoff doubles, is capped and jittered', () {
    const base = Duration(seconds: 2);
    const max = Duration(minutes: 5);
    expect(backoffDelay(1, base: base, max: max), const Duration(seconds: 2));
    expect(backoffDelay(2, base: base, max: max), const Duration(seconds: 4));
    expect(backoffDelay(5, base: base, max: max), const Duration(seconds: 32));
    expect(backoffDelay(30, base: base, max: max), max);
    expect(
      backoffDelay(2, base: base, max: max, jitter: 0.5),
      const Duration(seconds: 2),
    );
    expect(
      backoffDelay(2, base: base, max: max, jitter: 0.1),
      const Duration(seconds: 2),
      reason: 'jitter is clamped to [0.5, 1]',
    );
  });

  test(
    'a lost response is re-sent safely: the server keeps one copy',
    () async {
      final queue = await openQueue();
      final events = [for (var i = 0; i < 4; i++) _event(i: i)];
      for (final e in events) {
        await queue.enqueue(e);
      }
      server.loseNextResponse = true;

      final lost = await queue.syncNow();
      expect(lost.ok, isFalse);
      expect(queue.pendingCount, 4, reason: 'no answer, so nothing is removed');
      expect(server.stored.length, 4);

      final resent = await queue.syncNow();
      expect(resent.ok, isTrue);
      expect(resent.delivered, 0);
      expect(resent.duplicates, 4);
      expect(server.stored.length, 4);
      expect(queue.pendingCount, 0);
    },
  );

  test(
    'events named in rejected_events are parked, the rest deleted, in one call',
    () async {
      final queue = await openQueue();
      server.refusedChildren.add(_otherChild);
      final good = [_event(i: 1), _event(i: 2)];
      final refused = _event(child: _otherChild);
      await queue.enqueue(good[0]);
      await queue.enqueue(refused);
      await queue.enqueue(good[1]);

      final outcome = await queue.syncNow();

      expect(outcome.ok, isTrue);
      expect(outcome.parked, 1);
      expect(outcome.delivered, 2);
      expect(outcome.duplicates, 0);
      expect(queue.pendingCount, 0);
      expect(queue.parkedCount, 1, reason: 'never deleted from the device');
      expect(server.stored.keys, containsAll(good.map((e) => e.eventId)));
      expect(server.stored.containsKey(refused.eventId), isFalse);
      expect(server.batchSizes, [3], reason: 'no one-at-a-time re-send');
      // A second pass does not resend parked events.
      final before = server.batchSizes.length;
      await queue.syncNow();
      expect(server.batchSizes.length, before);
    },
  );

  test('a malformed event (422) is isolated and kept; the rest go', () async {
    final queue = await openQueue();
    final events = [for (var i = 0; i < 3; i++) _event(i: i)];
    for (final e in events) {
      await queue.enqueue(e);
    }
    server.malformedIds.add(events[1].eventId);

    final outcome = await queue.syncNow();

    expect(outcome.ok, isTrue);
    expect(outcome.parked, 1);
    expect(queue.parkedCount, 1);
    expect(server.stored.keys.toSet(), {events[0].eventId, events[2].eventId});
  });

  test(
    'a failure while isolating a 422 keeps the unsent events pending',
    () async {
      final queue = await openQueue();
      final events = [for (var i = 0; i < 3; i++) _event(i: i)];
      for (final e in events) {
        await queue.enqueue(e);
      }
      server.malformedIds.add(events[0].eventId);
      // The batch gets a 422; the first single (malformed) gets a 422; then offline.
      server.failures.addAll([null, null, ApiErrorKind.network]);

      final outcome = await queue.syncNow();

      expect(outcome.ok, isFalse);
      expect(queue.parkedCount, 1);
      expect(queue.pendingCount, 2);
      final retry = await queue.syncNow();
      expect(retry.ok, isTrue);
      expect(queue.pendingCount, 0);
      expect(server.stored.length, 2);
    },
  );

  test('a response that does not add up changes nothing', () async {
    final queue = await openQueue();
    server.refusedChildren.add(_otherChild);
    await queue.enqueue(_event(i: 1));
    await queue.enqueue(_event(child: _otherChild));
    server.omitRejectedList = true;

    final outcome = await queue.syncNow();

    expect(outcome.ok, isFalse);
    expect(outcome.error, ApiErrorKind.other);
    expect(queue.pendingCount, 2, reason: 'nothing deleted or parked');
    expect(queue.parkedCount, 0);

    final retry = await queue.syncNow();
    expect(retry.ok, isTrue);
    expect(retry.duplicates, 1);
    expect(retry.parked, 1);
    expect(queue.pendingCount, 0);
  });

  test('concurrent sync calls share one pass', () async {
    final queue = await openQueue();
    await queue.enqueue(_event());
    final a = queue.syncNow();
    final b = queue.syncNow();
    expect(identical(await a, await b), isTrue);
    expect(server.batchSizes, [1]);
  });
}
