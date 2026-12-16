import 'dart:ui';

import '../../telemetry/game_telemetry.dart';
import '../arcade/arcade_model.dart';

enum RailwayStation {
  rose('Rose', Color(0xffe86e7d)),
  sky('Sky', Color(0xff68c4f0)),
  sun('Sun', Color(0xffffc75e)),
  mint('Mint', Color(0xff7acf9a)),
  plum('Plum', Color(0xffc3a0ee)),
  coral('Coral', Color(0xffffa080));

  const RailwayStation(this.label, this.color);
  final String label;
  final Color color;
}

class RailwayTrain {
  RailwayTrain(
    this.id,
    this.lane,
    this.destination,
    this.spawned,
    this.stimulus,
  );
  final int id;
  final int lane;
  final int destination;
  final double spawned;
  final GameStimulus stimulus;
  int? choice;
  int? route;
  bool locked = false;
  double? arrived;
  RailwayStation get station => RailwayStation.values[lane * 2 + destination];
}

class RailwayModel extends ArcadeModel {
  RailwayModel({super.random}) : super('little_railway_master');

  static const _rules = [
    (lanes: 1, waves: 3, duration: 7.6, stagger: 0.0),
    (lanes: 2, waves: 3, duration: 6.7, stagger: .8),
    (lanes: 3, waves: 3, duration: 5.9, stagger: .35),
  ];
  static const lockPoint = .47;
  final trains = <RailwayTrain>[];
  int _wave = 0;
  int _nextLane = 0;
  int _nextId = 0;
  double _waveStarted = 0;
  int _processed = 0;
  int _correct = 0;
  int _wrong = 0;
  int _missed = 0;
  int _wrongSwitches = 0;
  static const _branch = 36.0;

  int get lanes => _rules[level - 1].lanes;
  int get trainCount => lanes * _rules[level - 1].waves;

  double laneY(int lane) => 64 + (lane + .5) * 320 / lanes;
  RailwayStation stationAt(int lane, int branch) =>
      RailwayStation.values[lane * 2 + branch];
  Offset switchPosition(int lane, int branch) =>
      Offset(172, laneY(lane) + (branch == 0 ? -33 : 33));

  Offset trackPosition(int lane, double fraction, int? branch) {
    final curve = ((fraction - lockPoint) / .42).clamp(0.0, 1.0);
    final ease = curve * curve * (3 - 2 * curve);
    final y =
        laneY(lane) +
        (branch == null ? 0 : (branch == 0 ? -_branch : _branch) * ease);
    return Offset(24 + fraction * 332, y);
  }

  double trainProgress(RailwayTrain train) =>
      ((time - train.spawned) / _rules[level - 1].duration).clamp(0.0, 1.0);

  @override
  String get progress => 'Trains $_processed/$trainCount';

  @override
  List<ArcadeAction> get actions => [
    for (final train in trains)
      if (!train.locked)
        for (var branch = 0; branch < 2; branch++) _switchAction(train, branch),
  ];

  ArcadeAction _switchAction(RailwayTrain train, int branch) => ArcadeAction(
    switchPosition(train.lane, branch),
    'Junction ${train.lane + 1}, route to ${stationAt(train.lane, branch).label}',
    () => select(train, branch),
    radius: 24,
  );

  @override
  void setup() {
    _wave = 0;
    _processed = 0;
    _correct = 0;
    _wrong = 0;
    _missed = 0;
    _wrongSwitches = 0;
    feedback = 'Match the train to its station.';
    _beginWave();
    _spawnReadyTrains();
  }

  void _beginWave() {
    _wave++;
    _waveStarted = time;
    _nextLane = 0;
    trains.clear();
  }

  void _spawnReadyTrains() {
    final rule = _rules[level - 1];
    while (_nextLane < lanes &&
        time - _waveStarted >= _nextLane * rule.stagger) {
      final lane = _nextLane++;
      final id = _nextId++;
      final destination = random.nextInt(2);
      final stimulus = present('rail_train_presented', {
        'train': id,
        'junction': lane + 1,
        'station': stationAt(lane, destination).name,
        'simultaneousJunctions': lanes,
        'decisionWindowMs': (rule.duration * lockPoint * 1000).round(),
      });
      trains.add(RailwayTrain(id, lane, destination, time, stimulus));
    }
  }

  void select(RailwayTrain train, int branch) {
    if (train.locked || !trains.contains(train) || train.choice == branch) {
      return;
    }
    train.choice = branch;
    final correct = branch == train.destination;
    if (!correct) _wrongSwitches++;
    record(
      'rail_switch_selected',
      stimulus: train.stimulus,
      reaction: true,
      data: {
        'train': train.id,
        'junction': train.lane + 1,
        'selectedStation': stationAt(train.lane, branch).name,
        'correctSwitch': correct,
      },
    );
    feedback = correct
        ? 'Track set for ${train.station.label} Station.'
        : 'You can still switch to ${train.station.label}.';
  }

  void _lockRoute(RailwayTrain train) {
    train.locked = true;
    train.route = train.choice;
    if (train.route == null) {
      _missed++;
      record(
        'rail_switch_window_missed',
        stimulus: train.stimulus,
        result: 'missed',
        data: {'train': train.id, 'junction': train.lane + 1},
      );
    }
    record(
      'rail_route_locked',
      stimulus: train.stimulus,
      data: {
        'train': train.id,
        'junction': train.lane + 1,
        'route': train.route == null
            ? 'siding'
            : stationAt(train.lane, train.route!).name,
      },
    );
  }

  void _arrive(RailwayTrain train) {
    train.arrived = time;
    _processed++;
    final route = train.route;
    final correct = route == train.destination;
    final String? result;
    if (route == null) {
      result = null;
      feedback = 'The train is waiting safely on the spare track.';
    } else if (correct) {
      _correct++;
      score += 20;
      result = 'correct';
      feedback = 'All aboard at ${train.station.label} Station!';
    } else {
      _wrong++;
      result = 'incorrect';
      feedback = 'The train stopped safely. Try the next one.';
    }
    record(
      'rail_train_arrived',
      stimulus: train.stimulus,
      result: result,
      data: {
        'train': train.id,
        'junction': train.lane + 1,
        'wantedStation': train.station.name,
        'arrival': route == null ? 'siding' : stationAt(train.lane, route).name,
      },
    );
    sparkle(
      trackPosition(train.lane, 1, route),
      correct ? train.station.color : const Color(0xffffeec6),
    );
  }

  @override
  void update(double seconds) {
    _spawnReadyTrains();
    for (final train in trains) {
      final position = trainProgress(train);
      if (!train.locked && position >= lockPoint) _lockRoute(train);
      if (train.arrived == null && position >= 1) _arrive(train);
    }
    if (trains.length != lanes ||
        trains.any(
          (train) => train.arrived == null || time - train.arrived! < .74,
        )) {
      return;
    }
    if (_wave < _rules[level - 1].waves) {
      _beginWave();
      _spawnReadyTrains();
    } else {
      record(
        'rail_level_routing_summary',
        data: {
          'junctions': lanes,
          'correctRoutes': _correct,
          'incorrectRoutes': _wrong,
          'missedTrains': _missed,
          'incorrectSwitches': _wrongSwitches,
          'routingAccuracy': _correct / trainCount,
        },
      );
      feedback = 'Every train made a safe stop.';
      complete();
    }
  }
}
