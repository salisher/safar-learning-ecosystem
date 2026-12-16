import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/jungle_expedition/jungle_engine.dart';
import 'package:safar_game_lab/games/jungle_expedition/jungle_levels.dart';
import 'package:safar_game_lab/games/puzzles/puzzle_model.dart';

void main() {
  test('one expedition progresses through solvable clearings and logs the full route', () {
    final game = JungleEngine(PuzzleMode.assessment)..start();
    var steps = 0;
    for (var clearing = 0; clearing < jungleTrail.length; clearing++) {
      expect(game.map, same(jungleTrail[clearing]));
      final path = game.map.shortest(game.position, game.items)!;
      steps += path.length - 1;
      for (final cell in path.skip(1)) {
        game.beginPath(game.position);
        game.extend(cell);
        game.commit();
        for (var frame = 0; frame < 5; frame++) {
          game.update(.08);
        }
      }
      expect(game.discovered, isTrue);
      if (clearing < jungleTrail.length - 1) {
        expect(game.complete, isFalse);
        game.update(1.3);
      }
    }
    expect(game.complete, isTrue);
    final session = game.telemetry.toJson();
    final events = session['events'] as List<Map<String, Object?>>;
    expect(
      events.where((e) => e['type'] == 'treasure_discovered'),
      hasLength(jungleTrail.length),
    );
    expect(
      events.firstWhere((e) => e['type'] == 'level_completed')['data'],
      containsPair('actualPathLength', steps),
    );
    expect(session['mode'], 'assessment');
  });
}
