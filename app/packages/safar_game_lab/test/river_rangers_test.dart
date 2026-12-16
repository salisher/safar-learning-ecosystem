import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/river_rangers/river_model.dart';
import 'package:safar_game_lab/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('three river crossings use moving platforms, checkpoints and stars', () {
    final model = RiverModel(random: Random(4))..begin();
    final p = model.rows[1].first;
    final start = model.position(p);
    model.advance(.2);
    expect(model.position(p), isNot(start));
    while (!model.finished) {
      if (model.levelComplete) model.nextLevel();
      for (var step = 0; step < 2000 && !model.levelComplete; step++) {
        if (model.jump == null && !model.recovering && !model.crossed) {
          final candidates =
              model.rows[model.nextRow]
                  .where(
                    (p) =>
                        model.inReach(p) &&
                        !model.blocked(p, model.time + RiverModel.jumpSeconds),
                  )
                  .toList()
                ..sort(
                  (a, b) => (b.hasStar ? 1 : 0).compareTo(a.hasStar ? 1 : 0),
                );
          if (candidates.isNotEmpty) model.tap(candidates.first);
        }
        model.advance(.05);
      }
      expect(
        model.levelComplete,
        isTrue,
        reason: 'Level ${model.level} must be crossable.',
      );
    }
    expect(model.crossings, 3);
    expect(model.stars, greaterThan(0));
    expect(model.score, greaterThan(75));
    final data = model.telemetry.toJson();
    final events = data['events'] as List<Map<String, Object?>>;
    expect(
      events.where((event) => event['type'] == 'river_checkpoint_reached'),
      hasLength(3),
    );
    expect(
      events
          .where((event) => event['type'] == 'river_jump_chosen')
          .first['reactionMs'],
      isA<int>(),
    );
  });

  test('early and unsafe jumps record mistakes and a safe recovery', () {
    final model = RiverModel(random: Random(7))..begin();
    void land(RiverPlatform p) {
      while (!model.inReach(p)) {
        model.advance(.05);
      }
      model.tap(p);
      model.advance(.48);
    }

    while (!model.levelComplete) {
      if (model.crossed) {
        model.advance(.7);
      } else {
        land(model.rows[model.nextRow].first);
      }
    }
    model.nextLevel();
    land(model.rows[1].last);
    final opposite = model.rows[2].first;
    for (var i = 0; i < 400 && model.inReach(opposite); i++) {
      model.advance(.05);
    }
    expect(model.inReach(opposite), isFalse);
    model.tap(opposite);
    final obstacle = model.rows[2].last;
    for (
      var i = 0;
      i < 400 && !model.blocked(obstacle, model.time + .48);
      i++
    ) {
      model.advance(.05);
    }
    expect(model.blocked(obstacle, model.time + .48), isTrue);
    model.tap(obstacle);
    model.advance(.48);
    expect(model.recovering, isTrue);
    model.advance(.8);
    expect(model.turtle, model.checkpoint);
    land(model.rows[1].first);
    final events =
        model.telemetry.toJson()['events'] as List<Map<String, Object?>>;
    expect(
      events.map((e) => e['type']),
      containsAll([
        'river_premature_jump',
        'river_unsuccessful_jump',
        'river_returned_to_checkpoint',
        'river_recovered_after_mistake',
      ]),
    );
  });

  testWidgets('river gameplay and navigation fit a narrow viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const SafarGameLab());
    final play = find.byKey(const ValueKey('Play River Rangers'));
    await tester.scrollUntilVisible(play, 320);
    await tester.tap(play);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start game'));
    await tester.pump();
    final lily = find.bySemanticsLabel('Row 1 right lily pad');
    await tester.tap(lily);
    for (var i = 0; i < 32; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Score 15'), findsOneWidget);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Taking a break?'), findsOneWidget);
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Safar Game Lab'), findsOneWidget);
    semantics.dispose();
  });
}
