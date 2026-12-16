import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../puzzles/puzzle_screen.dart';
import 'potion_art.dart';
import 'potion_engine.dart';
import 'potion_levels.dart';

class PotionScreen extends StatelessWidget {
  const PotionScreen({super.key});
  @override
  Widget build(BuildContext context) => PuzzleScreen<PotionEngine>(
    title: 'Potion Panic',
    assessment: true,
    accent: const Color(0xff694d80),
    instructions:
        'Read the recipe, drop in the ingredients, then stir in circles.',
    tutorial: const [Icons.auto_stories, Icons.science_outlined, Icons.refresh],
    create: PotionEngine.new,
    board: (game, time, active, act) =>
        _PotionBoard(game: game, time: time, active: active, act: act),
    controls: (game, act) => game.celebrating
        ? const SizedBox.shrink()
        : Align(
            alignment: Alignment.center,
            child: switch (game.phase) {
              PotionPhase.viewing => TextButton(
                onPressed: () => act(game.hideRecipe),
                child: const Text('Ready to mix'),
              ),
              PotionPhase.mixing => TextButton(
                onPressed: () => act(game.checkIngredients),
                child: const Text('Check recipe'),
              ),
              PotionPhase.stirring => TextButton.icon(
                onPressed: () => act(game.stirButton),
                icon: const Icon(Icons.rotate_right),
                label: const Text('Stir half a turn'),
              ),
            },
          ),
  );
}

class _PotionBoard extends StatelessWidget {
  const _PotionBoard({
    required this.game,
    required this.time,
    required this.active,
    required this.act,
  });
  final PotionEngine game;
  final double time;
  final bool active;
  final void Function(VoidCallback) act;

  @override
  Widget build(BuildContext context) {
    final mixing = active && game.phase == PotionPhase.mixing;
    return ColoredBox(
      color: const Color(0xff271d43),
      child: Column(
        children: [
          const SizedBox(height: 10),
          if (game.recipe.rule != PotionRule.forward)
            Text(
              game.recipe.rule == PotionRule.reverse
                  ? '← Mix from right to left'
                  : 'If you see Dew drop, repeat the last symbol ↻',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xffffdfa0),
                fontWeight: FontWeight.bold,
              ),
            ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: game.visible
                ? Wrap(
                    key: const ValueKey('recipe'),
                    alignment: WrapAlignment.center,
                    children: [
                      for (final ingredient in game.recipe.ingredients)
                        _ingredient(ingredient, 36),
                    ],
                  )
                : SizedBox(
                    key: const ValueKey('hidden'),
                    height: 36,
                    child: Center(
                      child: Text(
                        game.phase == PotionPhase.stirring
                            ? 'Time to stir'
                            : 'Recipe hidden',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
          ),
          AspectRatio(
            aspectRatio: 1.55,
            child: DragTarget<Ingredient>(
              onWillAcceptWithDetails: (_) => mixing,
              onAcceptWithDetails: (details) =>
                  act(() => game.add(details.data)),
              builder: (context, candidates, rejected) => LayoutBuilder(
                builder: (context, bounds) {
                  final size = bounds.biggest,
                      center = size.center(Offset.zero);
                  double? angle(Offset p) {
                    final d = p - center, unit = min(size.width, size.height);
                    if (d.distance < unit * .07 || d.distance > unit * .48) {
                      return null;
                    }
                    return atan2(d.dy, d.dx);
                  }

                  return GestureDetector(
                    onPanStart: active
                        ? (details) {
                            final value = angle(details.localPosition);
                            if (value != null) act(() => game.beginStir(value));
                          }
                        : null,
                    onPanUpdate: active
                        ? (details) {
                            final value = angle(details.localPosition);
                            if (value != null) act(() => game.stir(value));
                          }
                        : null,
                    onPanEnd: active ? (_) => act(game.endStir) : null,
                    onPanCancel: active ? () => act(game.endStir) : null,
                    child: CustomPaint(painter: CauldronArt(game, time)),
                  );
                },
              ),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 3,
            children: [
              for (final ingredient in game.tray)
                Draggable<Ingredient>(
                  data: ingredient,
                  dragAnchorStrategy: pointerDragAnchorStrategy,
                  maxSimultaneousDrags: mixing ? 1 : 0,
                  feedback: _ingredient(ingredient, 49),
                  child: IconButton(
                    tooltip: ingredient.label,
                    icon: _ingredient(ingredient, 30),
                    onPressed: mixing
                        ? () => act(() => game.add(ingredient, input: 'tap'))
                        : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ingredient(Ingredient ingredient, double size) => Semantics(
    label: ingredient.label,
    child: CustomPaint(
      size: Size.square(size),
      painter: IngredientArt(ingredient),
    ),
  );
}
