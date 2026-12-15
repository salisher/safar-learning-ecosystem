import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar/api/models.dart';
import 'package:safar/comfort_controller.dart';
import 'package:safar/events/event_queue.dart';
import 'package:safar/events/event_store.dart';
import 'package:safar/l10n/gen/app_localizations.dart';
import 'package:safar/locale_controller.dart';
import 'package:safar/services.dart';
import 'package:safar/ui/assessment_screen.dart';
import 'package:safar/ui/safar_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support/app_harness.dart';
import 'support/fake_http.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('comfort preferences apply live and survive app restart', (
    tester,
  ) async {
    final h = AppHarness(signedIn: true);
    h.serverChildren.add(childJson('child-1', 'Ali'));
    await h.pump(tester);

    // Open Settings from child picker.
    await tester.ensureVisible(find.byKey(const Key('picker-settings')));
    await tester.tap(find.byKey(const Key('picker-settings')));
    await h.settle(tester);
    expect(find.byKey(const Key('comfort-settings-panel')), findsOneWidget);

    // Toggle all 4 comfort preferences from their defaults.
    for (final key in [
      const Key('pref-calm-mode'),
      const Key('pref-reduced-motion'),
      const Key('pref-large-text'),
      const Key('pref-sound-enabled'),
    ]) {
      final finder = find.byKey(key);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await h.settle(tester);
    }

    expect(
      h.comfort.prefs,
      const ComfortPreferences(
        calmMode: true,
        reducedMotion: true,
        largeText: true,
        soundEnabled: false,
      ),
    );
    expect(h.comfortStore.value, isNotNull);

    // Verify live visual/accessibility effects in the widget tree.
    final ctx = tester.element(find.byKey(const Key('comfort-settings-panel')));
    expect(MediaQuery.of(ctx).disableAnimations, isTrue);
    expect(MediaQuery.textScalerOf(ctx).scale(16), greaterThanOrEqualTo(21.6));
    expect(
      Theme.of(ctx).scaffoldBackgroundColor,
      SafarTheme.latinCalm.scaffoldBackgroundColor,
    );

    // Simulate a full app restart with a fresh harness sharing persisted storage.
    await tester.pumpWidget(const SizedBox.shrink());
    final restarted = AppHarness(signedIn: true);
    restarted.serverChildren.add(childJson('child-1', 'Ali'));
    restarted.comfortStore.value = h.comfortStore.value;
    await tester.runAsync(restarted.comfort.load);
    await restarted.pump(tester);

    expect(
      restarted.comfort.prefs,
      const ComfortPreferences(
        calmMode: true,
        reducedMotion: true,
        largeText: true,
        soundEnabled: false,
      ),
    );

    await tester.ensureVisible(find.byKey(const Key('picker-settings')));
    await tester.tap(find.byKey(const Key('picker-settings')));
    await restarted.settle(tester);

    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('pref-calm-mode')))
          .value,
      isTrue,
    );
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('pref-reduced-motion')))
          .value,
      isTrue,
    );
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('pref-large-text')))
          .value,
      isTrue,
    );
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('pref-sound-enabled')))
          .value,
      isFalse,
    );
  });

  testWidgets(
    'Which word respects muted sound setting and allows turning sound back on',
    (tester) async {
      final h = AppHarness(signedIn: true);
      await tester.runAsync(() => h.comfort.setSoundEnabled(false));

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

      final played = <String>[];
      await tester.pumpWidget(
        ServicesScope(
          services: h.services,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: AssessmentScreen(
              childId: 'child-1',
              sessionId: 'session-1',
              runId: 'run-1',
              activity: whichWord,
              dayIndex: 2,
              queue: queue,
              playPrompt: (word) async => played.add(word),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('assessment-start')));
      await tester.pumpAndSettle();

      // Sound is muted: notice is shown, Listen is disabled, prompt not played.
      expect(find.byKey(const Key('word-sound-muted')), findsOneWidget);
      await tester.tap(find.byKey(const Key('word-listen')));
      await tester.pumpAndSettle();
      expect(played, isEmpty);

      // Turning sound back on from the notice enables listening immediately.
      await tester.tap(find.byKey(const Key('word-turn-sound-on')));
      await tester.pumpAndSettle();
      expect(h.comfort.prefs.soundEnabled, isTrue);
      expect(find.byKey(const Key('word-sound-muted')), findsNothing);

      await tester.tap(find.byKey(const Key('word-listen')));
      await tester.pumpAndSettle();
      expect(played, ['cat']);
      expect(find.byKey(const Key('word-cat')), findsOneWidget);
      expect(find.byKey(const Key('word-bat')), findsOneWidget);
    },
  );

  for (final language in [AppLanguage.urdu, AppLanguage.romanUrdu]) {
    final expectedDir = language == AppLanguage.urdu
        ? TextDirection.rtl
        : TextDirection.ltr;

    testWidgets(
      'key routes render cleanly at 2x text scale in ${language.name} (${expectedDir.name})',
      (tester) async {
        // Narrow phone viewport at 2.0x text scale.
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        // 1. Login screen (signed out).
        final signedOut = AppHarness(signedIn: false);
        await tester.runAsync(() => signedOut.locale.set(language));
        await signedOut.pump(tester);
        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('phone-field'))),
          ),
          expectedDir,
        );

        // 2. Signed-in routes: Child picker -> Child edit -> Progress -> Today -> Settings.
        await tester.pumpWidget(const SizedBox.shrink());
        final h = AppHarness(signedIn: true);
        await tester.runAsync(() => h.locale.set(language));
        h.serverChildren.add(childJson('child-1', 'Ali', avatar: 'fox'));
        h.http
          ..on(
            'GET',
            '/children/child-1/today',
            (_) => const FakeResponse(200, {
              'phase': 'week1',
              'day_index': 2,
              'activities': ['which_word', 'stars_not_clouds'],
              'reoffer': ['watch_the_pond'],
              'finished_activities': ['stars_not_clouds'],
            }),
          )
          ..on(
            'GET',
            '/children/child-1/week1-progress',
            (_) => const FakeResponse(200, {
              'child_id': 'child-1',
              'total_days': 7,
              'completed_day_indices': [1, 2],
            }),
          )
          ..on(
            'GET',
            '/children/child-1/plan',
            (_) => const FakeResponse(200, {
              'id': 'plan-1',
              'child_id': 'child-1',
              'status': 'active',
              'updated_at': '2026-12-08T00:00:00Z',
              'modules': [
                {'module': 'focus', 'weight': 0.45},
                {'module': 'reading', 'weight': 0.35},
                {'module': 'listening', 'weight': 0.20},
              ],
            }),
          );

        await h.pump(tester);

        // Child picker.
        expect(find.byKey(const Key('child-child-1')), findsOneWidget);
        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('child-child-1'))),
          ),
          expectedDir,
        );

        // Child edit screen.
        final editBtn = find.byKey(const Key('edit-child-child-1'));
        await tester.ensureVisible(editBtn);
        await tester.pumpAndSettle();
        await tester.tap(editBtn);
        await h.settle(tester);
        expect(find.byKey(const Key('edit-child-name')), findsOneWidget);
        Navigator.of(tester.element(find.byKey(const Key('edit-child-name'))))
            .pop();
        await h.settle(tester);

        // Guardian progress screen.
        final progressBtn = find.byKey(const Key('view-progress-child-1'));
        await tester.ensureVisible(progressBtn);
        await tester.pumpAndSettle();
        await tester.tap(progressBtn);
        await h.settle(tester);
        expect(find.byKey(const Key('progress-day-1')), findsOneWidget);
        Navigator.of(tester.element(find.byKey(const Key('progress-day-1'))))
            .pop();
        await h.settle(tester);

        // Settings screen.
        final settingsBtn = find.byKey(const Key('picker-settings'));
        await tester.ensureVisible(settingsBtn);
        await tester.pumpAndSettle();
        await tester.tap(settingsBtn);
        await h.settle(tester);
        expect(find.byKey(const Key('comfort-settings-panel')), findsOneWidget);
        Navigator.of(
          tester.element(find.byKey(const Key('comfort-settings-panel'))),
        ).pop();
        await h.settle(tester);

        // Today screen.
        final playBtn = find.byKey(const Key('child-child-1'));
        await tester.ensureVisible(playBtn);
        await tester.pumpAndSettle();
        await tester.tap(playBtn);
        await h.settle(tester);
        expect(find.byKey(const Key('activity-which_word')), findsOneWidget);

        // 3. Activity play shell (Which word with choices revealed at 2x).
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
              home: AssessmentScreen(
                childId: 'child-1',
                sessionId: 'session-1',
                runId: 'run-1',
                activity: whichWord,
                dayIndex: 2,
                queue: queue,
                playPrompt: (_) async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final startBtn = find.byKey(const Key('assessment-start'));
        await tester.ensureVisible(startBtn);
        await tester.pumpAndSettle();
        await tester.tap(startBtn);
        await tester.pumpAndSettle();
        final listenBtn = find.byKey(const Key('word-listen'));
        await tester.ensureVisible(listenBtn);
        await tester.pumpAndSettle();
        await tester.tap(listenBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('word-cat')), findsOneWidget);
        expect(find.byKey(const Key('word-bat')), findsOneWidget);
        expect(
          Directionality.of(tester.element(find.byKey(const Key('word-cat')))),
          expectedDir,
        );

        expect(tester.takeException(), isNull);
      },
    );
  }
}
