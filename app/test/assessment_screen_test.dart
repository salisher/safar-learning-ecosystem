import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/models.dart';
import 'package:safar/events/event_queue.dart';
import 'package:safar/events/event_store.dart';
import 'package:safar/l10n/gen/app_localizations.dart';
import 'package:safar/ui/assessment_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

void main() {
  sqfliteFfiInit();

  test('Pond has fixed rare targets and different fixed distractors', () {
    final first = pondTrials(secondSet: false);
    final second = pondTrials(secondSet: true);
    expect(first, pondTrials(secondSet: false));
    expect(first, hasLength(120));
    expect(first.where((trial) => trial.target), hasLength(30));
    expect(second.where((trial) => trial.target), hasLength(30));
    expect(first.where((trial) => trial.distractor), hasLength(12));
    expect(second.where((trial) => trial.distractor), hasLength(12));
    expect(
      first.indexed
          .where((entry) => entry.$2.distractor)
          .map((entry) => entry.$1),
      isNot(
        second.indexed
            .where((entry) => entry.$2.distractor)
            .map((entry) => entry.$1),
      ),
    );
  });

  for (final activity in [watchThePond, whichWord]) {
    testWidgets('$activity writes one versioned trial before syncing', (
      tester,
    ) async {
      final store = (await tester.runAsync(
        () =>
            EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
      ))!;
      final sent = <Map<String, dynamic>>[];
      final prompts = <String>[];
      final queue = EventQueue(
        store: store,
        send: (events) async {
          sent.addAll(events);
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
          home: AssessmentScreen(
            childId: 'child',
            sessionId: 'session',
            runId: 'run',
            activity: activity,
            dayIndex: 2,
            queue: queue,
            playPrompt: (word) async => prompts.add(word),
          ),
        ),
      );
      final start = find.byKey(const Key('assessment-start'));
      expect(Directionality.of(tester.element(start)), TextDirection.rtl);
      await tester.tap(start);
      await tester.pump();
      if (activity == watchThePond) {
        await tester.pump(const Duration(milliseconds: 1200));
      } else {
        expect(find.byKey(const Key('word-bat')), findsNothing);
        await tester.tap(find.byKey(const Key('word-listen')));
        await tester.pumpAndSettle();
        expect(prompts, ['cat']);
        await tester.tap(find.byKey(const Key('word-bat')));
      }
      for (var i = 0; i < 20 && queue.pendingCount == 0; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      final event = (await tester.runAsync(() => store.pending(null)))!.single;
      expect(Uuid.isValidUUID(fromString: event.eventId), isTrue);
      expect(
        event.body['activity_version'],
        activity == watchThePond ? '2.0.0' : '1.0.0',
      );
      expect(event.body['event_type'], 'response');
      final payload = event.body['payload'] as Map;
      if (activity == watchThePond) {
        final first = pondTrials(secondSet: false).first;
        expect(payload, {
          'trial_type': first.target ? 'target' : 'nontarget',
          'responded': false,
          'reaction_ms': null,
          'time_bucket': 0,
          'distractor': first.distractor,
        });
      } else {
        expect(payload, {
          'target': 'cat',
          'selected': 'bat',
          'reaction_ms': isA<int>(),
        });
      }
      expect(sent, isEmpty);
      expect((await tester.runAsync(queue.syncNow))!.delivered, 1);
      expect(sent.single['event_id'], event.eventId);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'which_word uses deterministic UUIDv5 IDs and resumes at the next unanswered trial',
    (tester) async {
      const runId = '6d658a4b-4a30-4f7c-8a73-128fd5bc142e';
      final store = (await tester.runAsync(
        () =>
            EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
      ))!;
      final prompts = <String>[];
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
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AssessmentScreen(
            childId: 'child',
            sessionId: 'session',
            runId: runId,
            activity: whichWord,
            dayIndex: 1,
            queue: queue,
            savedEventIds: {assessmentResponseId(whichWord, runId, 0)},
            playPrompt: (word) async => prompts.add(word),
          ),
        ),
      );

      // Trial 0 (cat/bat) was already saved, so trial 1 (coat/goat) is next.
      await tester.tap(find.byKey(const Key('assessment-start')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('word-listen')));
      await tester.pumpAndSettle();
      expect(prompts, ['goat']);
      await tester.tap(find.byKey(const Key('word-goat')));
      for (var i = 0; i < 20 && queue.pendingCount == 0; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      final saved = (await tester.runAsync(() => store.pending(null)))!.single;
      expect(saved.eventId, assessmentResponseId(whichWord, runId, 1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'which_word uses pinned manifest pairs and audio on play and replay',
    (tester) async {
      final store = (await tester.runAsync(
        () =>
            EventStore.open(inMemoryDatabasePath, factory: databaseFactoryFfi),
      ))!;
      final prompts = <String>[];
      const audio = MethodChannel('safar/word_audio');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(audio, (call) async {
        if (call.method == 'play') prompts.add(call.arguments as String);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(audio, null));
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
        activity: whichWord,
        activityVersion: '1.0.0',
        contentVersion: '2026.12.2',
        reviewStatus: 'approved',
        locales: ['en', 'ur', 'ur-Latn'],
        timing: {'rounds': 2, 'replay_allowed': true, 'pause_allowed': true},
        assets: {
          'pairs': [
            {
              'first': 'sun',
              'second': 'bun',
              'first_audio': 'assets/which_word/reviewed/sun.wav',
              'second_audio': 'assets/which_word/reviewed/bun.wav',
            },
          ],
        },
        trialSchema: {},
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AssessmentScreen(
            childId: 'child',
            sessionId: 'session',
            runId: 'run',
            activity: whichWord,
            dayIndex: 1,
            queue: queue,
            manifest: manifest,
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('assessment-start')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('word-listen')));
      await tester.pumpAndSettle();
      expect(prompts, ['assets/which_word/reviewed/sun.wav']);
      expect(find.byKey(const Key('word-sun')), findsOneWidget);
      expect(find.byKey(const Key('word-bun')), findsOneWidget);

      // Replay plays the word again without advancing the trial.
      await tester.tap(find.byKey(const Key('word-replay')));
      await tester.pumpAndSettle();
      expect(prompts, List.filled(2, 'assets/which_word/reviewed/sun.wav'));
      expect(queue.pendingCount, 0);

      // Pause and resume returns cleanly to the trial.
      await tester.tap(find.byKey(const Key('activity-pause')));
      await tester.pump();
      expect(find.text('Game paused'), findsOneWidget);
      await tester.tap(find.byKey(const Key('assessment-start')));
      await tester.pump();
      expect(find.byKey(const Key('word-listen')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
