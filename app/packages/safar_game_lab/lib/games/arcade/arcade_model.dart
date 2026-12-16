import 'dart:math';
import 'dart:ui';

import '../../telemetry/game_telemetry.dart';

const arcadeSize = Size(400, 410);

class ArcadeAction {
  const ArcadeAction(
    this.position,
    this.label,
    this.activate, {
    this.radius = 24,
  });
  final Offset position;
  final String label;
  final VoidCallback activate;
  final double radius;
}

class ArcadeBurst {
  const ArcadeBurst(this.position, this.color, this.born);
  final Offset position;
  final Color color;
  final double born;
}

abstract class ArcadeModel {
  ArcadeModel(String gameId, {Random? random})
    : telemetry = GameTelemetry(gameId),
      random = random ?? Random();

  final GameTelemetry telemetry;
  final Random random;
  final bursts = <ArcadeBurst>[];
  int level = 1;
  static const levelCount = 3;
  double time = 0;
  double _levelStarted = 0;
  int score = 0;
  bool levelComplete = false;
  String feedback = '';
  int cue = 0;

  int get activeMs => (time * 1000).round();
  bool get finished => levelComplete && level == levelCount;
  String get progress;
  List<ArcadeAction> get actions;

  void begin() {
    _levelStarted = time;
    levelComplete = false;
    bursts.clear();
    record('level_started');
    setup();
  }

  void nextLevel() {
    if (!levelComplete || finished) return;
    level++;
    begin();
  }

  void advance(double seconds) {
    if (levelComplete) return;
    time += seconds;
    bursts.removeWhere((effect) => time - effect.born > .65);
    update(seconds);
  }

  GameStimulus present(String kind, [Map<String, Object?> data = const {}]) =>
      telemetry.present(level, activeMs, kind, data);

  void record(
    String kind, {
    GameStimulus? stimulus,
    String? result,
    bool reaction = false,
    Map<String, Object?> data = const {},
  }) => telemetry.record(
    level,
    activeMs,
    kind,
    stimulus: stimulus,
    result: result,
    measureReaction: reaction,
    data: data,
  );

  void sparkle(Offset position, Color color) {
    bursts.add(ArcadeBurst(position, color, time));
    cue++;
  }

  void complete() {
    if (levelComplete) return;
    levelComplete = true;
    record(
      'level_completed',
      data: {
        'completionMs': ((time - _levelStarted) * 1000).round(),
        'score': score,
      },
    );
    if (finished) telemetry.finish(level, activeMs, 'completed');
  }

  void setup();
  void update(double seconds);
}
