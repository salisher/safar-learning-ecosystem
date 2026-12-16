import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../telemetry/game_telemetry.dart';
import '../arcade/arcade_sound.dart';
import 'puzzle_model.dart';

typedef PuzzleBoard<T extends PuzzleModel> = Widget Function(
  T model,
  double animation,
  bool active,
  void Function(VoidCallback) act,
);

class PuzzleScreen<T extends PuzzleModel> extends StatefulWidget {
  const PuzzleScreen({
    super.key,
    required this.title,
    required this.accent,
    required this.tutorial,
    required this.instructions,
    required this.create,
    required this.board,
    this.controls,
    this.assessment = false,
  });

  final String title, instructions;
  final Color accent;
  final List<IconData> tutorial;
  final T Function(PuzzleMode) create;
  final PuzzleBoard<T> board;
  final Widget Function(T, void Function(VoidCallback))? controls;
  final bool assessment;

  @override
  State<PuzzleScreen<T>> createState() => _PuzzleScreenState<T>();
}

class _PuzzleScreenState<T extends PuzzleModel> extends State<PuzzleScreen<T>>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _sound = ArcadeSound();
  late final Ticker _ticker;
  T? _model;
  bool _paused = false, _muted = true;
  double _animation = 0;
  Duration? _previous;
  double? _completedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker((elapsed) {
      final delta = _previous == null ? Duration.zero : elapsed - _previous!;
      final step = (delta.inMicroseconds / 1000000).clamp(0.0, .08);
      _previous = elapsed;
      _animation += step;
      final model = _model;
      if (model == null || _paused) return;
      if (model.complete && _animation - (_completedAt ?? _animation) > .8) {
        _ticker.stop();
      }
      _act(() => model.update(step));
    });
  }

  void _open(PuzzleMode mode) {
    _end('restarted');
    final model = widget.create(mode);
    model.telemetry.onChanged = () =>
        LocalGameTelemetry.instance.save(model.telemetry);
    model.start();
    setState(() {
      _model = model;
      _paused = false;
      _completedAt = null;
      _animation = 0;
    });
    _run();
  }

  void _run() {
    _previous = null;
    if (!_ticker.isActive) _ticker.start();
  }

  void _act(VoidCallback action) {
    final model = _model;
    if (model == null || _paused) return;
    final before = model.effect;
    final wasComplete = model.complete;
    setState(action);
    if (!_muted && model.effect != before) _sound.play();
    if (!wasComplete && model.complete) _completedAt = _animation;
  }

  void _end(String outcome) {
    final model = _model;
    if (model == null) return;
    model.clock.stop();
    model.interruptInput();
    model.telemetry.finish(model.tier, model.elapsed, outcome);
    model.telemetry.onChanged = null;
  }

  void _pause() {
    final model = _model;
    if (model == null || model.complete || _paused) return;
    model.clock.stop();
    model.interruptInput();
    model.event('paused');
    _ticker.stop();
    setState(() => _paused = true);
  }

  void _resume() {
    final model = _model!;
    model.event('resumed');
    model.clock.start();
    setState(() => _paused = false);
    _run();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _end('left_game');
    _ticker.dispose();
    _sound.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = _model;
    return PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) {
          _ticker.stop();
          _end('left_game');
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Home',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.home_rounded),
          ),
          title: Text(
            widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: _muted ? 'Turn sound on' : 'Mute sound',
              onPressed: () {
                setState(() => _muted = !_muted);
                if (!_muted) _sound.enable();
              },
              icon: Icon(_muted ? Icons.volume_off : Icons.volume_up),
            ),
            if (model != null) ...[
              IconButton(
                tooltip: 'Restart',
                onPressed: () => _open(model.mode),
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: _paused ? 'Resume' : 'Pause',
                onPressed: model.complete
                    ? null
                    : _paused
                    ? _resume
                    : _pause,
                icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
              ),
            ],
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, viewport) {
              final width = (viewport.maxHeight - 112).clamp(300.0, 600.0);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 22),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: width),
                    child: model == null ? _intro() : _game(model),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _game(T model) {
    final showEnd =
        model.complete && _animation - (_completedAt ?? _animation) >= .65;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            model.status,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            alignment: Alignment.center,
            children: [
              IgnorePointer(
                ignoring: _paused || model.complete,
                child: KeyedSubtree(
                  key: ObjectKey(model),
                  child: widget.board(
                    model,
                    _animation,
                    !_paused && !model.complete,
                    _act,
                  ),
                ),
              ),
              if (_paused || showEnd)
                Positioned.fill(
                  child: ColoredBox(
                    color: const Color(0x990f172a),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _paused ? Icons.pause_circle : Icons.emoji_events,
                            color: Colors.white,
                            size: 42,
                          ),
                          Text(
                            _paused ? 'Taking a break?' : 'Well done!',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: _paused
                                ? _resume
                                : () => _open(model.mode),
                            child: Text(_paused ? 'Resume' : 'Play again'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (!_paused && !model.complete) ...[
          if (widget.controls != null) widget.controls!(model, _act),
          if (widget.assessment && model.mode == PuzzleMode.practice)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _act(() {
                  final hint = model.hint;
                  if (hint == null) return;
                  model.event('hint_used');
                  model.feedback = hint;
                }),
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Hint'),
              ),
            ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Semantics(
            liveRegion: true,
            child: Text(model.feedback, textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }

  Widget _intro() => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: widget.accent,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          children: [
            for (final icon in widget.tutorial)
              Icon(icon, color: Colors.white, size: 35),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          widget.instructions,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 17),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 5,
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: widget.accent,
              ),
              onPressed: () => _open(PuzzleMode.practice),
              child: const Text('Start game'),
            ),
            if (widget.assessment)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                ),
                onPressed: () => _open(PuzzleMode.assessment),
                child: const Text('Assessment'),
              ),
          ],
        ),
      ],
    ),
  );
}
