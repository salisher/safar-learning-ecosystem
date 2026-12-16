import 'dart:math';

import '../../telemetry/game_telemetry.dart';
import '../puzzles/puzzle_model.dart';

enum SnowDrop { fish, snowball, rubbish }

class FallingItem {
  FallingItem(this.id, this.kind, this.x, this.speed, this.cue);
  final int id;
  final SnowDrop kind;
  final double x, speed;
  final GameStimulus cue;
  double y = .055;
  int? firstAlignmentMs;
}

class SnowBurst {
  const SnowBurst(this.x, this.y, this.born, this.good);
  final double x, y, born;
  final bool good;
}

class PenguinEngine extends PuzzleModel {
  PenguinEngine(PuzzleMode mode, {Random? random})
    : random = random ?? Random(),
      super('penguin_picnic', mode);

  static const dropDuration = 43.0;
  static const catchLine = .865;
  static const catchRadius = .094;
  final Random random;
  final falling = <FallingItem>[];
  final bursts = <SnowBurst>[];
  double time = 0, basketX = .5, targetX = .5, slide = 0;
  int catches = 0, misses = 0, wrong = 0;
  double _spawnAt = .55;
  int _spawned = 0;
  int? _dragStarted;
  double _dragFrom = .5, _dragLast = .5, _dragDistance = 0, _direction = 0;
  int _reversals = 0;
  double reactionUntil = 0;
  bool happy = true;

  @override
  int get tier => 1 + (time / 12).floor().clamp(0, 3);
  @override
  String get status => '$catches fish in the basket';
  double get pace => .19 + min(time, dropDuration) * .0045;

  @override
  void start() {
    super.start();
    feedback = 'Drag the penguin to catch fish.';
  }

  void beginDrag(double x) {
    if (complete) return;
    _dragStarted = elapsed;
    _dragFrom = _dragLast = targetX;
    _dragDistance = _direction = 0;
    _reversals = 0;
    move(x);
  }

  void move(double x) {
    if (_dragStarted == null || complete) return;
    final next = x.clamp(.115, .885);
    final delta = next - _dragLast;
    if (delta.abs() >= .004) {
      if (_direction != 0 && delta.sign != _direction) _reversals++;
      _direction = delta.sign;
      _dragDistance += delta.abs();
      _dragLast = next;
    }
    targetX = next;
  }

  void endDrag({bool cancelled = false}) {
    final began = _dragStarted;
    if (began == null) return;
    _dragStarted = null;
    if (cancelled) targetX = basketX;
    event(
      'penguin_drag',
      action: 'horizontal_drag',
      data: {
        'fromX': _dragFrom,
        'toX': targetX,
        'distance': _dragDistance,
        'reversals': _reversals,
        'durationMs': elapsed - began,
        'cancelled': cancelled,
      },
    );
  }

  @override
  void interruptInput() => endDrag(cancelled: true);

  void _spawn() {
    final id = _spawned++;
    final roll = random.nextDouble();
    final kind = id < 2 || roll < .64
        ? SnowDrop.fish
        : roll < .83
        ? SnowDrop.snowball
        : SnowDrop.rubbish;
    final x = .12 + random.nextDouble() * .76;
    final speed = pace * (.91 + random.nextDouble() * .18);
    falling.add(
      FallingItem(
        id,
        kind,
        x,
        speed,
        stimulus('penguin_item_presented', {
          'item': id,
          'kind': kind.name,
          'x': x,
          'speed': speed,
        }),
      ),
    );
  }

  @override
  void update(double dt) {
    if (complete) return;
    time += dt;
    final before = basketX;
    basketX += (targetX - basketX) * min(1, dt * 13);
    slide = dt > 0 ? ((basketX - before) / dt).clamp(-1.0, 1.0) : slide;
    if (time >= _spawnAt && time < dropDuration) {
      _spawn();
      _spawnAt = time + (1.10 - time * .011).clamp(.60, 1.10);
    }
    bursts.removeWhere((burst) => time - burst.born > .64);
    falling.removeWhere((item) {
      final previous = item.y;
      item.y += item.speed * dt;
      final aligned = (basketX - item.x).abs() <= catchRadius;
      if (item.kind == SnowDrop.fish &&
          _dragStarted != null &&
          aligned &&
          (before - item.x).abs() > catchRadius &&
          item.firstAlignmentMs == null) {
        item.firstAlignmentMs = elapsed - item.cue.activeMs;
        event(
          'penguin_aligned_to_fish',
          target: item.cue,
          decision: true,
          action: 'move_basket',
          data: {'item': item.id, 'basketX': basketX},
        );
      }
      if (previous < catchLine && item.y >= catchLine && aligned) {
        _catch(item);
        return true;
      }
      if (item.y > .98) {
        if (item.kind == SnowDrop.fish) {
          misses++;
          event(
            'penguin_fish_missed',
            target: item.cue,
            missed: true,
            expected: 'catch_fish',
            data: {'item': item.id, 'basketX': basketX},
          );
        }
        return true;
      }
      return false;
    });
    if (time >= dropDuration && falling.isEmpty) {
      endDrag(cancelled: true);
      feedback = 'Picnic packed! You caught $catches fish.';
      finish({
        'fishCaught': catches,
        'fishMissed': misses,
        'incorrectCatches': wrong,
      });
    }
  }

  void _catch(FallingItem item) {
    happy = item.kind == SnowDrop.fish;
    reactionUntil = time + .53;
    bursts.add(SnowBurst(item.x, catchLine, time, happy));
    effect++;
    if (happy) {
      catches++;
      feedback = 'Fish for the picnic!';
    } else {
      wrong++;
      feedback = item.kind == SnowDrop.snowball
          ? 'Snowball! Keep an eye out for fish.'
          : 'Oops! Look for a fish.';
    }
    event(
      happy ? 'penguin_fish_caught' : 'penguin_incorrect_catch',
      target: item.cue,
      valid: happy,
      action: 'catch_${item.kind.name}',
      expected: 'catch_fish',
      error: happy ? null : item.kind.name,
      data: {
        'item': item.id,
        'basketX': basketX,
        'fallToCatchMs': elapsed - item.cue.activeMs,
        'firstAlignmentMs': ?item.firstAlignmentMs,
      },
    );
  }
}
