import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/garden_guardian/garden_engine.dart';
import 'package:safar_game_lab/games/puzzles/puzzle_model.dart';

void main() {
  test(
    'garden counts thirsty watering, healthy mistakes and missed windows',
    () {
      final game = GardenEngine(PuzzleMode.practice, random: Random(2))
        ..start();
      game.update(.9);
      final thirsty = game.plants.first;
      final healthy = game.plants.last;
      expect(game.beginDrag(GardenEngine.dock), isTrue);
      game.move(thirsty.position);
      for (var i = 0; i < 35; i++) {
        game.update(.02);
      }
      expect(game.watered, 1);
      expect(thirsty.growth, greaterThan(0));
      game.move(healthy.position);
      for (var i = 0; i < 35; i++) {
        game.update(.02);
      }
      expect(game.unnecessary, 1);
      expect(healthy.growth, 0);
      expect(game.actionAccuracy, .5);
      game.interruptInput();
      final firstWindow = game.thirstWindow;
      for (var i = 0; i < 710 && !game.complete; i++) {
        game.update(.08);
      }
      expect(game.complete, isTrue);
      expect(game.thirstWindow, lessThan(firstWindow));
      expect(game.missed, greaterThan(0));
      final events =
          game.telemetry.toJson()['events'] as List<Map<String, Object?>>;
      final watered = events.firstWhere(
        (e) => e['type'] == 'garden_thirsty_plant_watered',
      );
      expect(watered['reactionMs'], isA<int>());
      expect(watered['stimulusId'], isA<int>());
    },
  );
}
