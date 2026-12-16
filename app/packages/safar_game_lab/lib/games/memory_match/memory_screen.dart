import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../game_frame.dart';
import 'memory_session.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  static const _accent = Color(0xff67469c);
  static const _symbols = [
    (Icons.star_rounded, 'Star', Color(0xffa66113)),
    (Icons.pets_rounded, 'Paw', Color(0xff814e9e)),
    (Icons.favorite_rounded, 'Heart', Color(0xffb33d69)),
    (Icons.local_florist_rounded, 'Flower', Color(0xffaa3e4a)),
    (Icons.rocket_launch_rounded, 'Rocket', Color(0xff28599f)),
    (Icons.wb_sunny_rounded, 'Sun', Color(0xff9a5911)),
    (Icons.park_rounded, 'Tree', Color(0xff287154)),
    (Icons.music_note_rounded, 'Music note', Color(0xff25657c)),
  ];

  MemorySession _session = MemorySession(0);
  final _clock = Stopwatch();
  Timer? _refresh;
  Timer? _hide;
  int _previousScore = 0;
  String _feedback = 'Choose your first card.';

  void _startLevel(int level) {
    _refresh?.cancel();
    _hide?.cancel();
    _clock
      ..stop()
      ..reset();
    setState(() {
      _previousScore = level == 0 ? 0 : _previousScore + _session.score;
      _session = MemorySession(level);
      _feedback = 'Choose your first card.';
    });
  }

  void _flip(int index) {
    final result = _session.flip(index);
    if (result == MemoryFlip.ignored) return;

    if (!_clock.isRunning) {
      _clock.start();
      _refresh = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
    if (_session.complete) {
      _clock.stop();
      _refresh?.cancel();
    }
    if (result == MemoryFlip.mismatch) {
      _hide = Timer(const Duration(milliseconds: 800), () {
        setState(_session.hideMismatch);
      });
    }
    setState(() {
      _feedback = switch (result) {
        MemoryFlip.revealed => 'Find its matching card.',
        MemoryFlip.matched => 'You found a pair!',
        MemoryFlip.mismatch => 'Different cards. Try another pair!',
        MemoryFlip.ignored => _feedback,
      };
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final level = _session.level;
    final finished = level == MemorySession.pairCounts.length - 1;
    final seconds = _clock.elapsed.inSeconds;
    final time =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return GameFrame(
      title: 'Memory Match',
      level: level + 1,
      levelCount: MemorySession.pairCounts.length,
      instruction: 'Flip two cards at a time to find matching pictures.',
      accent: _accent,
      stats: [
        'Score ${_previousScore + _session.score}',
        'Moves ${_session.moves}',
        'Time $time',
      ],
      onRestart: () => _startLevel(0),
      child: _session.complete
          ? RoundComplete(
              finished: finished,
              summary:
                  '${_session.pairs} pairs in ${_session.moves} moves. Completion time $time.',
              onContinue: () => _startLevel(finished ? 0 : level + 1),
            )
          : Column(
              children: [
                Semantics(liveRegion: true, child: Text(_feedback)),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: GridView.count(
                    crossAxisCount: level == 0 ? 3 : 4,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: List.generate(_session.cardCount, _card),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _card(int index) {
    final visible = _session.isVisible(index);
    final matched = _session.isMatched(index);
    final (icon, name, color) = _symbols[_session.symbolAt(index)];
    final label = matched
        ? 'Card ${index + 1}, matched $name'
        : visible
        ? 'Card ${index + 1}, $name'
        : 'Card ${index + 1}, face down';
    return Semantics(
      label: label,
      button: true,
      enabled: !visible,
      onTap: visible ? null : () => _flip(index),
      excludeSemantics: true,
      child: Material(
        color: matched
            ? const Color(0xffd8efd9)
            : visible
            ? const Color(0xfff0e6ff)
            : _accent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: visible ? null : () => _flip(index),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: Icon(
                visible ? icon : Icons.question_mark_rounded,
                key: ValueKey(visible),
                color: visible ? color : Colors.white,
                size: 32,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
