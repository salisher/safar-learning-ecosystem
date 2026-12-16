import 'package:material_ui/material_ui.dart';

import '../puzzles/puzzle_art.dart';
import '../puzzles/puzzle_screen.dart';
import 'jungle_art.dart';
import 'jungle_engine.dart';

class JungleScreen extends StatelessWidget {
  const JungleScreen({super.key});

  @override
  Widget build(BuildContext context) => PuzzleScreen<JungleEngine>(
    title: 'Jungle Expedition',
    assessment: true,
    accent: const Color(0xff286447),
    instructions: 'Start on the explorer. Draw a trail, then lift to walk it.',
    tutorial: const [Icons.person_pin_circle, Icons.gesture, Icons.flag],
    create: JungleEngine.new,
    board: (model, time, active, act) => AspectRatio(
      aspectRatio: 1.12,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final size = bounds.biggest;
          final grid = PuzzleGrid(model.map.width, model.map.height);
          return _JungleInput(
            model: model,
            time: time,
            active: active,
            act: act,
            size: size,
            grid: grid,
          );
        },
      ),
    ),
    controls: (model, act) => TextButton(
      onPressed: () => act(() {
        if (model.exhausted) {
          model.retryTrail();
          return;
        }
        model.cancel();
        if (model.route.isNotEmpty) {
          model.route.clear();
          model.event('path_corrected', action: 'stop_walking');
        }
      }),
      child: Text(model.exhausted ? 'Retry trail' : 'Clear trail'),
    ),
  );
}

class _JungleInput extends StatefulWidget {
  const _JungleInput({
    required this.model,
    required this.time,
    required this.active,
    required this.act,
    required this.size,
    required this.grid,
  });
  final JungleEngine model;
  final double time;
  final bool active;
  final void Function(VoidCallback) act;
  final Size size;
  final PuzzleGrid grid;

  @override
  State<_JungleInput> createState() => _JungleInputState();
}

class _JungleInputState extends State<_JungleInput> {
  int? _pointer;
  Offset? _last;
  @override
  void didUpdateWidget(_JungleInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active || widget.model != oldWidget.model) {
      _pointer = null;
      _last = null;
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (event) {
      if (_pointer != null) return;
      final cell = widget.grid.hit(event.localPosition, widget.size);
      if (cell == null) return;
      _pointer = event.pointer;
      _last = event.localPosition;
      widget.act(() => widget.model.beginPath(cell));
    },
    onPointerMove: (event) {
      if (event.pointer != _pointer) return;
      widget.act(
        () => sweepCells(
          _last!,
          event.localPosition,
          widget.grid.unit(widget.size),
          (sample) {
            final cell = widget.grid.hit(sample, widget.size);
            if (cell != null) widget.model.extend(cell);
          },
        ),
      );
      _last = event.localPosition;
    },
    onPointerUp: (event) {
      if (event.pointer != _pointer) return;
      _pointer = null;
      _last = null;
      widget.act(widget.model.commit);
    },
    onPointerCancel: (event) {
      if (event.pointer != _pointer) return;
      _pointer = null;
      _last = null;
      widget.act(widget.model.cancel);
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: widget.active ? (_) {} : null,
      child: CustomPaint(painter: JungleArt(widget.model, widget.time)),
    ),
  );
}
