import 'dart:math';

import '../puzzles/puzzle_model.dart';
import 'potion_levels.dart';

enum PotionPhase { viewing, mixing, stirring }

class PotionEngine extends PuzzleModel {
  PotionEngine(PuzzleMode mode) : super('potion_panic', mode) {
    _prepareRecipe();
  }

  int _brew = 0;
  int _recipeStarted = 0;
  int _totalAttempts = 0, _totalAdded = 0, _totalErrors = 0;
  int _totalRuleErrors = 0, _totalOmissions = 0, _totalRecalls = 0;
  double? _celebrationRemaining;
  bool get celebrating => _celebrationRemaining != null;
  PotionRecipe get recipe => potionRecipes[_brew];
  @override
  int get tier => min(4, _brew + 1);

  void _prepareRecipe() {
    _recipeStarted = elapsed;
    phase = recipe.seconds > 0 ? PotionPhase.viewing : PotionPhase.mixing;
    final choices = recipe.ingredients.toSet();
    if (tier >= 3) choices.addAll(Ingredient.values);
    tray = choices.toList()..sort((a, b) => a.index.compareTo(b.index));
    added.clear();
    lastAttempt = null;
    attempts = errors = ruleErrors = omissions = recalls = 0;
    viewingMs = _recallUntil = null;
    stirRadians = 0;
    _gestureAngle = 0;
    _lastAngle = null;
    _celebrationRemaining = null;
  }

  @override
  void start() {
    super.start();
    _presentRecipe();
  }

  void _presentRecipe() => presentDecision('recipe_presented', {
    'recipeNumber': _brew + 1,
    'rule': recipe.rule.name,
    'previewMs': recipe.seconds * 1000,
  });

  late List<Ingredient> tray;
  late PotionPhase phase;
  final added = <Ingredient>[];
  Ingredient? lastAttempt;
  int attempts = 0, errors = 0, ruleErrors = 0, omissions = 0, recalls = 0;
  int? viewingMs;
  int? _recallUntil;
  double stirRadians = 0;
  double? _lastAngle;
  double _gestureAngle = 0;
  double get stirProgress =>
      (stirRadians / (pi * 2 * recipe.turns)).clamp(0.0, 1.0);
  bool get visible =>
      phase == PotionPhase.viewing ||
      recipe.seconds == 0 ||
      (_recallUntil ?? 0) > elapsed;
  int get previewRemaining => max(
    0,
    ((recipe.seconds * 1000 - (elapsed - _recipeStarted)) / 1000).ceil(),
  );
  @override
  String get status => switch (phase) {
    PotionPhase.viewing => 'Recipe · ${previewRemaining}s',
    PotionPhase.mixing =>
      '${added.length}/${recipe.required.length} ingredients',
    PotionPhase.stirring => '${(stirProgress * 100).round()}% stirred',
  };

  @override
  String get hint {
    if (phase != PotionPhase.mixing || recipe.seconds == 0) {
      return 'Read the ingredient symbols in order. Stir when the recipe is complete.';
    }
    recalls++;
    _recallUntil = elapsed + 4000;
    event('recipe_recalled', data: {'recalls': recalls, 'shownForMs': 4000});
    return 'The recipe is visible again for four seconds.';
  }

  void hideRecipe() {
    if (phase != PotionPhase.viewing) return;
    viewingMs = elapsed - _recipeStarted;
    phase = PotionPhase.mixing;
    event(
      'recipe_hidden',
      data: {'viewingMs': viewingMs, 'rule': recipe.rule.name},
    );
    presentDecision('ingredient_prompt', {'recipeIndex': 0});
    feedback = 'Add the ingredients to the cauldron.';
  }

  @override
  void update(double dt) {
    if (complete) return;
    final celebration = _celebrationRemaining;
    if (celebration != null) {
      if (celebration <= dt) {
        _brew++;
        _prepareRecipe();
        _presentRecipe();
        feedback = 'A new recipe is ready.';
      } else {
        _celebrationRemaining = celebration - dt;
      }
      return;
    }
    if (phase == PotionPhase.viewing &&
        elapsed - _recipeStarted >= recipe.seconds * 1000) {
      hideRecipe();
    }
  }

  void add(Ingredient ingredient, {String input = 'drag'}) {
    if (complete || phase != PotionPhase.mixing) return;
    final index = added.length;
    if (index >= recipe.required.length) return;
    attempts++;
    final expected = recipe.required[index];
    final correct = ingredient == expected;
    final switched =
        !correct &&
        recipe.rule != PotionRule.forward &&
        (index < recipe.ingredients.length &&
            recipe.ingredients[index] == ingredient);
    final repeated = lastAttempt == ingredient;
    lastAttempt = ingredient;
    event(
      'ingredient_selected',
      action: ingredient.name,
      expected: expected.name,
      valid: correct,
      decision: true,
      error: correct
          ? null
          : switched
          ? 'rule_switch'
          : 'wrong_ingredient',
      data: {
        'recipeIndex': index,
        'rule': recipe.rule.name,
        'repeatedAction': repeated,
        'input': input,
      },
    );
    if (!correct) {
      errors++;
      if (switched) ruleErrors++;
      feedback =
          'That ingredient stays on the shelf. Try the next recipe symbol.';
      return;
    }
    added.add(ingredient);
    effect++;
    feedback = '${ingredient.label} added.';
    if (added.length == recipe.required.length) _ready();
  }

  void _ready() {
    phase = PotionPhase.stirring;
    _recallUntil = null;
    event('recipe_mixed', data: {'attempts': attempts});
    feedback = 'Draw circles inside the cauldron to stir.';
  }

  void checkIngredients() {
    if (phase != PotionPhase.mixing) return;
    final missing = recipe.required.skip(added.length).toList();
    omissions += missing.length;
    event(
      'ingredient_omission',
      action: 'check_recipe',
      expected: missing.map((item) => item.name).toList(),
      error: 'incomplete_recipe',
      data: {'omittedCount': missing.length},
      valid: false,
    );
    feedback = '${missing.length} more ingredients before stirring.';
  }

  void beginStir(double angle) {
    if (phase != PotionPhase.stirring || complete || celebrating) return;
    _lastAngle = angle;
    _gestureAngle = 0;
  }

  void stir(double angle) {
    final last = _lastAngle;
    if (last == null || complete) return;
    var delta = angle - last;
    if (delta > pi) delta -= pi * 2;
    if (delta < -pi) delta += pi * 2;
    _gestureAngle += delta;
    _lastAngle = angle;
    if ((stirRadians + _gestureAngle.abs()) >= pi * 2 * recipe.turns) endStir();
  }

  double get gestureProgress =>
      ((stirRadians + _gestureAngle.abs()) / (pi * 2 * recipe.turns)).clamp(
        0.0,
        1.0,
      );

  void endStir() {
    if (_lastAngle == null) return;
    _lastAngle = null;
    final amount = _gestureAngle.abs();
    _gestureAngle = 0;
    _countStir(amount, 'gesture');
  }

  void stirButton() => _countStir(pi, 'button');

  @override
  void interruptInput() {
    _lastAngle = null;
    _gestureAngle = 0;
  }

  void _countStir(double amount, String input) {
    if (complete ||
        celebrating ||
        phase != PotionPhase.stirring ||
        amount < .05) {
      return;
    }
    stirRadians += amount;
    event(
      'potion_stirred',
      action: input,
      data: {'radians': amount, 'progress': stirProgress},
    );
    if (stirProgress >= 1) {
      feedback = 'A moon owl has hatched!';
      _celebrationRemaining = 1.55;
      effect++;
      _totalAttempts += attempts;
      _totalAdded += added.length;
      _totalErrors += errors;
      _totalOmissions += omissions;
      _totalRuleErrors += ruleErrors;
      _totalRecalls += recalls;
      event(
        'potion_completed',
        data: {
          'recipeNumber': _brew + 1,
          'completionMs': elapsed - _recipeStarted,
          'attempts': attempts,
          'sequenceAccuracy': added.length / attempts,
          'incorrectIngredients': errors,
          'omittedIngredients': omissions,
          'ruleSwitchErrors': ruleErrors,
          'memoryViewingMs': viewingMs,
          'recalls': recalls,
        },
      );
      if (_brew == potionRecipes.length - 1) {
        finish({
          'potionsBrewed': potionRecipes.length,
          'attempts': _totalAttempts,
          'sequenceAccuracy': _totalAdded / _totalAttempts,
          'incorrectIngredients': _totalErrors,
          'omittedIngredients': _totalOmissions,
          'ruleSwitchErrors': _totalRuleErrors,
          'recalls': _totalRecalls,
        });
      }
    }
  }
}
