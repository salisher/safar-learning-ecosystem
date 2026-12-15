import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../api/models.dart';
import '../comfort_controller.dart';
import '../events/event_queue.dart';
import '../events/queued_event.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'activity_page.dart';
import 'safar_theme.dart';

const copyThePattern = 'copy_the_pattern';
const _uuid = Uuid();

// Deterministic UUIDv5 IDs scoped to the run UUID so offline retries and
// resumed runs de-duplicate cleanly on the server.
String copyPatternResponseId(String runId, int index) =>
    _uuid.v5(runId, '$copyThePattern:response:$index');

String copyPatternQuitId(String runId) =>
    _uuid.v5(runId, '$copyThePattern:quit');

typedef CopyPatternTrial = ({int length, List<int> sequence});

List<CopyPatternTrial> copyPatternTrials({
  required bool secondSet,
  Map<String, dynamic> timing = const {},
}) {
  final gridSize = ((timing['grid_size'] as int?) ?? 9).clamp(4, 16);
  final rawLengths = timing['lengths'];
  final lengths = <int>[];
  if (rawLengths is List) {
    for (final item in rawLengths) {
      if (item is int && item >= 1) {
        lengths.add(item.clamp(1, gridSize));
      }
    }
  }
  final effectiveLengths = lengths.isEmpty
      ? const [2, 2, 3, 3, 4, 4, 5, 5, 6, 6]
      : lengths;
  final seed =
      (timing[secondSet ? 'set_b_seed' : 'set_a_seed'] as int?) ??
      (secondSet ? 733 : 419);
  final random = Random(seed);
  return [
    for (final length in effectiveLengths)
      (
        length: length,
        sequence: ([
          for (var i = 0; i < gridSize; i++) i,
        ]..shuffle(random)).sublist(0, length),
      ),
  ];
}

class CopyThePatternScreen extends StatefulWidget {
  const CopyThePatternScreen({
    super.key,
    required this.childId,
    required this.sessionId,
    required this.runId,
    required this.queue,
    this.dayIndex,
    this.savedEventIds = const {},
    this.manifest,
    this.comfort,
  });

  final String childId;
  final String sessionId;
  final String runId;
  final EventQueue queue;
  final int? dayIndex;
  final Set<String> savedEventIds;
  final ActivityManifest? manifest;
  final ComfortController? comfort;

  @override
  State<CopyThePatternScreen> createState() => _CopyThePatternScreenState();
}

class _CopyThePatternScreenState extends State<CopyThePatternScreen>
    with WidgetsBindingObserver {
  late final List<CopyPatternTrial> _trials;
  late final int _gridCols;
  late final int _gridSize;
  late final Duration _highlightDuration;
  late final Duration _gapDuration;
  late final bool _pauseAllowed;

  final _answered = <int>{};
  final _tapped = <int>[];
  Timer? _timer;
  int _index = 0;
  int? _litBlock;
  int _demoStep = 0;
  bool _showingSequence = false;
  bool _ready = true;
  bool _paused = false;
  bool _saving = false;
  bool _foreground = true;
  String? _status;
  QueuedEvent? _unsaved;

  Map<String, dynamic> get _timing => widget.manifest?.timing ?? const {};

  bool get _hasValidRunUuid => Uuid.isValidUUID(fromString: widget.runId);

  String? _responseId(int index) =>
      _hasValidRunUuid ? copyPatternResponseId(widget.runId, index) : null;

  String? _quitId() =>
      _hasValidRunUuid ? copyPatternQuitId(widget.runId) : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final timing = _timing;
    final secondSetMinDay = (timing['second_set_min_day'] as int?) ?? 7;
    _gridSize = ((timing['grid_size'] as int?) ?? 9).clamp(4, 16);
    _gridCols =
        (widget.manifest?.assets['grid_cols'] as int?) ??
        sqrt(_gridSize).ceil().clamp(2, 4);
    _highlightDuration = Duration(
      milliseconds: (timing['highlight_ms'] as int?) ?? 650,
    );
    _gapDuration = Duration(
      milliseconds: (timing['inter_step_gap_ms'] as int?) ?? 250,
    );
    _pauseAllowed = (timing['pause_allowed'] as bool?) ?? true;
    _trials = copyPatternTrials(
      secondSet: (widget.dayIndex ?? 3) >= secondSetMinDay,
      timing: timing,
    );

    if (widget.savedEventIds.isNotEmpty && _hasValidRunUuid) {
      if (widget.savedEventIds.contains(copyPatternQuitId(widget.runId))) {
        _status = 'quit';
        _ready = false;
        return;
      }
      for (var i = 0; i < _trials.length; i++) {
        if (widget.savedEventIds.contains(
          copyPatternResponseId(widget.runId, i),
        )) {
          _answered.add(i);
        }
      }
      _nextUnanswered();
      if (_index >= _trials.length) {
        _status = 'completed';
        _ready = false;
      }
    }
  }

  void _nextUnanswered() {
    while (_index < _trials.length && _answered.contains(_index)) {
      _index++;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && _status == null && !_ready && !_saving) {
      _pause();
    }
  }

  void _pause() {
    if (_status != null || _saving || _ready) return;
    _timer?.cancel();
    setState(() {
      _ready = true;
      _paused = true;
      _showingSequence = false;
      _litBlock = null;
      _tapped.clear();
    });
  }

  void _startDemo() {
    if (_status != null || _saving) return;
    _timer?.cancel();
    setState(() {
      _ready = false;
      _paused = false;
      _showingSequence = true;
      _demoStep = 0;
      _litBlock = null;
      _tapped.clear();
    });
    _showNextBlock();
  }

  void _showNextBlock() {
    if (!mounted || _status != null || _ready || !_foreground) return;
    final sequence = _trials[_index].sequence;
    if (_demoStep >= sequence.length) {
      setState(() {
        _showingSequence = false;
        _litBlock = null;
      });
      return;
    }
    setState(() => _litBlock = sequence[_demoStep]);
    _timer = Timer(_highlightDuration, () {
      if (!mounted || _status != null || _ready || !_foreground) return;
      setState(() => _litBlock = null);
      _demoStep++;
      if (_demoStep >= sequence.length) {
        setState(() => _showingSequence = false);
      } else {
        _timer = Timer(_gapDuration, _showNextBlock);
      }
    });
  }

  void _tapBlock(int blockIndex) {
    if (_status != null || _saving || _ready || _showingSequence) return;
    final trial = _trials[_index];
    setState(() => _tapped.add(blockIndex));
    if (_tapped.length < trial.length) return;

    var correctOrder = _tapped.length == trial.sequence.length;
    if (correctOrder) {
      for (var i = 0; i < trial.sequence.length; i++) {
        if (_tapped[i] != trial.sequence[i]) {
          correctOrder = false;
          break;
        }
      }
    }
    unawaited(
      _save(
        QueuedEvent.create(
          childId: widget.childId,
          sessionId: widget.sessionId,
          activityRunId: widget.runId,
          activity: copyThePattern,
          eventType: 'response',
          eventId: _responseId(_index),
          payload: {
            'sequence_length': trial.length,
            'correct_order': correctOrder,
          },
        ),
      ),
    );
  }

  Future<void> _quit() async {
    if (_saving || _status != null) return;
    _timer?.cancel();
    await _save(
      QueuedEvent.create(
        childId: widget.childId,
        sessionId: widget.sessionId,
        activityRunId: widget.runId,
        activity: copyThePattern,
        eventType: 'quit',
        eventId: _quitId(),
        payload: {'trials_remaining': _trials.length - _answered.length},
      ),
    );
  }

  Future<void> _save(QueuedEvent event) async {
    _timer?.cancel();
    setState(() {
      _showingSequence = false;
      _litBlock = null;
      _unsaved = event;
      _saving = true;
    });
    try {
      await widget.queue.enqueue(event);
    } on Exception {
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    setState(() {
      _unsaved = null;
      _saving = false;
      _tapped.clear();
      if (event.eventType == 'quit') {
        _status = 'quit';
      } else {
        _answered.add(_index);
        _nextUnanswered();
        if (_index >= _trials.length) {
          _status = 'completed';
        }
      }
    });
    if (_status == null && _foreground && !_ready) {
      _timer = Timer(_gapDuration, _startDemo);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final comfort = widget.comfort ?? ServicesScope.maybeOf(context)?.comfort;
    Widget buildShell() {
      final prefs = comfort?.prefs ?? const ComfortPreferences();
      return ActivityPlayShell(
        title: l10n.activityCopy,
        icon: Icons.category_rounded,
        color: SafarColors.peach,
        instructions: l10n.copyPatternInstructions,
        doneStatus: _status,
        ready: _ready,
        paused: _paused,
        hasProgress: _answered.isNotEmpty || _index > 0,
        saving: _saving,
        hasUnsavedError: _unsaved != null,
        showSavingSpinnerOnUnsaved: true,
        onStartOrResume: _startDemo,
        onPause: _pauseAllowed ? _pause : null,
        onQuit: _quit,
        onRetrySave: () => _save(_unsaved!),
        onFinish: () => Navigator.of(context).pop(_status),
        startButtonKey: const Key('copy-pattern-start'),
        stopButtonKey: const Key('copy-pattern-stop'),
        finishButtonKey: const Key('copy-pattern-done'),
        playBody: _index < _trials.length
            ? _patternBody(l10n, prefs)
            : const SizedBox.shrink(),
      );
    }

    if (comfort == null) return buildShell();
    return ListenableBuilder(
      listenable: comfort,
      builder: (_, _) => buildShell(),
    );
  }

  Widget _patternBody(AppLocalizations l10n, ComfortPreferences prefs) {
    final trial = _trials[_index];
    final reduceMotion =
        prefs.reducedMotion || MediaQuery.of(context).disableAnimations;
    final idleColor = prefs.calmMode
        ? const Color(0xFFE7E2D8)
        : SafarColors.peach;
    final litColor = prefs.calmMode
        ? const Color(0xFF476C67)
        : SafarColors.teal;
    final tappedColor = prefs.calmMode
        ? const Color(0xFFD5E1DD)
        : SafarColors.mint;
    final animDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 140);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.copyPatternRound(_index + 1, _trials.length),
          key: const Key('copy-pattern-round'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Semantics(
          liveRegion: true,
          child: Text(
            _showingSequence ? l10n.copyPatternWatch : l10n.copyPatternTap,
            key: const Key('copy-pattern-prompt'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.copyPatternProgress(_tapped.length, trial.length),
          key: const Key('copy-pattern-progress'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _gridSize,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _gridCols,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemBuilder: (context, i) {
                final isLit = _litBlock == i;
                final tapOrder = _tapped.indexOf(i);
                final isTapped = tapOrder >= 0;
                final fill = isLit
                    ? litColor
                    : isTapped
                    ? tappedColor
                    : idleColor;
                final foreground = isLit ? Colors.white : SafarColors.navy;
                return Semantics(
                  button: true,
                  enabled: !_showingSequence && !_saving,
                  label: l10n.copyPatternBlockLabel(i + 1),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: Key('pattern-block-$i'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: _showingSequence || _saving
                          ? null
                          : () => _tapBlock(i),
                      child: AnimatedContainer(
                        duration: animDuration,
                        decoration: BoxDecoration(
                          color: fill,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isLit
                                ? SafarColors.navy
                                : SafarColors.navy.withValues(alpha: 0.28),
                            width: isLit ? 3 : 1.5,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            isLit
                                ? Icons.auto_awesome_rounded
                                : isTapped
                                ? Icons.check_rounded
                                : Icons.crop_square_rounded,
                            size: 32,
                            color: foreground,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
