import '../../telemetry/game_telemetry.dart';

enum PuzzleMode { practice, assessment }

abstract class PuzzleModel {
  PuzzleModel(String gameId, this.mode)
    : telemetry = GameTelemetry(gameId, mode: mode.name);

  final PuzzleMode mode;
  final GameTelemetry telemetry;
  final clock = Stopwatch();
  GameStimulus? _prompt;
  int get tier => 1;
  int get elapsed => clock.elapsedMilliseconds;
  bool complete = false;
  String feedback = '';
  int effect = 0;
  String get status;
  String? get hint => null;

  void start() {
    clock.start();
    presentDecision('run_presented');
  }

  GameStimulus stimulus(String type, [Map<String, Object?> data = const {}]) =>
      telemetry.present(tier, elapsed, type, data);

  void presentDecision(String type, [Map<String, Object?> data = const {}]) {
    _prompt = stimulus(type, data);
  }

  void event(
    String type, {
    bool? valid,
    bool missed = false,
    Object? action,
    Object? expected,
    String? error,
    Map<String, Object?> data = const {},
    bool decision = false,
    GameStimulus? target,
  }) {
    telemetry.record(
      tier,
      elapsed,
      type,
      stimulus: target ?? (decision ? _prompt : null),
      result: missed
          ? 'missed'
          : valid == null
          ? null
          : valid
          ? 'correct'
          : 'incorrect',
      measureReaction: decision,
      data: {
        'action': ?action,
        'expected': ?expected,
        'valid': ?valid,
        'errorCategory': ?error,
        ...data,
      },
    );
    if (decision && target == null) presentDecision('next_decision_presented');
  }

  void finish([Map<String, Object?> data = const {}]) {
    if (complete) return;
    complete = true;
    clock.stop();
    effect++;
    event('level_completed', data: {'completionMs': elapsed, ...data});
    telemetry.finish(tier, elapsed, 'completed');
  }

  void interruptInput() {}
  void update(double dt) {}
}
