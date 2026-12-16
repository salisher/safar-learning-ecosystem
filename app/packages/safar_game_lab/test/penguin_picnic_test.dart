import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/penguin_picnic/penguin_engine.dart';
import 'package:safar_game_lab/games/puzzles/puzzle_model.dart';

void main() {
  test(
    'penguin play distinguishes catches, misses and rubbish and speeds up',
    () {
      final game = PenguinEngine(PuzzleMode.practice, random: Random(17))
        ..start();
      final startSpeed = game.pace;
      void drop(SnowDrop kind, double x, double y) {
        game.falling.add(
          FallingItem(
            game.falling.length,
            kind,
            x,
            .20,
            game.stimulus('test_drop'),
          )..y = y,
        );
      }

      drop(SnowDrop.fish, .50, .86);
      drop(SnowDrop.rubbish, .50, .86);
      drop(SnowDrop.fish, .14, .97);
      game.update(.08);
      expect([game.catches, game.wrong, game.misses], [1, 1, 1]);
      drop(SnowDrop.fish, .72, .20);
      game.beginDrag(.72);
      for (var i = 0; i < 7; i++) {
        game.update(.04);
      }
      game.move(.20);
      game.move(.37);
      game.endDrag();
      final events =
          game.telemetry.toJson()['events'] as List<Map<String, Object?>>;
      expect(
        events.firstWhere(
          (event) => event['type'] == 'penguin_aligned_to_fish',
        )['reactionMs'],
        isA<int>(),
      );
      expect(
        events.firstWhere((event) => event['type'] == 'penguin_drag')['data'],
        containsPair('reversals', 2),
      );
      for (var i = 0; i < 620 && !game.complete; i++) {
        game.update(.08);
      }
      expect(game.complete, isTrue);
      expect(game.pace, greaterThan(startSpeed));
    },
  );
}
