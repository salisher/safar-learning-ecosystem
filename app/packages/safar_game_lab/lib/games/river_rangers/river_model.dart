import 'dart:math';
import 'dart:ui';

import '../../telemetry/game_telemetry.dart';
import '../arcade/arcade_model.dart';

enum RiverPlatformKind { bank, island, log, lily }

class RiverPlatform {
  RiverPlatform(
    this.row,
    this.lane,
    this.kind,
    this.phase, {
    this.hasStar = false,
    this.debris = false,
  });
  final int row;
  final int lane;
  final RiverPlatformKind kind;
  final double phase;
  final bool debris;
  bool hasStar;
  bool get fixed =>
      kind == RiverPlatformKind.bank || kind == RiverPlatformKind.island;
}

class RiverJump {
  const RiverJump(
    this.from,
    this.aim,
    this.platform,
    this.start,
    this.stimulus,
  );
  final Offset from;
  final Offset aim;
  final RiverPlatform platform;
  final double start;
  final GameStimulus? stimulus;
}

class RiverModel extends ArcadeModel {
  RiverModel({super.random}) : super('river_rangers') {
    _buildRiver();
  }

  static const _rules = [
    (rows: 5, travel: 29.0, speed: .85, reach: 178.0, landing: 37.0),
    (rows: 6, travel: 36.0, speed: 1.28, reach: 162.0, landing: 32.0),
    (rows: 7, travel: 43.0, speed: 1.64, reach: 151.0, landing: 29.0),
  ];
  static const jumpSeconds = .47;
  final rows = <List<RiverPlatform>>[];
  final windows = <RiverPlatform, GameStimulus>{};
  final _rewardedRows = <int>{};
  GameStimulus? _rowCue;
  late RiverPlatform turtle;
  late RiverPlatform checkpoint;
  RiverJump? jump;
  double? _recoveryAt;
  double? _crossedAt;
  Offset? splash;
  int stars = 0;
  int crossings = 0;
  int _pendingMistakes = 0;

  @override
  String get progress => '$stars stars';

  int get destinationRow => rows.length - 1;
  int get nextRow => min(turtle.row + 1, destinationRow);
  bool get recovering => _recoveryAt != null;
  bool get crossed => _crossedAt != null;

  void _buildRiver() {
    final rule = _rules[level - 1];
    final middle = (rule.rows + 1) ~/ 2;
    rows
      ..clear()
      ..addAll([
        [RiverPlatform(0, 0, RiverPlatformKind.bank, 0)],
        for (var row = 1; row <= rule.rows; row++)
          if (row == middle)
            [RiverPlatform(row, 0, RiverPlatformKind.island, 0)]
          else
            [
              for (var lane = 0; lane < 2; lane++)
                RiverPlatform(
                  row,
                  lane,
                  (row + lane).isEven
                      ? RiverPlatformKind.lily
                      : RiverPlatformKind.log,
                  random.nextDouble() * pi * 2,
                  hasStar: lane == row % 2,
                  debris: level > 1 && row.isEven && lane == (row ~/ 2) % 2,
                ),
            ],
        [RiverPlatform(rule.rows + 1, 0, RiverPlatformKind.bank, 0)],
      ]);
    turtle = checkpoint = rows.first.single;
  }

  @override
  void setup() {
    _buildRiver();
    jump = null;
    splash = null;
    _recoveryAt = null;
    _crossedAt = null;
    _pendingMistakes = 0;
    _rewardedRows.clear();
    feedback = 'Tap a platform with a glowing rim.';
    _presentRow();
  }

  Offset position(RiverPlatform platform, [double? at]) {
    final y = 354 - platform.row * (293 / destinationRow);
    if (platform.fixed) return Offset(200, y);
    final rule = _rules[level - 1];
    final shift = sin((at ?? time) * rule.speed + platform.phase) * rule.travel;
    return Offset((platform.lane == 0 ? 121 : 279) + shift, y);
  }

  bool blocked(RiverPlatform platform, [double? at]) =>
      platform.debris && sin((at ?? time) * .93 + platform.phase) > .33;

  bool inReach(RiverPlatform platform) =>
      (position(platform) - position(turtle)).distance <=
      _rules[level - 1].reach;

  Offset get turtlePosition {
    final flight = jump;
    if (flight == null) return splash ?? position(turtle);
    final fraction = ((time - flight.start) / jumpSeconds).clamp(0.0, 1.0);
    return Offset.lerp(
      flight.from,
      flight.aim,
      fraction,
    )!.translate(0, -sin(pi * fraction) * 33);
  }

  @override
  List<ArcadeAction> get actions => [
    if (jump == null && !recovering && !crossed && !levelComplete)
      for (final platform in rows[nextRow])
        ArcadeAction(
          position(platform),
          _platformLabel(platform),
          () => tap(platform),
          radius: 28,
        ),
  ];

  String _platformLabel(RiverPlatform platform) => switch (platform.kind) {
    RiverPlatformKind.bank => 'Far bank',
    RiverPlatformKind.island => 'Checkpoint island',
    RiverPlatformKind.log =>
      'Row ${platform.row} ${platform.lane == 0 ? 'left' : 'right'} log',
    RiverPlatformKind.lily =>
      'Row ${platform.row} ${platform.lane == 0 ? 'left' : 'right'} lily pad',
  };

  void _presentRow() {
    windows.clear();
    _rowCue = present('river_row_presented', {'row': nextRow});
    _updateWindows();
  }

  void _updateWindows() {
    for (final platform in rows[nextRow]) {
      final opened = windows[platform];
      final available = inReach(platform) && !blocked(platform);
      if (available && opened == null) {
        windows[platform] = present('river_jump_window', {
          'row': platform.row,
          'lane': platform.lane,
        });
      } else if (!available && opened != null) {
        windows.remove(platform);
        if (activeMs - opened.activeMs >= 350) {
          record(
            'river_window_passed',
            stimulus: opened,
            result: 'missed',
            data: {'row': platform.row, 'lane': platform.lane},
          );
        }
      }
    }
  }

  void tap(RiverPlatform platform) {
    if (jump != null ||
        crossed ||
        recovering ||
        !rows[nextRow].contains(platform)) {
      return;
    }
    final stimulus = windows[platform] ?? _rowCue;
    final data = {'row': platform.row, 'lane': platform.lane};
    if (!inReach(platform)) {
      _pendingMistakes++;
      record(
        'river_premature_jump',
        stimulus: stimulus,
        result: 'incorrect',
        reaction: true,
        data: data,
      );
      feedback = 'Wait for the platform to drift closer.';
      return;
    }
    record('river_jump_chosen', stimulus: stimulus, reaction: true, data: data);
    jump = RiverJump(
      position(turtle),
      position(platform, time + .16),
      platform,
      time,
      stimulus,
    );
    windows.clear();
    feedback = 'Here we go!';
  }

  void _land(RiverJump flight) {
    final platform = flight.platform;
    final actual = position(platform);
    final drifted = (actual - flight.aim).distance > _rules[level - 1].landing;
    final obstacle = blocked(platform);
    jump = null;
    if (obstacle || drifted) {
      _pendingMistakes++;
      splash = flight.aim;
      _recoveryAt = time + .78;
      sparkle(flight.aim, const Color(0xffc7f4ff));
      record(
        'river_unsuccessful_jump',
        stimulus: flight.stimulus,
        result: 'incorrect',
        data: {
          'row': platform.row,
          'lane': platform.lane,
          'reason': obstacle ? 'driftwood' : 'platform_drift',
        },
      );
      feedback = 'A little splash! Back to your safe spot.';
      return;
    }

    turtle = platform;
    if (_rewardedRows.add(platform.row)) score += 5;
    record(
      'river_landed',
      stimulus: flight.stimulus,
      result: 'correct',
      data: {'row': platform.row, 'lane': platform.lane},
    );
    sparkle(actual, const Color(0xffd2ffad));
    if (_pendingMistakes > 0) {
      record(
        'river_recovered_after_mistake',
        data: {'mistakesBeforeLanding': _pendingMistakes, 'row': platform.row},
      );
      _pendingMistakes = 0;
    }
    feedback = 'Safe landing!';
    if (platform.hasStar) {
      platform.hasStar = false;
      score += 10;
      stars++;
      sparkle(actual.translate(0, -15), const Color(0xffffd669));
      record(
        'river_star_collected',
        data: {'row': platform.row, 'stars': stars},
      );
      feedback = 'You collected a star!';
    }
    if (platform.kind == RiverPlatformKind.island) {
      checkpoint = platform;
      record('river_checkpoint_reached', data: {'row': platform.row});
      feedback = 'Checkpoint reached!';
    }
    if (platform.row == destinationRow) {
      crossings++;
      score += 25;
      _crossedAt = time;
      record(
        'river_crossing_completed',
        data: {'crossings': crossings, 'stars': stars},
      );
      feedback = 'You helped the turtle across!';
    } else {
      _presentRow();
    }
  }

  @override
  void update(double seconds) {
    final crossing = _crossedAt;
    if (crossing != null) {
      if (time - crossing >= .65) complete();
      return;
    }
    final recovery = _recoveryAt;
    if (recovery != null) {
      if (time >= recovery) {
        splash = null;
        _recoveryAt = null;
        turtle = checkpoint;
        record('river_returned_to_checkpoint', data: {'row': checkpoint.row});
        feedback = 'Ready for another hop.';
        _presentRow();
      }
      return;
    }
    final flight = jump;
    if (flight != null) {
      if (time - flight.start >= jumpSeconds) _land(flight);
      return;
    }
    _updateWindows();
  }
}
