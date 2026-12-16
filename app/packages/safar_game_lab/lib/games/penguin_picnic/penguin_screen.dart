import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../puzzles/puzzle_screen.dart';
import 'penguin_art.dart';
import 'penguin_engine.dart';

class PenguinScreen extends StatelessWidget {
  const PenguinScreen({super.key});

  @override
  Widget build(BuildContext context) => PuzzleScreen<PenguinEngine>(
    title: 'Penguin Picnic',
    accent: const Color(0xff365a80),
    instructions:
        'Drag the penguin to catch fish. Let snowballs and rubbish fall.',
    tutorial: const [
      Icons.swipe,
      Icons.set_meal_outlined,
      Icons.shopping_basket_outlined,
    ],
    create: PenguinEngine.new,
    board: (game, time, active, act) => AspectRatio(
      aspectRatio: 1.04,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final width = bounds.maxWidth;
          return Semantics(
            label: 'Snowy picnic. Drag left or right to move the basket.',
            child: GestureDetector(
              dragStartBehavior: DragStartBehavior.down,
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: active
                  ? (d) => act(() => game.beginDrag(d.localPosition.dx / width))
                  : null,
              onHorizontalDragUpdate: active
                  ? (d) => act(() => game.move(d.localPosition.dx / width))
                  : null,
              onHorizontalDragEnd: active ? (_) => act(game.endDrag) : null,
              onHorizontalDragCancel: active
                  ? () => act(game.interruptInput)
                  : null,
              child: CustomPaint(painter: PenguinArt(game, time)),
            ),
          );
        },
      ),
    ),
  );
}
