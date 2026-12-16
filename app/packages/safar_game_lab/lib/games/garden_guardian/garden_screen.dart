import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../puzzles/puzzle_screen.dart';
import 'garden_art.dart';
import 'garden_engine.dart';

class GardenScreen extends StatelessWidget {
  const GardenScreen({super.key});

  @override
  Widget build(BuildContext context) => PuzzleScreen<GardenEngine>(
    title: 'Garden Guardian',
    accent: const Color(0xff376e60),
    instructions: 'Drag the can. Hold it over plants showing a droplet.',
    tutorial: const [
      Icons.water_drop_outlined,
      Icons.swipe,
      Icons.local_florist_outlined,
    ],
    create: GardenEngine.new,
    board: (game, time, active, act) => AspectRatio(
      aspectRatio: 1.04,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final size = bounds.biggest;
          Offset normalize(Offset p) =>
              Offset(p.dx / size.width, p.dy / size.height);
          return Semantics(
            label: 'Garden with six plants. The watering can starts at the bottom.',
            child: GestureDetector(
              dragStartBehavior: DragStartBehavior.down,
              behavior: HitTestBehavior.opaque,
              onPanStart: active
                  ? (d) => act(() => game.beginDrag(normalize(d.localPosition)))
                  : null,
              onPanUpdate: active
                  ? (d) => act(() => game.move(normalize(d.localPosition)))
                  : null,
              onPanEnd: active ? (_) => act(game.endDrag) : null,
              onPanCancel: active ? () => act(game.interruptInput) : null,
              child: CustomPaint(painter: GardenArt(game, time)),
            ),
          );
        },
      ),
    ),
  );
}
