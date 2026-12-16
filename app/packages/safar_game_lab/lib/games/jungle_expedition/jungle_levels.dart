import 'dart:collection';

import '../puzzles/grid_cell.dart';
export '../puzzles/grid_cell.dart';

class JungleLevel {
  JungleLevel(this.rows, {this.budget});
  final List<String> rows;
  final int? budget;
  int get width => rows.first.length;
  int get height => rows.length;
  String at(Cell p) => p.x < 0 || p.y < 0 || p.x >= width || p.y >= height
      ? '#'
      : rows[p.y][p.x];
  Cell get start => find('S').single;
  Iterable<Cell> find(String tile) sync* {
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (rows[y][x] == tile) yield Cell(x, y);
      }
    }
  }

  int pickup(Cell cell, int items) =>
      items |
      switch (at(cell)) {
        'K' => 1,
        'O' => 2,
        _ => 0,
      };
  bool goal(Cell cell, int items) =>
      at(cell) == 'T' && (find('O').isEmpty || items & 2 != 0);
  bool passable(Cell cell, int items) => switch (at(cell)) {
    '#' || '~' => false,
    'G' => items & 1 != 0,
    _ => true,
  };

  List<Cell>? shortest(Cell from, int items) {
    final first = (from, items);
    final queue = Queue.of([first]);
    final parent = <(Cell, int), (Cell, int)?>{first: null};
    while (queue.isNotEmpty) {
      final state = queue.removeFirst();
      if (goal(state.$1, state.$2)) {
        final result = <Cell>[];
        for ((Cell, int)? node = state; node != null; node = parent[node]) {
          result.add(node.$1);
        }
        return result.reversed.toList();
      }
      for (final direction in directions) {
        final next = state.$1 + direction;
        if (!passable(next, state.$2) || at(next) == '!') continue;
        final candidate = (next, pickup(next, state.$2));
        if (parent.containsKey(candidate)) continue;
        parent[candidate] = state;
        queue.add(candidate);
      }
    }
    return null;
  }
}

final jungleTrail = [
  JungleLevel([
    'S.#....',
    '..#.##.',
    '....#T.',
    '.##....',
    '...##..',
    '.......',
  ]),
  JungleLevel([
    'S...#..',
    '.#.....',
    '...#.#.',
    '.#...#T',
    '...#...',
    '.......',
  ]),
  JungleLevel([
    'S..~..T',
    '.#.~.##',
    'K..=G..',
    '...~.#.',
    '.!.~.#.',
    '...~...',
  ]),
  JungleLevel([
    'S..~..T',
    '.#.~.##',
    'K..=G..',
    '...~.#.',
    'O!.~...',
    '...~...',
  ], budget: 20),
];
