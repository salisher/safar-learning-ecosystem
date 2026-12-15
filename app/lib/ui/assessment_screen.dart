import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../api/models.dart';
import '../events/event_queue.dart';
import '../events/queued_event.dart';
import '../l10n/gen/app_localizations.dart';
import '../services.dart';
import 'activity_page.dart';
import 'color_blocks_page.dart';
import 'common.dart';
import 'safar_theme.dart';
import 'word_audio.dart';

const watchThePond = 'watch_the_pond';
const whichWord = 'which_word';
const _uuid = Uuid();

// Deterministic event IDs scoped to the run UUID so resumed or replayed trials
// de-duplicate cleanly on the server.
String assessmentResponseId(String activity, String runId, int index) =>
    _uuid.v5(runId, '$activity:response:$index');

String assessmentQuitId(String activity, String runId) =>
    _uuid.v5(runId, '$activity:quit');

typedef PondTrial = ({bool target, bool distractor, int bucket});

List<PondTrial> pondTrials({
  required bool secondSet,
  Map<String, dynamic> timing = const {},
}) {
  final seed =
      (timing[secondSet ? 'set_b_seed' : 'set_a_seed'] as int?) ??
      (secondSet ? 821 : 379);
  final distractorInterval = (timing['distractor_interval'] as int?) ?? 10;
  final distractorOffset =
      (timing[secondSet ? 'set_b_distractor_offset' : 'set_a_distractor_offset']
          as int?) ??
      (secondSet ? 7 : 3);
  final buckets = (timing['buckets'] as int?) ?? 2;
  final targets = (timing['targets_per_bucket'] as int?) ?? 15;
  final nontargets = (timing['nontargets_per_bucket'] as int?) ?? 45;
  final random = Random(seed);
  return [
    for (var bucket = 0; bucket < buckets; bucket++) ...[
      for (final (index, target) in ([
        ...List.filled(targets, true),
        ...List.filled(nontargets, false),
      ]..shuffle(random)).indexed)
        (
          target: target,
          distractor: index % distractorInterval == distractorOffset,
          bucket: bucket,
        ),
    ],
  ];
}

typedef WordItem = ({String key, String audioAsset, IconData icon, Color tint});
typedef _WordTrial = ({WordItem first, WordItem second, WordItem target});

const _knownWords = <String, (IconData, Color)>{
  'cat': (Icons.pets_rounded, SafarColors.peach),
  'bat': (Icons.nights_stay_rounded, SafarColors.lavender),
  'coat': (Icons.checkroom_rounded, SafarColors.mint),
  'goat': (Icons.cruelty_free_rounded, SafarColors.peach),
  'bear': (Icons.forest_rounded, SafarColors.sand),
  'pear': (Icons.eco_rounded, SafarColors.mint),
  'chair': (Icons.chair_rounded, SafarColors.peach),
  'hair': (Icons.face_retouching_natural_rounded, SafarColors.lavender),
  'light': (Icons.lightbulb_rounded, SafarColors.yellow),
  'kite': (Icons.air_rounded, SafarColors.mint),
};

const _defaultWordPairs = <(String, String)>[
  ('cat', 'bat'),
  ('coat', 'goat'),
  ('bear', 'pear'),
  ('chair', 'hair'),
  ('light', 'kite'),
];

WordItem _wordItem(String key, Object? audioAsset) {
  final known = _knownWords[key];
  return (
    key: key,
    audioAsset: audioAsset is String
        ? audioAsset
        : 'assets/which_word/$key.wav',
    icon: known?.$1 ?? Icons.record_voice_over_rounded,
    tint: known?.$2 ?? SafarColors.lavender,
  );
}

String _wordLabel(AppLocalizations l10n, String key) => switch (key) {
  'cat' => l10n.wordCat,
  'bat' => l10n.wordBat,
  'coat' => l10n.wordCoat,
  'goat' => l10n.wordGoat,
  'bear' => l10n.wordBear,
  'pear' => l10n.wordPear,
  'chair' => l10n.wordChair,
  'hair' => l10n.wordHair,
  'light' => l10n.wordLight,
  'kite' => l10n.wordKite,
  _ =>
    key.isEmpty
        ? key
        : '${key[0].toUpperCase()}${key.substring(1).replaceAll('_', ' ')}',
};

List<_WordTrial> _buildWordTrials(ActivityManifest? manifest) {
  final rawPairs = manifest?.assets['pairs'];
  final pairs = <(WordItem, WordItem)>[];
  if (rawPairs is List) {
    for (final entry in rawPairs) {
      if (entry is Map &&
          entry['first'] is String &&
          entry['second'] is String) {
        pairs.add((
          _wordItem(entry['first'] as String, entry['first_audio']),
          _wordItem(entry['second'] as String, entry['second_audio']),
        ));
      }
    }
  }
  final effectivePairs = pairs.isNotEmpty
      ? pairs
      : [
          for (final (first, second) in _defaultWordPairs)
            (_wordItem(first, null), _wordItem(second, null)),
        ];
  final rounds = (manifest?.timing['rounds'] as int?) ?? 4;
  return [
    for (var round = 0; round < rounds; round++)
      for (final (index, (first, second)) in effectivePairs.indexed)
        (
          first: round.isOdd ? second : first,
          second: round.isOdd ? first : second,
          target: (round ~/ 2 + index).isEven ? first : second,
        ),
  ];
}

class AssessmentScreen extends StatefulWidget {
  const AssessmentScreen({
    super.key,
    required this.activity,
    required this.childId,
    required this.sessionId,
    required this.runId,
    required this.queue,
    this.dayIndex,
    this.savedEventIds = const {},
    this.manifest,
    this.playPrompt = playWord,
  });

  final String activity;
  final String childId;
  final String sessionId;
  final String runId;
  final EventQueue queue;
  final int? dayIndex;
  final Set<String> savedEventIds;
  final ActivityManifest? manifest;
  final Future<void> Function(String) playPrompt;

  @override
  State<AssessmentScreen> createState() => _AssessmentScreenState();
}

class _AssessmentScreenState extends State<AssessmentScreen>
    with WidgetsBindingObserver {
  late final List<PondTrial> _pond;
  late final List<_WordTrial> _wordTrials;
  final _answered = <int>{};
  final _clock = Stopwatch();
  Timer? _timer;
  int _index = 0;
  int? _responseMs;
  int _promptGeneration = 0;
  bool _ready = true;
  bool _paused = false;
  bool _showing = false;
  bool _saving = false;
  bool _listening = false;
  bool _audioError = false;
  bool _foreground = true;
  QueuedEvent? _unsaved;
  String? _status;

  bool get _isPond => widget.activity == watchThePond;
  int get _count => _isPond ? _pond.length : _wordTrials.length;
  bool get _hasUuidRun => Uuid.isValidUUID(fromString: widget.runId);
  bool get _pauseAllowed => widget.manifest?.timing['pause_allowed'] != false;
  bool get _replayAllowed => widget.manifest?.timing['replay_allowed'] != false;

  Duration get _pondStimulusDuration {
    final raw = widget.manifest?.timing['stimulus_ms'];
    if (raw is int && raw > 0) return Duration(milliseconds: raw);
    return const Duration(milliseconds: 1200);
  }

  Duration get _pondGapDuration {
    final raw = widget.manifest?.timing['inter_trial_gap_ms'];
    if (raw is int && raw > 0) return Duration(milliseconds: raw);
    return const Duration(milliseconds: 400);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final timing = widget.manifest?.timing ?? const <String, dynamic>{};
    final secondSetMinDay = (timing['second_set_min_day'] as int?) ?? 6;
    _pond = pondTrials(
      secondSet: (widget.dayIndex ?? 0) >= secondSetMinDay,
      timing: timing,
    );
    _wordTrials = _buildWordTrials(widget.manifest);
    if (_hasUuidRun && widget.savedEventIds.isNotEmpty) {
      for (var i = 0; i < _count; i++) {
        if (widget.savedEventIds.contains(
          assessmentResponseId(widget.activity, widget.runId, i),
        )) {
          _answered.add(i);
        }
      }
      if (widget.savedEventIds.contains(
        assessmentQuitId(widget.activity, widget.runId),
      )) {
        _status = 'quit';
      }
      _nextUnanswered();
      if (_status == null && _index >= _count) {
        _status = 'completed';
      }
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
    if (_foreground || _status != null) return;
    _pause(fromLifecycle: true);
  }

  void _pause({bool fromLifecycle = false}) {
    if (_status != null || _saving) return;
    _timer?.cancel();
    _clock.stop();
    _stopPrompt();
    setState(() {
      _paused = fromLifecycle ? (_paused || !_ready) : true;
      _ready = true;
      _showing = false;
    });
  }

  void _showPond() {
    if (!_foreground) return;
    _responseMs = null;
    setState(() {
      _ready = false;
      _showing = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_showing) return;
      _clock
        ..reset()
        ..start();
      _timer = Timer(_pondStimulusDuration, _finishPondTrial);
    });
  }

  void _finishPondTrial() {
    final trial = _pond[_index];
    _clock.stop();
    unawaited(
      _record('response', {
        'trial_type': trial.target ? 'target' : 'nontarget',
        'responded': _responseMs != null,
        'reaction_ms': _responseMs,
        'time_bucket': trial.bucket,
        'distractor': trial.distractor,
      }),
    );
  }

  Future<void> _listen({bool replay = false}) async {
    final generation = ++_promptGeneration;
    setState(() {
      _listening = true;
      _audioError = false;
      if (!replay) _showing = false;
    });
    try {
      final target = _wordTrials[_index].target;
      if (widget.playPrompt == playWord) {
        await playWordAsset(target.audioAsset);
      } else {
        await widget.playPrompt(target.key);
      }
      if (!mounted || generation != _promptGeneration) return;
      setState(() => _showing = true);
      if (!replay) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_showing) return;
          _clock
            ..reset()
            ..start();
        });
      }
    } on Object {
      if (mounted && generation == _promptGeneration) {
        setState(() => _audioError = true);
      }
    } finally {
      if (mounted && generation == _promptGeneration) {
        setState(() => _listening = false);
      }
    }
  }

  void _stopPrompt() {
    _promptGeneration++;
    if (_listening && widget.playPrompt == playWord) unawaited(stopWord());
    _listening = false;
  }

  void _choose(WordItem selected) {
    if (!_clock.isRunning || !_showing) return;
    _clock.stop();
    _stopPrompt();
    unawaited(
      _record('response', {
        'target': _wordTrials[_index].target.key,
        'selected': selected.key,
        'reaction_ms': _clock.elapsedMilliseconds,
      }),
    );
  }

  void _quit() {
    if (_unsaved != null) return;
    _timer?.cancel();
    _clock.stop();
    _stopPrompt();
    unawaited(_record('quit', {'trials_remaining': _count - _answered.length}));
  }

  Future<void> _record(String type, Map<String, dynamic> payload) => _save(
    QueuedEvent.create(
      childId: widget.childId,
      sessionId: widget.sessionId,
      activityRunId: widget.runId,
      activity: widget.activity,
      eventType: type,
      payload: payload,
      eventId: !_hasUuidRun
          ? null
          : switch (type) {
              'response' => assessmentResponseId(
                widget.activity,
                widget.runId,
                _index,
              ),
              'quit' => assessmentQuitId(widget.activity, widget.runId),
              _ => null,
            },
    ),
  );

  Future<void> _save(QueuedEvent event) async {
    setState(() {
      _showing = false;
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
      if (event.eventType == 'quit') {
        _status = 'quit';
      } else {
        _answered.add(_index);
        _nextUnanswered();
        if (_index >= _count) {
          _status = 'completed';
        }
      }
    });
    if (_isPond && _status == null && _foreground && !_ready) {
      _timer = Timer(_pondGapDuration, _showPond);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _clock.stop();
    _stopPrompt();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ActivityPlayShell(
      title: _isPond ? l10n.activityPond : l10n.activityWhichWord,
      icon: _isPond ? Icons.water_rounded : Icons.menu_book_rounded,
      color: _isPond ? SafarColors.mint : SafarColors.lavender,
      instructions: _isPond ? l10n.pondInstructions : l10n.wordInstructions,
      doneStatus: _status,
      ready: _ready,
      paused: _paused,
      hasProgress: _answered.isNotEmpty || _index > 0,
      saving: _saving,
      hasUnsavedError: _unsaved != null,
      showSavingSpinnerOnUnsaved: true,
      onStartOrResume: _isPond
          ? _showPond
          : () => setState(() => _ready = false),
      onPause: _pauseAllowed ? _pause : null,
      onQuit: _quit,
      onRetrySave: () => _save(_unsaved!),
      onFinish: () => Navigator.of(context).pop(_status),
      startButtonKey: const Key('assessment-start'),
      stopButtonKey: const Key('assessment-stop'),
      playBody: _isPond ? _pondStimulus(l10n) : _wordBody(l10n),
    );
  }

  Widget _pondStimulus(AppLocalizations l10n) {
    final trial = _pond[_index];
    final label = trial.target ? l10n.pondFish : l10n.pondLeaf;
    return SizedBox(
      height: 196,
      child: !_showing
          ? Center(child: Text(l10n.starsWait))
          : Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 240,
                  height: 172,
                  child: FilledButton.tonal(
                    key: const Key('pond-stimulus'),
                    style: FilledButton.styleFrom(
                      backgroundColor: trial.target
                          ? SafarColors.mint
                          : SafarColors.sand,
                      foregroundColor: SafarColors.navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    onPressed: () {
                      if (_clock.isRunning) {
                        _responseMs ??= _clock.elapsedMilliseconds;
                      }
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          trial.target
                              ? Icons.set_meal_rounded
                              : Icons.eco_rounded,
                          size: 68,
                          color: SafarColors.navy,
                        ),
                        const SizedBox(height: 8),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            label,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (trial.distractor)
                  const PositionedDirectional(
                    end: 4,
                    top: 10,
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: SafarColors.peach,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.flutter_dash,
                            size: 32,
                            color: SafarColors.navy,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _wordBody(AppLocalizations l10n) {
    final comfort = ServicesScope.maybeOf(context)?.comfort;
    Widget buildContent() {
      final soundOn = comfort?.prefs.soundEnabled ?? true;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!soundOn && comfort != null) ...[
            SafarNotice(
              l10n.comfortSoundMutedNotice,
              key: const Key('word-sound-muted'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('word-turn-sound-on'),
              onPressed: () => unawaited(comfort.setSoundEnabled(true)),
              icon: const Icon(Icons.volume_up_rounded),
              label: Text(l10n.comfortTurnSoundOn),
            ),
            const SizedBox(height: 12),
          ],
          if (_audioError) ...[
            Text(l10n.wordAudioError, textAlign: TextAlign.center),
            const SizedBox(height: 12),
          ],
          if (!_showing)
            BigButton(
              key: const Key('word-listen'),
              label: l10n.wordListen,
              busy: _listening,
              onPressed: soundOn ? _listen : null,
            )
          else ...[
            _wordChoices(l10n),
            if (_replayAllowed) ...[
              const SizedBox(height: 16),
              Center(
                child: OutlinedButton.icon(
                  key: const Key('word-replay'),
                  onPressed: _listening || !soundOn
                      ? null
                      : () => _listen(replay: true),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: Text(l10n.wordReplay),
                ),
              ),
            ],
          ],
        ],
      );
    }

    if (comfort == null) return buildContent();
    return ListenableBuilder(
      listenable: comfort,
      builder: (_, _) => buildContent(),
    );
  }

  Widget _wordChoices(AppLocalizations l10n) {
    final trial = _wordTrials[_index];
    final stacked = MediaQuery.textScalerOf(context).scale(16) > 24;
    Widget tile(WordItem choice) => Padding(
      padding: const EdgeInsets.all(6),
      child: FilledButton.tonal(
        key: Key('word-${choice.key}'),
        style: FilledButton.styleFrom(
          backgroundColor: choice.tint,
          foregroundColor: SafarColors.navy,
          minimumSize: const Size.fromHeight(144),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        onPressed: () => _choose(choice),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(choice.icon, size: 52, color: SafarColors.navy),
            const SizedBox(height: 10),
            Text(
              _wordLabel(l10n, choice.key),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ],
        ),
      ),
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [tile(trial.first), tile(trial.second)],
      );
    }
    return Row(
      children: [
        Expanded(child: tile(trial.first)),
        Expanded(child: tile(trial.second)),
      ],
    );
  }
}
