import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../telemetry/game_telemetry.dart';
import 'arcade_model.dart';
import 'arcade_sound.dart';

class ArcadeScreen extends StatefulWidget {
  const ArcadeScreen({
    super.key,
    required this.title,
    required this.accent,
    required this.hint,
    required this.tutorial,
    required this.create,
    required this.painter,
  });

  final String title;
  final Color accent;
  final String hint;
  final List<IconData> tutorial;
  final ArcadeModel Function() create;
  final CustomPainter Function(ArcadeModel) painter;

  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late ArcadeModel _model;
  late final Ticker _ticker;
  Duration _previous = Duration.zero;
  bool _started = false;
  bool _paused = false;
  bool _muted = true;
  final _sound = ArcadeSound();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _model = widget.create();
    _ticker = createTicker(_tick);
  }

  void _tick(Duration elapsed) {
    final delta = elapsed - _previous;
    _previous = elapsed;
    if (delta == Duration.zero) return;
    _change(() => _model.advance(min(.1, delta.inMicroseconds / 1000000)));
  }

  void _change(VoidCallback change) {
    final cue = _model.cue;
    setState(change);
    if (!_muted && cue != _model.cue) {
      _sound.play();
    }
    if (_model.levelComplete) _ticker.stop();
  }

  void _runTicker() {
    _previous = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _start() {
    _started = true;
    final session = _model.telemetry;
    session.onChanged = () => LocalGameTelemetry.instance.save(session);
    _change(_model.begin);
    _runTicker();
  }

  void _restart() {
    _ticker.stop();
    if (_started) _end('restarted');
    _model = widget.create();
    _paused = false;
    _start();
  }

  void _end(String outcome) {
    _model.telemetry.finish(_model.level, _model.activeMs, outcome);
    _model.telemetry.onChanged = null;
  }

  void _pause([String reason = 'player']) {
    if (!_started || _paused || _model.levelComplete) return;
    _ticker.stop();
    _model.record('paused', data: {'reason': reason});
    setState(() => _paused = true);
  }

  void _resume() {
    _model.record('resumed');
    setState(() => _paused = false);
    _runTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause('app_backgrounded');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_started) _end('left_game');
    _ticker.dispose();
    _sound.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playing = _started && !_paused && !_model.levelComplete;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Home',
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.home_rounded),
        ),
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: _muted ? 'Turn sound on' : 'Mute sound',
            onPressed: () {
              setState(() => _muted = !_muted);
              if (!_muted) _sound.enable();
            },
            icon: Icon(
              _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Restart',
            onPressed: _started ? _restart : null,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: _paused ? 'Resume' : 'Pause',
            onPressed: _paused
                ? _resume
                : playing
                ? _pause
                : null,
            icon: Icon(
              _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, viewport) {
            final maxWidth = (viewport.maxHeight - 102).clamp(320.0, 590.0);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 5, 12, 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_started)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              _pill(
                                'Level ${_model.level}/${ArcadeModel.levelCount}',
                              ),
                              _pill(_model.progress),
                              _pill('Score ${_model.score}'),
                            ],
                          ),
                        ),
                      AspectRatio(
                        aspectRatio: arcadeSize.width / arcadeSize.height,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: LayoutBuilder(
                            builder: (context, board) {
                              final scale = board.maxWidth / arcadeSize.width;
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  RepaintBoundary(
                                    child: CustomPaint(
                                      painter: widget.painter(_model),
                                    ),
                                  ),
                                  if (playing)
                                    for (final action in _model.actions)
                                      _hitTarget(action, scale),
                                  if (!playing)
                                    ColoredBox(
                                      color: const Color(0x660a1826),
                                      child: Center(
                                        child: SingleChildScrollView(
                                          padding: const EdgeInsets.all(12),
                                          child: _overlay(),
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      if (_started && _model.feedback.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              _model.feedback,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: widget.accent,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _pill(String text) => DecoratedBox(
    decoration: BoxDecoration(
      color: widget.accent,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );

  Widget _hitTarget(ArcadeAction action, double scale) {
    final extent = max(40.0, action.radius * scale * 2);
    return Positioned(
      key: ValueKey(action.label),
      left: action.position.dx * scale - extent / 2,
      top: action.position.dy * scale - extent / 2,
      width: extent,
      height: extent,
      child: Semantics(
        button: true,
        label: action.label,
        child: Material(
          color: Colors.transparent,
          child: InkResponse(
            onTap: () => _change(action.activate),
            customBorder: const CircleBorder(),
            containedInkWell: true,
          ),
        ),
      ),
    );
  }

  Widget _overlay() {
    final title = !_started
        ? widget.title
        : _paused
        ? 'Taking a break?'
        : _model.finished
        ? 'All levels complete!'
        : 'Level complete!';
    return Card(
      color: const Color(0xfffffcf1),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_started)
              Wrap(
                spacing: 7,
                runSpacing: 5,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (var i = 0; i < widget.tutorial.length; i++) ...[
                    if (i > 0)
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: widget.accent,
                      ),
                    CircleAvatar(
                      backgroundColor: widget.accent,
                      foregroundColor: Colors.white,
                      child: Icon(widget.tutorial[i]),
                    ),
                  ],
                ],
              )
            else
              Icon(
                _paused
                    ? Icons.pause_circle_filled_rounded
                    : Icons.emoji_events_rounded,
                color: widget.accent,
                size: 38,
              ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            if (!_started) ...[
              const SizedBox(height: 4),
              Text(widget.hint, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 10),
            FilledButton(
              onPressed: !_started
                  ? _start
                  : _paused
                  ? _resume
                  : _model.finished
                  ? _restart
                  : () {
                      _change(_model.nextLevel);
                      _runTicker();
                    },
              child: Text(
                !_started
                    ? 'Start game'
                    : _paused
                    ? 'Keep playing'
                    : _model.finished
                    ? 'Play again'
                    : 'Next level',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
