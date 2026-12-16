import 'dart:math';

enum SortShape {
  circle('Circle'),
  square('Square'),
  triangle('Triangle'),
  star('Star'),
  heart('Heart'),
  diamond('Diamond');

  const SortShape(this.label);
  final String label;
}

enum SortResult { ignored, correct, incorrect }

class ShapeSession {
  ShapeSession(this.level, {Random? random}) {
    final generator = random ?? Random();
    final shapes = SortShape.values.take(shapeCounts[level]).toList();
    if (level > 0) shapes.shuffle(generator);
    targets = List.unmodifiable(shapes);
    pieces = List.unmodifiable(
      [...shapes, if (level > 0) ...shapes]..shuffle(generator),
    );
  }

  static const shapeCounts = [3, 4, 6];
  final int level;
  late final List<SortShape> targets;
  late final List<SortShape> pieces;
  final _sorted = <int>{};
  int mistakes = 0;

  int get sorted => _sorted.length;
  int get score => sorted * 10;
  bool get complete => sorted == pieces.length;
  bool isSorted(int index) => _sorted.contains(index);

  SortResult place(int index, SortShape target) {
    if (isSorted(index)) return SortResult.ignored;
    if (pieces[index] != target) {
      mistakes++;
      return SortResult.incorrect;
    }
    _sorted.add(index);
    return SortResult.correct;
  }
}
