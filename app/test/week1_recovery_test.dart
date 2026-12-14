import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/models.dart';
import 'package:safar/events/event_queue.dart';
import 'package:safar/events/event_store.dart';
import 'package:safar/events/queued_event.dart';
import 'package:safar/play_start_store.dart';
import 'package:safar/ui/assessment_screen.dart';
import 'package:safar/ui/stars_not_clouds_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

const schedule = {
  'phase': 'week1',
  'day_index': 1,
  'activities': [starsNotClouds],
};

void main() {
  sqfliteFfiInit();

  testWidgets(
    'a reopened child merges accepted and pending trials on Continue',
    (tester) async {
      const run = 'cc09de21-83de-4ed1-a05a-40f98882cca5';
      final trialOrder = List.generate(80, (i) => i % 4 == 3 ? 'nogo' : 'go');
      final store = (await tester.runAsync(
        () =>
            EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
      ))!;
      final queue = EventQueue(
        store: store,
        send: (events) async => EventBatchResult(
          accepted: events.length,
          duplicates: 0,
          rejected: 0,
        ),
      );
      addTearDown(() async {
        queue.dispose();
        await store.close();
      });
      await tester.runAsync(() async {
        for (final index in [1, 2]) {
          await queue.enqueue(
            QueuedEvent.create(
              childId: 'child',
              sessionId: 'session',
              activityRunId: run,
              activity: starsNotClouds,
              eventType: 'response',
              eventId: starsResponseId(run, index),
              payload: {
                'trial_type': 'go',
                'responded': false,
                'reaction_ms': null,
              },
            ),
          );
        }
      });
      final h = AppHarness(signedIn: true)..queue = queue;
      h.serverChildren.addAll([
        childJson('child', 'Ali'),
        childJson('other', 'Sara'),
      ]);
      h.http
        ..on(
          'GET',
          '/children/other/today',
          (_) => const FakeResponse(200, schedule),
        )
        ..on(
          'GET',
          '/children/child/today',
          (_) => FakeResponse(200, {
            ...schedule,
            'activities': [watchThePond, starsNotClouds],
            'resumable_run': {
              'session_id': 'session',
              'run_id': run,
              'activity': starsNotClouds,
              'activity_version': '2.0.0',
              'trial_order': trialOrder,
              'accepted_event_ids': [
                starsResponseId(run, 0),
                starsResponseId(run, 1),
              ],
            },
          }),
        );
      await h.pump(tester);
      await tester.tap(find.byKey(const Key('child-other')));
      await h.settle(tester);
      expect(find.text('Continue activity'), findsNothing);
      final change = find.byKey(const Key('change-child'));
      await tester.ensureVisible(change);
      await tester.tap(change);
      await h.settle(tester);
      await tester.tap(find.byKey(const Key('child-child')));
      await h.settle(tester);
      final resume = find.byKey(const Key('activity-stars_not_clouds'));
      final otherGame = find.byKey(const Key('activity-watch_the_pond'));
      expect(resume, findsOneWidget);
      expect(
        tester.getTopLeft(resume).dy,
        lessThan(tester.getTopLeft(otherGame).dy),
      );
      final continueButton = find.descendant(
        of: resume,
        matching: find.text('Continue activity'),
      );
      await tester.ensureVisible(continueButton);
      await tester.tap(continueButton);
      await h.settle(tester);
      final game = tester.widget<StarsNotCloudsScreen>(
        find.byType(StarsNotCloudsScreen),
      );
      expect(game.sessionId, 'session');
      expect(game.runId, run);
      expect(game.trialOrder, trialOrder);
      expect(game.savedEventIds, {
        for (final index in [0, 1, 2]) starsResponseId(run, index),
      });
      expect(h.http.requests.where((r) => r.method == 'POST'), isEmpty);

      await tester.tap(find.byKey(const Key('stars-start')));
      await tester.pump();
      expect(find.text('Cloud'), findsOneWidget);
      await tester.tap(find.byKey(const Key('stars-target')));
      await h.settle(tester);
      final pending = (await tester.runAsync(() => store.pending(null)))!;
      expect(pending.map((e) => e.eventId), [
        for (final index in [1, 2, 3]) starsResponseId(run, index),
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('a finished activity stays finished after reopening Today', (
    tester,
  ) async {
    final h = AppHarness(signedIn: true);
    h.serverChildren.add(childJson('child', 'Ali'));
    h.http.on(
      'GET',
      '/children/child/today',
      (_) => const FakeResponse(200, {
        ...schedule,
        'finished_activities': [starsNotClouds],
      }),
    );
    await h.pump(tester);
    await tester.tap(find.byKey(const Key('child-child')));
    await h.settle(tester);
    expect(find.text('Done for now'), findsOneWidget);
    expect(find.byKey(const Key('play-stars_not_clouds')), findsNothing);
  });

  testWidgets('lost session and run responses keep each key and payload', (
    tester,
  ) async {
    const runId = 'cc09de21-83de-4ed1-a05a-40f98882cca5';
    final store = (await tester.runAsync(
      () => EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
    ))!;
    final h = AppHarness(signedIn: true);
    h.queue = EventQueue(store: store, send: h.api.postEventBatch);
    addTearDown(() async {
      h.queue!.dispose();
      await store.close();
    });
    h.serverChildren.add(childJson('child', 'Ali'));
    final sessions = <RecordedRequest>[];
    final runs = <RecordedRequest>[];
    h.http
      ..on(
        'GET',
        '/children/child/today',
        (_) => const FakeResponse(200, schedule),
      )
      ..on('POST', '/sessions', (request) {
        sessions.add(request);
        return sessions.length == 1
            ? const FakeResponse.offline()
            : const FakeResponse(201, {'id': 'original-session'});
      })
      ..on('POST', '/activity-runs', (request) {
        runs.add(request);
        return switch (runs.length) {
          1 => const FakeResponse.offline(),
          2 => const FakeResponse(409),
          _ => const FakeResponse(201, {'id': runId}),
        };
      });

    await h.pump(tester);
    Future<void> tap(Key key, {bool opensMood = false}) async {
      final finder = find.byKey(key);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      if (opensMood) {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      } else {
        await h.settle(tester);
      }
    }

    await tap(const Key('child-child'));
    await tap(const Key('play-stars_not_clouds'), opensMood: true);
    await tap(const Key('mood-1'));
    expect(sessions, hasLength(1));
    await tap(const Key('play-stars_not_clouds'));
    expect(sessions, hasLength(2));
    expect(runs, hasLength(1));
    await tap(const Key('change-child'));
    await tap(const Key('child-child'));
    const retry = Key('retry-start-run');
    await tap(retry);
    expect(
      find.textContaining('conflicts with an earlier one'),
      findsOneWidget,
    );
    expect(find.byType(StarsNotCloudsScreen), findsNothing);
    expect(runs, hasLength(2));
    await tap(retry);

    String? keyOf(RecordedRequest request) =>
        request.headers['Idempotency-Key'] as String?;
    expect(keyOf(sessions.first), isNotNull);
    expect(keyOf(sessions.last), keyOf(sessions.first));
    expect(sessions.last.data, sessions.first.data);
    expect(keyOf(runs.first), isNotNull);
    expect(keyOf(runs.first), isNot(keyOf(sessions.first)));
    for (final run in runs.skip(1)) {
      expect(keyOf(run), keyOf(runs.first));
      expect(run.data, runs.first.data);
    }
    final game = tester.widget<StarsNotCloudsScreen>(
      find.byType(StarsNotCloudsScreen),
    );
    expect(game.runId, runId);
    expect(game.sessionId, 'original-session');
    expect(game.trialOrder, (runs.first.data as Map)['trial_order']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'child resumes saved activity during outage and guardian sees sync complete after reconnect',
    (tester) async {
      const runId = '8f8145e4-0ef5-4b11-94c8-2a7d7b64a901';
      final trialOrder = List.generate(80, (i) => i % 4 == 3 ? 'nogo' : 'go');
      final store = (await tester.runAsync(
        () =>
            EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
      ))!;
      final h = AppHarness(signedIn: true);
      h.queue = EventQueue(store: store, send: h.api.postEventBatch);
      addTearDown(() async {
        h.queue!.dispose();
        await store.close();
      });

      // Simulate a previously started run + 2 locally saved trials before an outage.
      await tester.runAsync(() async {
        final starts = PlayStartStore(h.onboardingStore, 'child');
        await starts.saveSession('session-1');
        await starts.saveActiveRun(
          ActiveRun(
            sessionId: 'session-1',
            runId: runId,
            activity: starsNotClouds,
            version: '2.0.0',
            contentVersion: '2026.12.2',
            dayIndex: 1,
            trialOrder: trialOrder,
            manifest: ActivityManifest(
              activity: starsNotClouds,
              activityVersion: '2.0.0',
              contentVersion: '2026.12.2',
              reviewStatus: 'approved',
              locales: const ['en'],
              timing: const {'inter_trial_gap_ms': 600},
              assets: const {},
              trialSchema: const {},
            ),
          ),
        );
        for (final index in [0, 1]) {
          await h.queue!.enqueue(
            QueuedEvent.create(
              childId: 'child',
              sessionId: 'session-1',
              activityRunId: runId,
              activity: starsNotClouds,
              eventType: 'response',
              eventId: starsResponseId(runId, index),
              payload: {
                'trial_type': 'go',
                'responded': true,
                'reaction_ms': 400,
              },
            ),
          );
        }
      });

      var online = false;
      var patchCalls = 0;
      final uploadedEventIds = <String>[];
      h.serverChildren.add(childJson('child', 'Ali'));
      h.http
        ..on(
          'GET',
          '/children/child/today',
          (_) => online
              ? const FakeResponse(200, {
                  ...schedule,
                  'finished_activities': [starsNotClouds],
                })
              : const FakeResponse.offline(),
        )
        ..on('POST', '/events/batch', (request) {
          if (!online) return const FakeResponse.offline();
          final events = (request.data as Map)['events'] as List;
          for (final e in events) {
            uploadedEventIds.add((e as Map)['event_id'] as String);
          }
          return FakeResponse(200, {
            'accepted': events.length,
            'duplicates': 0,
            'rejected': 0,
            'rejected_events': const [],
          });
        })
        ..on('PATCH', '/activity-runs/$runId', (_) {
          if (!online) return const FakeResponse.offline();
          patchCalls++;
          return const FakeResponse(200, {'id': runId, 'status': 'quit'});
        });

      await h.pump(tester);
      await tester.tap(find.byKey(const Key('child-child')));
      await h.settle(tester);

      // Offline launch offers both Reconnect and Continue saved activity.
      expect(find.byKey(const Key('today-reconnect')), findsOneWidget);
      expect(find.text('Reconnect'), findsOneWidget);
      expect(find.byKey(const Key('offline-resume-card')), findsOneWidget);
      expect(find.byKey(const Key('sync-status-panel')), findsOneWidget);
      expect(find.text('Saved on device'), findsOneWidget);

      // Child resumes the saved activity offline and stops cleanly.
      final resumeBtn = find.byKey(const Key('offline-resume-play'));
      await tester.ensureVisible(resumeBtn);
      await tester.tap(resumeBtn);
      await h.settle(tester);

      final game = tester.widget<StarsNotCloudsScreen>(
        find.byType(StarsNotCloudsScreen),
      );
      expect(game.runId, runId);
      expect(game.manifest?.contentVersion, '2026.12.2');
      expect(game.manifest?.timing['inter_trial_gap_ms'], 600);
      expect(game.savedEventIds, {
        starsResponseId(runId, 0),
        starsResponseId(runId, 1),
      });

      await tester.tap(find.byKey(const Key('stars-stop')));
      await h.settle(tester);
      await tester.tap(find.text('Back to activities'));
      await h.settle(tester);

      // The result is still queued locally when the connection is down.
      expect(find.text('Waiting to sync'), findsOneWidget);
      expect(
        find.text('Saved on this device. Waiting to sync.'),
        findsOneWidget,
      );
      expect(find.text('Reconnect and sync'), findsOneWidget);

      // Reconnect and tap Reconnect and sync: events upload, run closes, and badge shows Synced.
      online = true;
      final retrySync = find.byKey(const Key('retry-play-sync'));
      await tester.ensureVisible(retrySync);
      await tester.tap(retrySync);
      await h.settle(tester);

      expect(patchCalls, 1);
      expect(
        uploadedEventIds,
        containsAll([
          starsResponseId(runId, 0),
          starsResponseId(runId, 1),
          starsQuitId(runId),
        ]),
      );
      expect(find.text('Synced'), findsOneWidget);
      expect(find.text('All saved results have synced.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Today resumes an open which_word run via server accepted IDs', (
    tester,
  ) async {
    const runId = '3e9a50ef-6b79-4d2c-a3b5-9c1009911a22';
    final store = (await tester.runAsync(
      () => EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
    ))!;
    final queue = EventQueue(
      store: store,
      send: (events) async =>
          EventBatchResult(accepted: events.length, duplicates: 0, rejected: 0),
    );
    addTearDown(() async {
      queue.dispose();
      await store.close();
    });

    final h = AppHarness(signedIn: true)..queue = queue;
    h.serverChildren.add(childJson('child', 'Ali'));
    String? requestedContentVersion;
    h.http
      ..on(
        'GET',
        '/children/child/today',
        (_) => FakeResponse(200, {
          'phase': 'week1',
          'day_index': 1,
          'activities': [whichWord],
          'resumable_run': {
            'session_id': 'session-word',
            'run_id': runId,
            'activity': whichWord,
            'activity_version': '1.0.0',
            'content_version': '2026.12.1',
            'trial_order': const [],
            'accepted_event_ids': [assessmentResponseId(whichWord, runId, 0)],
          },
        }),
      )
      ..on('GET', '/catalog/activities/which_word', (request) {
        requestedContentVersion = request.query['content_version'] as String?;
        return const FakeResponse(200, {
          'activity': whichWord,
          'activity_version': '1.0.0',
          'content_version': '2026.12.1',
          'review_status': 'provisional_pending_content_review',
          'locales': ['en', 'ur', 'ur-Latn'],
          'timing': {
            'rounds': 4,
            'replay_allowed': true,
            'pause_allowed': true,
          },
          'assets': {
            'pairs': [
              {'first': 'cat', 'second': 'bat'},
              {'first': 'coat', 'second': 'goat'},
            ],
          },
          'trial_schema': {},
        });
      });

    await h.pump(tester);
    await tester.tap(find.byKey(const Key('child-child')));
    await h.settle(tester);
    await tester.tap(find.text('Continue activity'));
    await h.settle(tester);

    final screen = tester.widget<AssessmentScreen>(
      find.byType(AssessmentScreen),
    );
    expect(requestedContentVersion, '2026.12.1');
    expect(screen.activity, whichWord);
    expect(screen.runId, runId);
    expect(screen.manifest?.contentVersion, '2026.12.1');
    expect(screen.savedEventIds, {assessmentResponseId(whichWord, runId, 0)});
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
