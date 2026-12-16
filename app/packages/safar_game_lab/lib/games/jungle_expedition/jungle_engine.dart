import '../puzzles/puzzle_model.dart';
import 'jungle_levels.dart';

class JungleEngine extends PuzzleModel {
  JungleEngine(PuzzleMode mode) : super('jungle_expedition', mode) {
    _resetClearing();
  }

  int _clearing = 0;
  int _totalSteps = 0;
  int _totalOptimal = 0;
  int _clearingStarted = 0;
  double? _discoveredAt;
  bool get discovered => _discoveredAt != null;
  JungleLevel get map => jungleTrail[_clearing];

  @override
  int get tier => _clearing + 1;

  void _resetClearing() {
    position = previous = map.start;
    optimal = map.shortest(position, 0)!.length - 1;
    if (map.budget != null && optimal > map.budget!) {
      throw StateError('Jungle movement budget is too short');
    }
    _clearingStarted = elapsed;
    steps = 0;
    items = 0;
    fraction = 1;
    exhausted = false;
    draft.clear();
    route.clear();
    errors.clear();
    _lastRejected = null;
    _discoveredAt = null;
  }

  void retryTrail() {
    if (!exhausted) return;
    event('trail_retried', data: {'clearing': tier, 'steps': steps});
    _resetClearing();
    presentDecision('trail_presented', {'optimalPathLength': optimal});
    feedback = 'Try a shorter trail from here.';
  }

  @override
  void start() {
    super.start();
    presentDecision('trail_presented', {'optimalPathLength': optimal});
  }

  late Cell position, previous;
  late int optimal;
  final draft = <Cell>[];
  final route = <Cell>[];
  final errors = <Cell, int>{};
  double fraction = 1;
  double time = 0;
  int steps = 0, items = 0;
  bool exhausted = false;
  Cell? _lastRejected;

  @override
  String get status =>
      map.budget == null ? '$steps steps' : '${map.budget! - steps} steps left';
  @override
  String get hint => map.find('K').isNotEmpty && items & 1 == 0
      ? 'Look for the key before crossing a gate.'
      : map.find('O').isNotEmpty && items & 2 == 0
      ? 'Collect the explorer badge before opening the chest.'
      : 'Draw along connected trail squares. Use bridges over water.';

  void beginPath(Cell cell) {
    if (route.isNotEmpty ||
        fraction < 1 ||
        complete ||
        exhausted ||
        discovered) {
      return;
    }
    if (cell != position) {
      feedback = 'Start your trail on the explorer.';
      return;
    }
    draft
      ..clear()
      ..add(position);
    _lastRejected = null;
    event('path_started', action: [cell.x, cell.y], decision: true);
  }

  bool obstacle(Cell cell) => map.at(cell) == '!' && (time ~/ 1.3).isEven;

  void extend(Cell cell) {
    if (draft.isEmpty || cell == draft.last) return;
    final delta = cell - draft.last;
    if (delta.x.abs() + delta.y.abs() != 1) return;
    if (draft.length > 1 && cell == draft[draft.length - 2]) {
      draft.removeLast();
      event('path_corrected', action: [cell.x, cell.y]);
      return;
    }
    final simulated = draft.fold(items, (held, tile) => map.pickup(tile, held));
    if (!map.passable(cell, simulated) || obstacle(cell)) {
      if (_lastRejected != cell) _reject(cell, 'blocked_terrain');
      _lastRejected = cell;
      return;
    }
    _lastRejected = null;
    draft.add(cell);
  }

  void _reject(Cell at, String error) {
    final count = errors.update(at, (value) => value + 1, ifAbsent: () => 1);
    feedback = 'That trail is blocked. Try another way.';
    event(
      'path_collision',
      valid: false,
      action: [at.x, at.y],
      error: error,
      data: {'repeatedError': count > 1},
    );
  }

  void cancel() {
    if (draft.isNotEmpty) event('path_corrected', action: 'cancel');
    draft.clear();
  }

  @override
  void interruptInput() => cancel();

  void commit() {
    if (draft.length > 1) {
      event(
        'path_selected',
        action: [
          for (final p in draft) [p.x, p.y],
        ],
        data: {'optimalPathLength': optimal},
      );
      route.addAll(draft.skip(1));
    }
    draft.clear();
  }

  @override
  void update(double dt) {
    time += dt;
    if (complete || exhausted) return;
    final discovery = _discoveredAt;
    if (discovery != null) {
      if (time - discovery >= 1.25) {
        _clearing++;
        _resetClearing();
        presentDecision('trail_presented', {'optimalPathLength': optimal});
        feedback = 'The trail continues!';
      }
      return;
    }
    if (fraction < 1) {
      fraction = (fraction + dt * 5.2).clamp(0.0, 1.0);
      if (fraction < 1) return;
      if (map.goal(position, items)) {
        _discoveredAt = time;
        route.clear();
        _totalOptimal += optimal;
        effect++;
        feedback = 'Treasure found!';
        event(
          'treasure_discovered',
          data: {
            'clearing': tier,
            'optimalPathLength': optimal,
            'actualPathLength': steps,
            'completionMs': elapsed - _clearingStarted,
          },
        );
        if (_clearing == jungleTrail.length - 1) {
          finish({
            'optimalPathLength': _totalOptimal,
            'actualPathLength': _totalSteps,
          });
        }
        return;
      }
    }
    if (map.budget == steps) {
      exhausted = true;
      feedback = 'Out of steps. Try a shorter trail.';
      route.clear();
      event('movement_budget_exhausted', data: {'actualPathLength': steps});
      return;
    }
    if (route.isEmpty) return;
    final next = route.removeAt(0);
    if (obstacle(next)) {
      _reject(next, 'moving_obstacle');
      route.clear();
      return;
    }
    final before = map.shortest(position, items)?.length;
    previous = position;
    position = next;
    items = map.pickup(position, items);
    steps++;
    _totalSteps++;
    fraction = 0;
    final after = map.shortest(position, items)?.length;
    final wrong = before != null && after != null && after >= before;
    event(
      'trail_step',
      action: [position.x, position.y],
      valid: !wrong,
      error: wrong ? 'non_optimal_turn' : null,
      data: {'actualPathLength': steps},
    );
    feedback = switch (map.at(position)) {
      'K' => 'Key collected!',
      'O' => 'Explorer badge collected!',
      _ => '',
    };
  }
}
