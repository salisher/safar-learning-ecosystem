import 'dart:math';
import 'dart:ui';

import '../../telemetry/game_telemetry.dart';
import '../arcade/arcade_model.dart';

enum FireflyHue {
  gold('Gold', Color(0xffffdd73)),
  mint('Mint', Color(0xff84ffc2)),
  pink('Pink', Color(0xffff94c9)),
  blue('Blue', Color(0xff94c9ff));

  const FireflyHue(this.label, this.color);
  final String label;
  final Color color;
}

class Firefly {
  Firefly(this.id, this.hue, this.anchor, this.phase);
  final int id;
  final FireflyHue hue;
  final Offset anchor;
  final double phase;
  bool collected = false;
}

class FireflyFlight {
  const FireflyFlight(this.from, this.hue, this.start);
  final Offset from;
  final FireflyHue hue;
  final double start;
}

class FireflyModel extends ArcadeModel {
  FireflyModel({super.random}) : super('firefly_rescue') {
    _populate();
  }

  static const lantern = Offset(200, 77);
  static const _rules = [
    (waves: 3, flies: 5, matches: 2, seconds: 8.0, speed: .9),
    (waves: 4, flies: 6, matches: 2, seconds: 6.5, speed: 1.35),
    (waves: 5, flies: 8, matches: 3, seconds: 5.4, speed: 1.85),
  ];

  final flies = <Firefly>[];
  final flights = <FireflyFlight>[];
  FireflyHue target = FireflyHue.gold;
  GameStimulus? _cue;
  int _wave = 0;
  int rescued = 0;
  int _waveCorrect = 0;
  int _waveIncorrect = 0;
  int _waveMissed = 0;
  double _waveEnds = 0;
  double? _nextWaveAt;
  int _id = 0;

  int get totalWaves => _rules[level - 1].waves;
  double get timeLeftFraction =>
      ((_waveEnds - time) / _rules[level - 1].seconds).clamp(0.0, 1.0);
  bool get accepting => _cue != null && _nextWaveAt == null && !levelComplete;

  @override
  String get progress => 'Rescued $rescued';

  Offset position(Firefly fly) {
    final spin = time * _rules[level - 1].speed + fly.phase;
    return fly.anchor + Offset(sin(spin) * 15, cos(spin * 1.15) * 23);
  }

  @override
  List<ArcadeAction> get actions => [
    if (accepting)
      for (final fly in flies)
        if (!fly.collected)
          ArcadeAction(
            position(fly),
            '${fly.hue.label} firefly ${fly.id + 1}',
            () => tap(fly),
          ),
  ];

  @override
  void setup() {
    _wave = 0;
    flights.clear();
    _startWave();
  }

  void _populate() {
    final rules = _rules[level - 1];
    final distractors = FireflyHue.values
        .where((color) => color != target)
        .toList();
    final colors = [
      ...List.filled(rules.matches, target),
      for (var i = rules.matches; i < rules.flies; i++)
        distractors[random.nextInt(level == 1 ? 2 : distractors.length)],
    ]..shuffle(random);
    final slots = List.generate(
      8,
      (i) => Offset(56 + i % 4 * 96, 171 + i ~/ 4 * 104),
    )..shuffle(random);
    flies
      ..clear()
      ..addAll([
        for (var i = 0; i < colors.length; i++)
          Firefly(_id++, colors[i], slots[i], random.nextDouble() * pi * 2),
      ]);
  }

  void _startWave() {
    final options = FireflyHue.values
        .where((color) => color != target)
        .toList();
    target = options[random.nextInt(options.length)];
    _wave++;
    _waveCorrect = 0;
    _waveIncorrect = 0;
    _waveMissed = 0;
    _nextWaveAt = null;
    _populate();
    feedback = 'Lantern colour: ${target.label}';
    _waveEnds = time + _rules[level - 1].seconds;
    _cue = present('lantern_target_presented', {
      'wave': _wave,
      'target': target.name,
      'matchingFireflies': _rules[level - 1].matches,
      'windowMs': (_rules[level - 1].seconds * 1000).round(),
    });
  }

  void tap(Firefly fly) {
    if (!accepting || !flies.contains(fly) || fly.collected) return;
    final correct = fly.hue == target;
    record(
      'firefly_tapped',
      stimulus: _cue,
      result: correct ? 'correct' : 'incorrect',
      reaction: true,
      data: {
        'wave': _wave,
        'target': target.name,
        'selected': fly.hue.name,
        'firefly': fly.id,
      },
    );
    if (!correct) {
      _waveIncorrect++;
      feedback = 'Try a ${target.label.toLowerCase()} firefly.';
      return;
    }
    _waveCorrect++;
    fly.collected = true;
    rescued++;
    score += 10;
    flights.add(FireflyFlight(position(fly), fly.hue, time));
    sparkle(position(fly), fly.hue.color);
    feedback = 'A ${target.label.toLowerCase()} firefly is safe!';
    if (_waveCorrect == _rules[level - 1].matches) _endWave();
  }

  void _endWave() {
    final attempts = _waveCorrect + _waveIncorrect;
    record(
      'lantern_wave_ended',
      stimulus: _cue,
      data: {
        'wave': _wave,
        'target': target.name,
        'correct': _waveCorrect,
        'incorrect': _waveIncorrect,
        'missed': _waveMissed,
        'accuracy': attempts == 0 ? null : _waveCorrect / attempts,
      },
    );
    _nextWaveAt = time + .85;
  }

  @override
  void update(double seconds) {
    flights.removeWhere((flight) => time - flight.start > .62);
    final next = _nextWaveAt;
    if (next != null) {
      if (time >= next) {
        if (_wave == totalWaves) {
          feedback = 'Look how your forest glows!';
          complete();
        } else {
          _startWave();
        }
      }
      return;
    }
    if (time < _waveEnds) return;
    for (final fly in flies.where(
      (fly) => fly.hue == target && !fly.collected,
    )) {
      _waveMissed++;
      record(
        'firefly_flew_away',
        stimulus: _cue,
        result: 'missed',
        data: {'wave': _wave, 'target': target.name, 'firefly': fly.id},
      );
    }
    feedback = 'The lantern will glow again.';
    _endWave();
  }
}
