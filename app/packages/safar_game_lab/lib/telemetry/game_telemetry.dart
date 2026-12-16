import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

class GameStimulus {
  const GameStimulus(this.id, this.activeMs, this.presentedAt);
  final int id;
  final int activeMs;
  final String presentedAt;
}

class GameTelemetry {
  GameTelemetry(
    this.gameId, {
    DateTime Function()? now,
    this.mode,
    this.stageId,
    this.difficulty,
  }) : _now = now ?? DateTime.now {
    final random = Random.secure();
    sessionId = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    startedAt = _timestamp();
  }

  final String gameId;
  final String? mode;
  final String? stageId;
  final int? difficulty;
  final DateTime Function() _now;
  late final String sessionId;
  late final String startedAt;
  final _events = <Map<String, Object?>>[];
  final _levels = <int, _LevelMetrics>{};
  int _nextStimulus = 0;
  String? _outcome;
  int? _duration;
  void Function()? onChanged;

  String _timestamp() => _now().toUtc().toIso8601String();

  GameStimulus present(
    int level,
    int activeMs,
    String kind, [
    Map<String, Object?> data = const {},
  ]) {
    final stimulus = GameStimulus(_nextStimulus++, activeMs, _timestamp());
    record(level, activeMs, kind, stimulus: stimulus, data: data);
    return stimulus;
  }

  void record(
    int level,
    int activeMs,
    String kind, {
    GameStimulus? stimulus,
    String? result,
    bool measureReaction = false,
    Map<String, Object?> data = const {},
  }) {
    if (_outcome != null) return;
    final metrics = _levels.putIfAbsent(level, _LevelMetrics.new);
    switch (result) {
      case 'correct':
        metrics.correct++;
      case 'incorrect':
        metrics.incorrect++;
      case 'missed':
        metrics.missed++;
    }
    final reaction = measureReaction && stimulus != null
        ? max(0, activeMs - stimulus.activeMs)
        : null;
    if (reaction != null) {
      metrics.reactionCount++;
      metrics.reactionSum += reaction;
    }
    if (kind == 'level_completed') {
      metrics.completionMs = data['completionMs'] as int?;
    }
    _events.add({
      'type': kind,
      'level': level,
      'timestamp': _timestamp(),
      'activeMs': activeMs,
      if (mode != null) ...{'sessionId': sessionId, 'gameId': gameId},
      'mode': ?mode,
      'levelId': ?stageId,
      'difficulty': ?(difficulty ?? (mode == null ? null : level)),
      if (stimulus != null) ...{
        'stimulusId': stimulus.id,
        'stimulusPresentedAt': stimulus.presentedAt,
        'stimulusActiveMs': stimulus.activeMs,
      },
      'reactionMs': ?reaction,
      'result': ?result,
      if (data.isNotEmpty) 'data': data,
    });
    onChanged?.call();
  }

  void finish(int level, int activeMs, String outcome) {
    if (_outcome != null) return;
    record(level, activeMs, 'session_ended', data: {'outcome': outcome});
    _outcome = outcome;
    _duration = activeMs;
    onChanged?.call();
  }

  Map<String, Object?> toJson() {
    final correct = _levels.values.fold(0, (sum, value) => sum + value.correct);
    final incorrect = _levels.values.fold(
      0,
      (sum, value) => sum + value.incorrect,
    );
    final missed = _levels.values.fold(0, (sum, value) => sum + value.missed);
    return {
      'schemaVersion': 1,
      'sessionId': sessionId,
      'gameId': gameId,
      'mode': ?mode,
      'levelId': ?stageId,
      'difficulty': ?difficulty,
      'startedAt': startedAt,
      'outcome': _outcome ?? 'in_progress',
      'activeDurationMs': _duration,
      'completionTimeMs': _outcome == 'completed' ? _duration : null,
      'correct': correct,
      'incorrect': incorrect,
      'missed': missed,
      'accuracy': _accuracy(correct, incorrect),
      'levels': {
        for (final entry in _levels.entries)
          '${entry.key}': entry.value.toJson(),
      },
      'events': List.of(_events),
    };
  }

  static double? _accuracy(int correct, int incorrect) =>
      correct + incorrect == 0 ? null : correct / (correct + incorrect);
}

class _LevelMetrics {
  int correct = 0;
  int incorrect = 0;
  int missed = 0;
  int reactionSum = 0;
  int reactionCount = 0;
  int? completionMs;

  Map<String, Object?> toJson() => {
    'correct': correct,
    'incorrect': incorrect,
    'missed': missed,
    'accuracy': GameTelemetry._accuracy(correct, incorrect),
    'meanReactionMs': reactionCount == 0 ? null : reactionSum / reactionCount,
    'completionTimeMs': completionMs,
  };
}

class LocalGameTelemetry {
  LocalGameTelemetry._();

  static final instance = LocalGameTelemetry._();
  static const _prefix = 'safar.game.session.v1.';
  Future<void>? _pending;
  Object? _saveError;

  void save(GameTelemetry session) {
    final key = '$_prefix${session.sessionId}';
    final json = jsonEncode(session.toJson());
    final pending = (_pending ?? Future<void>.value())
        .then((_) async {
          final preferences = await SharedPreferences.getInstance();
          if (!await preferences.setString(key, json)) {
            throw StateError('Could not save the game session');
          }
        })
        .catchError((Object error) {
          _saveError = error;
        });
    _pending = pending;
    pending.then((_) {
      if (identical(_pending, pending)) _pending = null;
    });
  }

  Future<String> exportJson() async {
    await _pending;
    if (_saveError != null) throw StateError('A session could not be saved.');
    final preferences = await SharedPreferences.getInstance();
    final sessions = [
      for (final key in preferences.getKeys())
        if (key.startsWith(_prefix)) jsonDecode(preferences.getString(key)!),
    ];
    sessions.sort(
      (a, b) => (a['startedAt'] as String).compareTo(b['startedAt'] as String),
    );
    return const JsonEncoder.withIndent('  ')
        .convert({'schemaVersion': 1, 'sessions': sessions});
  }

  Future<void> clear() async {
    await _pending;
    final preferences = await SharedPreferences.getInstance();
    for (final key in preferences.getKeys().where(
      (key) => key.startsWith(_prefix),
    )) {
      if (!await preferences.remove(key)) {
        throw StateError('Could not remove a game session');
      }
    }
    _saveError = null;
  }
}
