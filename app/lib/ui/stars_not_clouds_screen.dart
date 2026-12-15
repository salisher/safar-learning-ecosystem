import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../api/models.dart';
import '../events/event_queue.dart';
import '../events/queued_event.dart';
import '../l10n/gen/app_localizations.dart';
import 'activity_page.dart';
import 'safar_theme.dart';

const starsNotClouds = 'stars_not_clouds';
const _starsTrialCount = 80;
const _uuid = Uuid();

List<String> newStarsTrialOrder() =>
    [for (var i = 0; i < _starsTrialCount; i++) i < 60 ? 'go' : 'nogo']
      ..shuffle(Random());

// The run UUID is the namespace, so a retry of a trial uses the same event ID.
String starsResponseId(String runId, int index) =>
    _uuid.v5(runId, '$starsNotClouds:response:$index');

String starsQuitId(String runId) => _uuid.v5(runId, '$starsNotClouds:quit');

class StarsNotCloudsScreen extends StatefulWidget {
  const StarsNotCloudsScreen({
    super.key,
    required this.childId,
    required this.sessionId,
    required this.runId,
    required this.ageBand,
    required this.queue,
    this.trialOrder,
    this.savedEventIds = const {},
    this.manifest,
  });

  final String childId;
  final String sessionId;
  final String runId;
  final String ageBand;
  final EventQueue queue;
  final List<String>? trialOrder;
  final Set<String> savedEventIds;
  final ActivityManifest? manifest;

  @override
  State<StarsNotCloudsScreen> createState() => _StarsNotCloudsScreenState();
}

class _StarsNotCloudsScreenState extends State<StarsNotCloudsScreen>
    with WidgetsBindingObserver {
  late final List<String> _trials;
  final _answered = <int>{};
  final _clock = Stopwatch();
  Timer? _timer;
  int _index = 0;
  bool _ready = true;
  bool _paused = false;
  bool _showing = false;
  bool _saving = false;
  bool _done = false;
  bool _foreground = true;
  bool _quitRequested = false;
  QueuedEvent? _unsaved;

  Duration get _stimulusDuration {
    final byBand = widget.manifest?.timing['stimulus_ms_by_age_band'];
    if (byBand is Map) {
      final raw = byBand[widget.ageBand];
      if (raw is int && raw > 0) return Duration(milliseconds: raw);
    }
    return Duration(milliseconds: widget.ageBand == '5_7' ? 750 : 500);
  }

  Duration get _gapDuration {
    final raw = widget.manifest?.timing['inter_trial_gap_ms'];
    if (raw is int && raw > 0) return Duration(milliseconds: raw);
    return const Duration(milliseconds: 350);
  }

  bool get _pauseAllowed => widget.manifest?.timing['pause_allowed'] != false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _trials = widget.trialOrder ?? newStarsTrialOrder();
    if (widget.trialOrder != null) {
      for (var i = 0; i < _trials.length; i++) {
        if (widget.savedEventIds.contains(starsResponseId(widget.runId, i))) {
          _answered.add(i);
        }
      }
      _quitRequested = widget.savedEventIds.contains(starsQuitId(widget.runId));
      _nextUnanswered();
      _done = _quitRequested || _index == _trials.length;
    }
  }

  void _nextUnanswered() {
    while (_answered.contains(_index)) {
      _index++;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && !_done) {
      _pause(fromLifecycle: true);
    }
  }

  void _pause({bool fromLifecycle = false}) {
    if (_done || _saving) return;
    _timer?.cancel();
    _clock.stop();
    setState(() {
      _paused = fromLifecycle ? (_paused || !_ready) : true;
      _ready = true;
      _showing = false;
    });
  }

  void _showTrial() {
    if (!_foreground || _done) return;
    setState(() {
      _ready = false;
      _showing = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_showing) return;
      _clock
        ..reset()
        ..start();
      _timer = Timer(_stimulusDuration, () => _respond(false));
    });
  }

  QueuedEvent _event(
    String type,
    Map<String, dynamic> payload, {
    required String? eventId,
  }) => QueuedEvent.create(
    childId: widget.childId,
    sessionId: widget.sessionId,
    activityRunId: widget.runId,
    activity: starsNotClouds,
    eventType: type,
    payload: payload,
    eventId: eventId,
  );

  void _respond(bool tapped) {
    if (!_showing || !_clock.isRunning) return;
    _timer?.cancel();
    _clock.stop();
    _save(
      _event(
        'response',
        {
          'trial_type': _trials[_index],
          'responded': tapped,
          'reaction_ms': tapped ? _clock.elapsedMilliseconds : null,
        },
        eventId: widget.trialOrder == null
            ? null
            : starsResponseId(widget.runId, _index),
      ),
    );
  }

  void _quit() {
    if (_saving || _unsaved != null || _done) return;
    _timer?.cancel();
    _clock.stop();
    _save(
      _event('quit', {
        'trials_remaining': _trials.length - _answered.length,
      }, eventId: widget.trialOrder == null ? null : starsQuitId(widget.runId)),
    );
  }

  Future<void> _save(QueuedEvent event) async {
    setState(() {
      _showing = false;
      _saving = true;
      _unsaved = event;
    });
    try {
      await widget.queue.enqueue(event);
    } on Exception {
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    if (event.eventType == 'response') {
      _answered.add(_index);
      _nextUnanswered();
    } else {
      _quitRequested = true;
    }
    setState(() {
      _saving = false;
      _unsaved = null;
      _done = _quitRequested || _index == _trials.length;
    });
    if (!_done && _foreground && !_ready) {
      _timer = Timer(_gapDuration, _showTrial);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isStar = _index < _trials.length && _trials[_index] == 'go';
    final target = isStar ? l10n.starsStar : l10n.starsCloud;
    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.space &&
            _showing &&
            _clock.isRunning) {
          _respond(true);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: ActivityPlayShell(
        title: l10n.starsTitle,
        icon: Icons.star_rounded,
        color: SafarColors.peach,
        instructions: l10n.starsInstructions,
        doneStatus: !_done ? null : (_quitRequested ? 'quit' : 'completed'),
        ready: _ready,
        paused: _paused,
        hasProgress: _answered.isNotEmpty,
        saving: _saving,
        hasUnsavedError: _unsaved != null,
        onStartOrResume: _showTrial,
        onPause: _pauseAllowed ? _pause : null,
        onQuit: _quit,
        onRetrySave: () => _save(_unsaved!),
        onFinish: _leave,
        startButtonKey: const Key('stars-start'),
        stopButtonKey: const Key('stars-stop'),
        finishButtonKey: const Key('stars-finish'),
        showStopInPlay: _unsaved == null,
        playBody: Center(
          child: SizedBox(
            width: 240,
            height: 160,
            child: _showing
                ? FilledButton.tonal(
                    key: const Key('stars-target'),
                    onPressed: () => _respond(true),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isStar ? Icons.star_rounded : Icons.cloud,
                          size: 70,
                        ),
                        Semantics(liveRegion: true, child: Text(target)),
                      ],
                    ),
                  )
                : Center(child: Text(l10n.starsWait)),
          ),
        ),
      ),
    );
  }

  void _leave() =>
      Navigator.of(context).pop(_quitRequested ? 'quit' : 'completed');
}
