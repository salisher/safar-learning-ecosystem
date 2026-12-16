enum Ingredient {
  leaf('Moon leaf'),
  berry('Glow berry'),
  crystal('Sky crystal'),
  petal('Sun petal'),
  drop('Dew drop'),
  seed('Comet seed');

  const Ingredient(this.label);
  final String label;
}

enum PotionRule { forward, reverse, repeatLast }

class PotionRecipe {
  const PotionRecipe(
    this.ingredients, {
    this.seconds = 0,
    this.rule = PotionRule.forward,
    this.turns = 1,
  });
  final List<Ingredient> ingredients;
  final int seconds, turns;
  final PotionRule rule;

  List<Ingredient> get required => switch (rule) {
    PotionRule.forward => ingredients,
    PotionRule.reverse => ingredients.reversed.toList(),
    PotionRule.repeatLast => [
      ...ingredients,
      if (ingredients.contains(Ingredient.drop)) ingredients.last,
    ],
  };
}

const l = Ingredient.leaf,
    b = Ingredient.berry,
    c = Ingredient.crystal,
    p = Ingredient.petal,
    d = Ingredient.drop,
    s = Ingredient.seed;
const potionRecipes = [
  PotionRecipe([l, b, c]),
  PotionRecipe([b, b, s, l], seconds: 8),
  PotionRecipe([d, l, s, b, d], seconds: 10, turns: 2),
  PotionRecipe(
    [l, c, p, d, b],
    seconds: 11,
    rule: PotionRule.reverse,
    turns: 2,
  ),
  PotionRecipe(
    [s, d, b, l, c],
    seconds: 11,
    rule: PotionRule.repeatLast,
    turns: 2,
  ),
];
