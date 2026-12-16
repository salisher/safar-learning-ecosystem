import 'package:material_ui/material_ui.dart';

import '../game_frame.dart';
import 'shape_session.dart';

class ShapeScreen extends StatefulWidget {
  const ShapeScreen({super.key});

  @override
  State<ShapeScreen> createState() => _ShapeScreenState();
}

class _ShapeScreenState extends State<ShapeScreen> {
  static const _accent = Color(0xff245f75);
  ShapeSession _session = ShapeSession(0);
  int? _selected;
  int _previousScore = 0;
  SortResult? _lastResult;
  String _feedback = 'Choose a shape to get started.';

  void _startLevel(int level) {
    setState(() {
      _previousScore = level == 0 ? 0 : _previousScore + _session.score;
      _session = ShapeSession(level);
      _selected = null;
      _lastResult = null;
      _feedback = 'Choose a shape to get started.';
    });
  }

  void _select(int index) => setState(() {
    _selected = index;
    _lastResult = null;
    _feedback =
        'Find the ${_session.pieces[index].label.toLowerCase()} container.';
  });

  void _place(ShapeSession session, int index, SortShape target) {
    if (session != _session) return;
    final result = session.place(index, target);
    if (result == SortResult.ignored) return;
    setState(() {
      _lastResult = result;
      if (result == SortResult.correct) {
        if (_selected == index) _selected = null;
        _feedback = 'Great match! ${target.label} sorted.';
      } else {
        _selected = index;
        _feedback =
            'Try again! Look for the ${session.pieces[index].label.toLowerCase()} container.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final level = _session.level;
    final finished = level == ShapeSession.shapeCounts.length - 1;
    return GameFrame(
      title: 'Shape Sort',
      level: level + 1,
      levelCount: ShapeSession.shapeCounts.length,
      instruction: 'Drag a shape to its matching container, or tap the shape and then its container.',
      accent: _accent,
      stats: [
        'Score ${_previousScore + _session.score}',
        'Sorted ${_session.sorted}/${_session.pieces.length}',
      ],
      onRestart: () => _startLevel(0),
      child: _session.complete
          ? RoundComplete(
              finished: finished,
              summary: 'You sorted all ${_session.sorted} shapes!',
              onContinue: () => _startLevel(finished ? 0 : level + 1),
            )
          : Column(
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _feedback,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: switch (_lastResult) {
                        SortResult.correct => const Color(0xff246348),
                        SortResult.incorrect => const Color(0xffa33149),
                        _ => _accent,
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final target in _session.targets) _target(target),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var index = 0; index < _session.pieces.length; index++)
                      if (!_session.isSorted(index)) _piece(index),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _target(SortShape shape) => DragTarget<(ShapeSession, int)>(
    onWillAcceptWithDetails: (details) => details.data.$1 == _session,
    onAcceptWithDetails: (details) =>
        _place(details.data.$1, details.data.$2, shape),
    builder: (context, hovering, _) => OutlinedButton(
      onPressed: () {
        final selected = _selected;
        if (selected != null) _place(_session, selected, shape);
      },
      style: OutlinedButton.styleFrom(
        backgroundColor: hovering.isEmpty
            ? Colors.white
            : const Color(0xffcfebf3),
        foregroundColor: _accent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(shape.icon, size: 29),
          Text(shape.label, semanticsLabel: '${shape.label} container'),
        ],
      ),
    ),
  );

  Widget _piece(int index) {
    final shape = _session.pieces[index];
    return Draggable<(ShapeSession, int)>(
      key: ValueKey(index),
      data: (_session, index),
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Transform.translate(
        offset: const Offset(-24, -24),
        child: Icon(shape.icon, color: shape.color, size: 48),
      ),
      childWhenDragging: const SizedBox(width: 52, height: 52),
      child: IconButton.filledTonal(
        tooltip: 'Select ${shape.label}',
        isSelected: _selected == index,
        onPressed: () => _select(index),
        style: IconButton.styleFrom(
          backgroundColor: _selected == index
              ? const Color(0xffcfebf3)
              : Colors.white,
          minimumSize: const Size.square(52),
          side: BorderSide(
            color: _selected == index ? _accent : const Color(0xffd5e1dd),
          ),
        ),
        icon: Icon(shape.icon, color: shape.color, size: 32),
      ),
    );
  }
}

extension on SortShape {
  IconData get icon => switch (this) {
    SortShape.circle => Icons.circle,
    SortShape.square => Icons.square_rounded,
    SortShape.triangle => Icons.change_history_rounded,
    SortShape.star => Icons.star_rounded,
    SortShape.heart => Icons.favorite_rounded,
    SortShape.diamond => Icons.diamond_rounded,
  };

  Color get color => switch (this) {
    SortShape.circle => const Color(0xffcb525e),
    SortShape.square => const Color(0xff7347b2),
    SortShape.triangle => const Color(0xff16817d),
    SortShape.star => const Color(0xffb37416),
    SortShape.heart => const Color(0xffb33d78),
    SortShape.diamond => const Color(0xff3568be),
  };
}
