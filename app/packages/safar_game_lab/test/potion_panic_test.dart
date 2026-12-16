import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:safar_game_lab/games/potion_panic/potion_engine.dart';
import 'package:safar_game_lab/games/potion_panic/potion_levels.dart';
import 'package:safar_game_lab/games/puzzles/puzzle_model.dart';

void main() {
  void brew(PotionEngine game) {
    final recipe = game.recipe;
    game.hideRecipe();
    for (final ingredient in recipe.required) {
      game.add(ingredient);
    }
    expect(game.phase, PotionPhase.stirring);
    game.beginStir(0);
    for (var step = 1; step <= recipe.turns * 24 + 1; step++) {
      game.stir(step * pi / 12);
    }
    expect(game.celebrating, isTrue);
  }

  test('one run introduces previews, longer recipes and rule changes', () {
    final game = PotionEngine(PuzzleMode.assessment)..start();
    for (var index = 0; index < potionRecipes.length; index++) {
      expect(game.recipe, same(potionRecipes[index]));
      game.hideRecipe();
      game.checkIngredients();
      expect(game.omissions, game.recipe.required.length);
      brew(game);
      expect(game.complete, index == potionRecipes.length - 1);
      game.update(1.6);
    }
    final events =
        game.telemetry.toJson()['events'] as List<Map<String, Object?>>;
    expect(
      events.where((e) => e['type'] == 'potion_completed'),
      hasLength(potionRecipes.length),
    );
    expect(
      events.firstWhere((e) => e['type'] == 'recipe_hidden')['data'],
      contains('viewingMs'),
    );
  });

  test(
    'the original order in a reversed recipe records a rule-switch error',
    () {
      final game = PotionEngine(PuzzleMode.practice)..start();
      while (game.recipe.rule != PotionRule.reverse) {
        brew(game);
        game.update(1.6);
      }
      game.hideRecipe();
      game.add(game.recipe.ingredients.first);
      expect(game.ruleErrors, 1);
      expect(game.added, isEmpty);
    },
  );
}
