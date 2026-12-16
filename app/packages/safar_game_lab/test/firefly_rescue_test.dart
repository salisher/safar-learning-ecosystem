import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/firefly_rescue/firefly_model.dart';
import 'package:safar_game_lab/main.dart';
import 'package:safar_game_lab/telemetry/game_telemetry.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'all forest levels record reactions, target changes, misses and points',
    () {
      final model = FireflyModel(random: Random(10))..begin();
      final first = model.target;
      model.advance(.25);
      model.tap(model.flies.firstWhere((fly) => fly.hue != first));
      model.tap(model.flies.firstWhere((fly) => fly.hue == first));
      model.advance(9);
      model.advance(1);
      expect(model.target, isNot(first));
      while (!model.finished) {
        if (model.levelComplete) model.nextLevel();
        if (model.accepting) {
          for (final fly in model.flies.where(
            (fly) => fly.hue == model.target,
          )) {
            model.tap(fly);
          }
        }
        model.advance(1);
      }
      final session = model.telemetry.toJson();
      final events = session['events'] as List<Map<String, Object?>>;
      expect(session['outcome'], 'completed');
      expect(session['correct'], 28);
      expect(session['incorrect'], 1);
      expect(session['missed'], 1);
      expect(model.score, 280);
      expect((session['levels'] as Map).length, 3);
      expect(
        events.firstWhere(
          (event) => event['type'] == 'firefly_tapped',
        )['reactionMs'],
        250,
      );
    },
  );

  testWidgets('forest tutorial, pause, restart and dashboard export', (
    tester,
  ) async {
    await tester.pumpWidget(const SafarGameLab());
    final play = find.byKey(const ValueKey('Play Firefly Rescue'));
    await tester.ensureVisible(play);
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(
      find.text('Watch the lantern. Tap fireflies that glow the same colour.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Start game'));
    await tester.pump();
    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Taking a break?'), findsOneWidget);
    await tester.tap(find.text('Keep playing'));
    await tester.pump();
    await tester.tap(find.byTooltip('Restart'));
    await tester.pump();
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Safar Game Lab'), findsOneWidget);
    final sessions = await tester.runAsync(
      () async =>
          (jsonDecode(await LocalGameTelemetry.instance.exportJson())
                  as Map)['sessions']
              as List,
    );
    expect(sessions, hasLength(2));
    expect(
      sessions!.map((s) => s['outcome']),
      containsAll(['restarted', 'left_game']),
    );
    expect(
      sessions.expand((s) => s['events'] as List).map((e) => e['type']),
      containsAll(['paused', 'resumed']),
    );
  });
}
