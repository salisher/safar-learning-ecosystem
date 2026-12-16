import 'dart:math';
import 'dart:ui';

import '../../telemetry/game_telemetry.dart';
import '../puzzles/puzzle_model.dart';

class GardenPlant {
  GardenPlant(this.id, this.position, this.nextThirst);
  final int id;
  final Offset position;
  double nextThirst;
  double deadline = 0;
  double growth = 0;
  double growthTarget = 0;
  double waterAt = -10;
  double bloomAt = -10;
  GameStimulus? cue;
  bool get thirsty => cue != null;
}

class GardenEngine extends PuzzleModel {
  GardenEngine(PuzzleMode mode, {Random? random})
    : random = random ?? Random(),
      super('garden_guardian', mode) {
    plants = [
      for (var i = 0; i < 6; i++)
        GardenPlant(
          i,
          Offset(.19 + (i % 3) * .31, .35 + (i ~/ 3) * .32),
          .8 + i * 2.4,
        ),
    ];
  }

  static const dock = Offset(.5, .89);
  static const gardenDuration = 48.0;
  static const wateringSeconds = .28;
  final Random random;
  late final List<GardenPlant> plants;
  double time = 0;
  Offset can = dock;
  Offset _aim = dock;
  bool dragging = false;
  GardenPlant? hovered;
  bool _wateredHere = false;
  double _held = 0;
  double _dragTravel = 0;
  int? _dragStarted;
  int watered = 0, missed = 0, unnecessary = 0;

  @override
  int get tier => 1 + (time / 13).floor().clamp(0, 3);
  @override
  String get status => '$watered thirsty plants watered';
  double? get actionAccuracy =>
      watered + unnecessary == 0 ? null : watered / (watered + unnecessary);
  double get waterProgress => (_held / wateringSeconds).clamp(0.0, 1.0);
  bool get pouring =>
      dragging &&
      hovered != null &&
      (!_wateredHere || time - hovered!.waterAt < .52);

  @override
  void start() {
    super.start();
    feedback = 'Hold the can over a plant with a droplet.';
  }

  bool beginDrag(Offset point) {
    if (complete || (point - can).distance > .17) return false;
    dragging = true;
    _dragStarted = elapsed;
    _dragTravel = 0;
    move(point);
    return true;
  }

  void move(Offset point) {
    if (!dragging || complete) return;
    final next = Offset(point.dx.clamp(.08, .92), point.dy.clamp(.15, .91));
    _dragTravel += (_aim - next).distance;
    _aim = next;
    GardenPlant? closest;
    for (final plant in plants) {
      if ((plant.position - next).distance < .118) {
        closest = plant;
        break;
      }
    }
    if (closest != hovered) {
      hovered = closest;
      _held = 0;
      _wateredHere = false;
    }
  }

  void endDrag() {
    if (!dragging) return;
    final began = _dragStarted;
    if (began != null) {
      event(
        'garden_can_drag',
        action: 'drag_can',
        data: {'distance': _dragTravel, 'durationMs': elapsed - began},
      );
    }
    _dragStarted = null;
    dragging = false;
    hovered = null;
    _wateredHere = false;
    _held = 0;
    _aim = dock;
  }

  @override
  void interruptInput() {
    endDrag();
    can = dock;
  }

  double get thirstWindow => (7.9 - time * .075).clamp(4.2, 7.9);

  void _makeThirsty(GardenPlant plant) {
    plant.deadline = time + thirstWindow;
    plant.cue = stimulus('garden_thirst_presented', {
      'plant': plant.id,
      'windowMs': (thirstWindow * 1000).round(),
    });
  }

  void _resetPlant(GardenPlant plant) {
    plant.cue = null;
    plant.nextThirst =
        time + (10.5 - time * .14).clamp(4.5, 10.5) + random.nextDouble() * 3;
  }

  void _water(GardenPlant plant) {
    _wateredHere = true;
    plant.waterAt = time;
    effect++;
    final target = plant.cue;
    if (target == null) {
      unnecessary++;
      feedback = 'That plant already has enough water.';
      event(
        'garden_unnecessary_watering',
        action: 'water',
        valid: false,
        expected: 'wait_for_droplet',
        error: 'healthy_plant',
        data: {'plant': plant.id},
      );
    } else {
      watered++;
      plant.growthTarget = min(1, plant.growthTarget + .48);
      plant.bloomAt = time;
      feedback = 'Look, it bloomed!';
      event(
        'garden_thirsty_plant_watered',
        target: target,
        decision: true,
        action: 'water',
        valid: true,
        expected: 'water',
        data: {'plant': plant.id},
      );
      _resetPlant(plant);
    }
  }

  @override
  void update(double dt) {
    if (complete) return;
    time += dt;
    can = Offset.lerp(can, _aim, min(1, dt * 16))!;
    for (final plant in plants) {
      final cue = plant.cue;
      if (cue != null && time >= plant.deadline) {
        missed++;
        event(
          'garden_watering_missed',
          target: cue,
          missed: true,
          expected: 'water',
          data: {'plant': plant.id},
        );
        _resetPlant(plant);
      }
      if (time < gardenDuration && !plant.thirsty && time >= plant.nextThirst) {
        _makeThirsty(plant);
      }
      if (plant.growth < plant.growthTarget) {
        plant.growth = min(plant.growthTarget, plant.growth + dt * 1.4);
      }
    }
    final plant = hovered;
    if (!_wateredHere && plant != null && (can - _aim).distance < .11) {
      _held += dt;
      if (_held >= wateringSeconds) _water(plant);
    }
    if (time >= gardenDuration && plants.every((plant) => !plant.thirsty)) {
      interruptInput();
      feedback = 'Garden tended! You watered $watered thirsty plants.';
      finish({
        'watered': watered,
        'missedWatering': missed,
        'unnecessaryWatering': unnecessary,
        'actionAccuracy': actionAccuracy,
      });
    }
  }
}
