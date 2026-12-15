import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/models.dart';
import 'package:safar/events/event_queue.dart';
import 'package:safar/events/event_store.dart';
import 'package:safar/l10n/gen/app_localizations.dart';
import 'package:safar/locale_controller.dart';
import 'package:safar/services.dart';
import 'package:safar/ui/assessment_screen.dart';
import 'package:safar/ui/copy_the_pattern_screen.dart';
import 'package:safar/ui/game_launcher.dart';
import 'package:safar/ui/stars_not_clouds_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

void main() {
  sqfliteFfiInit();

  test(
    'GameLauncher registers all four playable games with bundled content',
    () {
      for (final key in [
        starsNotClouds,
        watchThePond,
        whichWord,
        copyThePattern,
      ]) {
        expect(GameLauncher.isRegistered(key), isTrue);
        expect(GameLauncher.hasBundledContent(key, '2026.12.1'), isTrue);
        expect(GameLauncher.hasBundledContent(key, '2026.12.2'), isFalse);
      }
      expect(GameLauncher.isRegistered('level_choice'), isFalse);
    },
  );

  test('copyPatternTrials produces deterministic 10-trial sets for Day 3 and Day 7', () {
    final day3 = copyPatternTrials(secondSet: false);
    final day7 = copyPatternTrials(secondSet: true);
    expect(day3, hasLength(10));
    expect(day7, hasLength(10));
    expect(day3.map((t) => t.length).toList(), [2, 2, 3, 3, 4, 4, 5, 5, 6, 6]);
    expect(
      day3.first.sequence,
      copyPatternTrials(secondSet: false).first.sequence,
    );
    expect(day3.first.sequence, isNot(day7.first.sequence));
    for (final trial in [...day3, ...day7]) {
      expect(trial.sequence.toSet(), hasLength(trial.length));
    }
  });

  testWidgets(
    'CopyThePatternScreen emits exact signal-map payloads with UUIDv5 IDs and pause/resume',
    (tester) async {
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

      const runUuid = '11111111-2222-4333-8444-555555555555';
      final manifest = ActivityManifest(
        activity: copyThePattern,
        activityVersion: '1.0.0',
        contentVersion: '2026.12.1',
        reviewStatus: 'provisional_pending_content_review',
        locales: const ['en', 'ur', 'ur-Latn'],
        timing: const {
          'trial_count': 2,
          'grid_size': 9,
          'lengths': [2, 2],
          'highlight_ms': 40,
          'inter_step_gap_ms': 20,
          'set_a_seed': 419,
          'set_b_seed': 733,
          'second_set_min_day': 7,
          'pause_allowed': true,
        },
        assets: const {
          'grid_cols': 3,
          'grid_rows': 3,
          'tile_kind': 'styled_block',
        },
        trialSchema: const {},
      );
      final trials = copyPatternTrials(
        secondSet: false,
        timing: manifest.timing,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CopyThePatternScreen(
            childId: 'child-1',
            sessionId: 'session-1',
            runId: runUuid,
            dayIndex: 3,
            queue: queue,
            manifest: manifest,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Start trial 0, wait for 2-block pattern demo to finish.
      await tester.tap(find.byKey(const Key('copy-pattern-start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Pause and resume cleanly before tapping.
      await tester.tap(find.byKey(const Key('activity-pause')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('copy-pattern-start')), findsOneWidget);
      await tester.tap(find.byKey(const Key('copy-pattern-start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Tap trial 0 in exact order -> correct_order: true.
      for (final block in trials[0].sequence) {
        await tester.tap(find.byKey(Key('pattern-block-$block')));
        await tester.pump();
      }
      // The next round starts after the real SQLite write and the timed demo.
      final l10n = AppLocalizations.of(
        tester.element(find.byType(CopyThePatternScreen)),
      );
      final roundTwo = find.text(l10n.copyPatternRound(2, trials.length));
      final tapPrompt = find.text(l10n.copyPatternTap);
      for (
        var i = 0;
        i < 100 &&
            (roundTwo.evaluate().isEmpty || tapPrompt.evaluate().isEmpty);
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(roundTwo, findsOneWidget);
      expect(tapPrompt, findsOneWidget);

      // Tap trial 1 in reversed order -> correct_order: false.
      for (final block in trials[1].sequence.reversed) {
        await tester.tap(find.byKey(Key('pattern-block-$block')));
        await tester.pump();
      }
      for (
        var i = 0;
        i < 30 && find.byKey(const Key('copy-pattern-done')).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 30));
      }

      final pending = (await tester.runAsync(() => store.pending(null)))!;
      expect(pending, hasLength(2));
      expect(pending[0].eventId, copyPatternResponseId(runUuid, 0));
      expect(pending[1].eventId, copyPatternResponseId(runUuid, 1));
      expect(Uuid.isValidUUID(fromString: pending[0].eventId), isTrue);
      expect(pending[0].body['activity'], copyThePattern);
      expect(pending[0].body['activity_version'], '1.0.0');
      expect(pending[0].body['payload'], {
        'sequence_length': 2,
        'correct_order': true,
      });
      expect(pending[1].body['payload'], {
        'sequence_length': 2,
        'correct_order': false,
      });
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byKey(const Key('copy-pattern-done')), findsOneWidget);
    },
  );

  testWidgets(
    'B01/F01 acceptance: start Copy the Pattern, close and resume offline, reconnect, store each event once',
    (tester) async {
      final db = (await tester.runAsync(
        () =>
            EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
      ))!;
      addTearDown(() async => db.close());

      const childId = 'c0000000-0000-4000-8000-000000000001';
      const sessionId = 'a0000000-0000-4000-8000-000000000001';
      const runId = 'b0000000-0000-4000-8000-000000000001';
      final shortManifestJson = {
        'activity': copyThePattern,
        'activity_version': '1.0.0',
        'content_version': '2026.12.1',
        'review_status': 'provisional_pending_content_review',
        'locales': ['en', 'ur', 'ur-Latn'],
        'timing': {
          'trial_count': 2,
          'grid_size': 9,
          'lengths': [2, 2],
          'highlight_ms': 30,
          'inter_step_gap_ms': 15,
          'set_a_seed': 419,
          'set_b_seed': 733,
          'second_set_min_day': 7,
          'pause_allowed': true,
        },
        'assets': {'grid_cols': 3, 'grid_rows': 3, 'tile_kind': 'styled_block'},
        'trial_schema': {
          'event_types': ['response', 'quit', 'skip'],
          'response_fields': {
            'sequence_length': 'int',
            'correct_order': 'bool',
          },
        },
      };
      final trials = copyPatternTrials(
        secondSet: false,
        timing: Map<String, dynamic>.from(shortManifestJson['timing']! as Map),
      );

      final storedEvents = <String, Map<String, dynamic>>{};
      var online = true;
      var runEnded = false;

      void wireBackend(AppHarness h) {
        h.serverChildren.add(childJson(childId, 'Ali'));
        h.http
          ..on('GET', '/children/$childId/today', (_) {
            if (!online) return const FakeResponse.offline();
            return FakeResponse(200, {
              'child_id': childId,
              'phase': 'week1',
              'day_index': 3,
              'activities': [copyThePattern],
              'finished_activities': runEnded ? [copyThePattern] : <String>[],
            });
          })
          ..on('GET', '/children/$childId/week1-progress', (_) {
            if (!online) return const FakeResponse.offline();
            return const FakeResponse(200, {
              'child_id': childId,
              'total_days': 7,
              'completed_day_indices': [1, 2],
            });
          })
          ..on(
            'GET',
            '/catalog/activities/$copyThePattern',
            (_) => online
                ? FakeResponse(200, shortManifestJson)
                : const FakeResponse.offline(),
          )
          ..on('POST', '/sessions', (_) {
            if (!online) return const FakeResponse.offline();
            return const FakeResponse(201, {
              'id': sessionId,
              'child_id': childId,
              'started_at': '2026-12-10T00:00:00Z',
              'ended_at': null,
            });
          })
          ..on('POST', '/activity-runs', (_) {
            if (!online) return const FakeResponse.offline();
            return const FakeResponse(201, {
              'id': runId,
              'session_id': sessionId,
              'activity': copyThePattern,
              'activity_version': '1.0.0',
              'content_version': '2026.12.1',
              'day_index': 3,
              'status': 'started',
              'started_at': '2026-12-10T00:00:00Z',
              'ended_at': null,
            });
          })
          ..on('POST', '/events/batch', (req) {
            if (!online) return const FakeResponse.offline();
            final list = ((req.data as Map)['events'] as List)
                .cast<Map<String, dynamic>>();
            var accepted = 0;
            var duplicates = 0;
            for (final ev in list) {
              final id = ev['event_id'] as String;
              if (storedEvents.containsKey(id)) {
                duplicates++;
              } else {
                storedEvents[id] = ev;
                accepted++;
              }
            }
            return FakeResponse(200, {
              'accepted': accepted,
              'duplicates': duplicates,
              'rejected': 0,
              'rejected_events': <Map<String, dynamic>>[],
            });
          })
          ..on('PATCH', '/activity-runs/$runId', (_) {
            if (!online) return const FakeResponse.offline();
            runEnded = true;
            return const FakeResponse(200, {
              'id': runId,
              'session_id': sessionId,
              'activity': copyThePattern,
              'activity_version': '1.0.0',
              'content_version': '2026.12.1',
              'day_index': 3,
              'status': 'completed',
              'started_at': '2026-12-10T00:00:00Z',
              'ended_at': '2026-12-10T00:05:00Z',
            });
          });
      }

      // 1. Online start of Copy the Pattern, answer trial 0, then lose connection & close app.
      final first = AppHarness(signedIn: true);
      wireBackend(first);
      first.queue = EventQueue(store: db, send: first.api.postEventBatch);
      addTearDown(first.queue!.dispose);

      await first.pump(tester);
      await tester.tap(find.byKey(const Key('child-$childId')));
      await first.settle(tester);

      final play = find.byKey(const Key('play-$copyThePattern'));
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('mood-skip')));
      await first.settle(tester);

      // Start and complete trial 0, while offline so it stays queued locally.
      online = false;
      await tester.tap(find.byKey(const Key('copy-pattern-start')));
      await tester.pumpAndSettle();
      for (final block in trials[0].sequence) {
        await tester.tap(find.byKey(Key('pattern-block-$block')));
        await tester.pump();
      }
      for (var i = 0; i < 20 && first.queue!.pendingCount < 1; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(first.queue!.pendingCount, 1);
      expect(storedEvents, isEmpty);

      // 2. Simulate closing and reopening the app while still offline.
      await tester.pumpWidget(const SizedBox.shrink());
      final reopened = AppHarness(signedIn: true);
      wireBackend(reopened);
      // Share persisted onboarding/play-start storage across restart.
      reopened.onboardingStore.values.addAll(first.onboardingStore.values);
      reopened.queue = EventQueue(store: db, send: reopened.api.postEventBatch);
      addTearDown(reopened.queue!.dispose);
      await tester.runAsync(() => reopened.queue!.start());

      await reopened.pump(tester);
      await tester.tap(find.byKey(const Key('child-$childId')));
      await reopened.settle(tester);
      expect(find.byKey(const Key('offline-resume-card')), findsOneWidget);

      // Resume Copy the Pattern offline — skips answered trial 0 and plays trial 1.
      await tester.tap(find.byKey(const Key('offline-resume-play')));
      await reopened.settle(tester);
      await tester.tap(find.byKey(const Key('copy-pattern-start')));
      await tester.pumpAndSettle();
      for (final block in trials[1].sequence) {
        await tester.tap(find.byKey(Key('pattern-block-$block')));
        await tester.pump();
      }
      for (var i = 0; i < 20 && reopened.queue!.pendingCount < 2; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(reopened.queue!.pendingCount, 2);
      await reopened.settle(tester);

      // Finish screen returns to Today; now reconnect and sync.
      online = true;
      await tester.tap(find.byKey(const Key('copy-pattern-done')));
      await reopened.settle(tester);
      final outcome = (await tester.runAsync(reopened.queue!.syncNow))!;
      expect(outcome.ok, isTrue);
      await reopened.settle(tester);

      // Confirm both events landed once with exact signal-map payload and UUIDv5 IDs.
      expect(storedEvents, hasLength(2));
      expect(storedEvents.keys.toSet(), {
        copyPatternResponseId(runId, 0),
        copyPatternResponseId(runId, 1),
      });
      for (final ev in storedEvents.values) {
        expect(ev['activity'], copyThePattern);
        expect(ev['activity_version'], '1.0.0');
        expect(ev['payload'], {'sequence_length': 2, 'correct_order': true});
      }
      expect(runEnded, isTrue);
    },
  );

  for (final language in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    testWidgets(
      'CopyThePatternScreen renders cleanly at 2x scale in ${language.name}',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final h = AppHarness(signedIn: true);
        await tester.runAsync(() async {
          await h.locale.set(language);
          await h.comfort.setCalmMode(true);
          await h.comfort.setReducedMotion(true);
        });
        final store = (await tester.runAsync(
          () => EventStore.open(
            inMemoryDatabasePath,
            factory: databaseFactoryFfi,
          ),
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

        await tester.pumpWidget(
          ServicesScope(
            services: h.services,
            child: MaterialApp(
              locale: language.locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => Directionality(
                textDirection: language.textDirection,
                child: child!,
              ),
              home: CopyThePatternScreen(
                childId: 'child-1',
                sessionId: 'session-1',
                runId: '11111111-2222-4333-8444-555555555555',
                dayIndex: 3,
                queue: queue,
                comfort: h.comfort,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final start = find.byKey(const Key('copy-pattern-start'));
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        await tester.tap(start);
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const Key('pattern-block-0')), findsOneWidget);
        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('pattern-block-0'))),
          ),
          language.textDirection,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
