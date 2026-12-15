import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/api_client.dart';
import 'package:safar/api/models.dart';
import 'package:safar/events/event_queue.dart';
import 'package:safar/events/event_store.dart';
import 'package:safar/l10n/gen/app_localizations.dart';
import 'package:safar/ui/stars_not_clouds_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

void main() {
  sqfliteFfiInit();

  testWidgets(
    'offline trial responses are saved before the queue uploads them',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = (await tester.runAsync(
        () =>
            EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
      ))!;
      var online = false;
      final received = <Map<String, dynamic>>[];
      final queue = EventQueue(
        store: store,
        send: (events) async {
          if (!online) throw const ApiException(ApiErrorKind.network);
          received.addAll(events);
          return EventBatchResult(
            accepted: events.length,
            duplicates: 0,
            rejected: 0,
          );
        },
      );
      addTearDown(() async {
        queue.dispose();
        await store.close();
      });

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ur'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: StarsNotCloudsScreen(
            childId: 'child',
            sessionId: 'session',
            runId: 'run',
            ageBand: '5_7',
            queue: queue,
          ),
        ),
      );
      final start = find.byKey(const Key('stars-start'));
      expect(Directionality.of(tester.element(start)), TextDirection.rtl);
      await tester.tap(start);
      await tester.pump();
      expect(find.byKey(const Key('stars-target')), findsOneWidget);

      final stop = find.byKey(const Key('stars-stop'));
      final finish = find.byKey(const Key('stars-finish'));
      Future<void> waitForSaved(int count, Finder nextControl) async {
        for (var i = 0; i < 100; i++) {
          if (queue.pendingCount == count &&
              nextControl.evaluate().isNotEmpty) {
            return;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        expect(queue.pendingCount, count);
        expect(nextControl, findsOneWidget);
      }

      await tester.pump(const Duration(milliseconds: 750));
      await waitForSaved(1, stop);
      expect((await tester.runAsync(queue.syncNow))!.ok, isFalse);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await waitForSaved(2, stop);
      await tester.tap(stop);
      await waitForSaved(3, finish);
      expect(tester.takeException(), isNull);

      online = true;
      expect((await tester.runAsync(queue.syncNow))!.delivered, 3);
      expect(queue.pendingCount, 0);
      expect(received.map((e) => e['event_type']), [
        'response',
        'response',
        'quit',
      ]);
      expect(received.map((e) => e['activity_version']), everyElement('2.0.0'));
      final first = received[0]['payload'] as Map;
      final second = received[1]['payload'] as Map;
      expect(
        first.keys,
        unorderedEquals(['trial_type', 'responded', 'reaction_ms']),
      );
      expect(first['responded'], false);
      expect(first['reaction_ms'], isNull);
      expect(second['responded'], true);
      expect(second['reaction_ms'], isA<int>());
      expect(received[2]['payload'], {'trials_remaining': 78});
      final ids = received.map((e) => e['event_id'] as String).toSet();
      expect(ids.length, 3);
      expect(ids.every((id) => Uuid.isValidUUID(fromString: id)), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'shared play shell supports explicit Pause and Resume with manifest timing',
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

      const manifest = ActivityManifest(
        activity: starsNotClouds,
        activityVersion: '2.0.0',
        contentVersion: '2026.12.1',
        reviewStatus: 'approved',
        locales: ['en', 'ur', 'ur-Latn'],
        timing: {
          'stimulus_ms_by_age_band': {'5_7': 900, '8_10': 600, '11_12': 600},
          'inter_trial_gap_ms': 300,
          'pause_allowed': true,
        },
        assets: {},
        trialSchema: {},
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: StarsNotCloudsScreen(
            childId: 'child',
            sessionId: 'session',
            runId: 'run',
            ageBand: '8_10',
            queue: queue,
            manifest: manifest,
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('stars-start')));
      await tester.pump();
      expect(find.byKey(const Key('stars-target')), findsOneWidget);
      expect(find.byKey(const Key('activity-pause')), findsOneWidget);

      // Pause mid-trial: timer stops, no event is written, and Continue resumes cleanly.
      await tester.tap(find.byKey(const Key('activity-pause')));
      await tester.pump();
      expect(find.text('Game paused'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(queue.pendingCount, 0);

      // Resume and verify manifest timing (600ms for 8_10) records withheld trial.
      await tester.tap(find.byKey(const Key('stars-start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(queue.pendingCount, 0);
      await tester.pump(const Duration(milliseconds: 150));
      for (var i = 0; i < 20 && queue.pendingCount == 0; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(queue.pendingCount, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'shared play shell supports explicit Pause and Resume with manifest timing',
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

      const manifest = ActivityManifest(
        activity: starsNotClouds,
        activityVersion: '2.0.0',
        contentVersion: '2026.12.1',
        reviewStatus: 'approved',
        locales: ['en', 'ur', 'ur-Latn'],
        timing: {
          'stimulus_ms_by_age_band': {'5_7': 900, '8_10': 600, '11_12': 600},
          'inter_trial_gap_ms': 300,
          'pause_allowed': true,
        },
        assets: {},
        trialSchema: {},
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: StarsNotCloudsScreen(
            childId: 'child',
            sessionId: 'session',
            runId: 'run',
            ageBand: '8_10',
            queue: queue,
            manifest: manifest,
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('stars-start')));
      await tester.pump();
      expect(find.byKey(const Key('stars-target')), findsOneWidget);
      expect(find.byKey(const Key('activity-pause')), findsOneWidget);

      // Pause mid-trial: timer stops, no event is written, and Continue resumes cleanly.
      await tester.tap(find.byKey(const Key('activity-pause')));
      await tester.pump();
      expect(find.text('Game paused'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(queue.pendingCount, 0);

      // Resume and verify manifest timing (600ms for 8_10) records withheld trial.
      await tester.tap(find.byKey(const Key('stars-start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(queue.pendingCount, 0);
      await tester.pump(const Duration(milliseconds: 150));
      for (var i = 0; i < 20 && queue.pendingCount == 0; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(queue.pendingCount, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
