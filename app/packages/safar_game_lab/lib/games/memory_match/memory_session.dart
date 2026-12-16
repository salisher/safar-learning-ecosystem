import 'dart:math';

enum MemoryFlip { ignored, revealed, matched, mismatch }

class MemorySession {
  MemorySession(this.level, {Random? random})
    : _deck = List.generate(pairCounts[level] * 2, (index) => index ~/ 2)
        ..shuffle(random);

  static const pairCounts = [3, 6, 8];

  final int level;
  final List<int> _deck;
  final _matched = <int>{};
  final _revealed = <int>[];
  int moves = 0;

  int get cardCount => _deck.length;
  int get pairs => _matched.length ~/ 2;
  // A perfect pair earns 20 points; each extra attempt costs two points.
  int get score => max(0, pairs * 20 - (moves - pairs) * 2);
  bool get complete => _matched.length == cardCount;
  int symbolAt(int index) => _deck[index];
  bool isMatched(int index) => _matched.contains(index);
  bool isVisible(int index) => isMatched(index) || _revealed.contains(index);

  MemoryFlip flip(int index) {
    if (_revealed.length == 2 || isVisible(index)) return MemoryFlip.ignored;
    _revealed.add(index);
    if (_revealed.length == 1) return MemoryFlip.revealed;

    moves++;
    if (_deck[_revealed.first] != _deck[index]) return MemoryFlip.mismatch;
    _matched.addAll(_revealed);
    _revealed.clear();
    return MemoryFlip.matched;
  }

  void hideMismatch() {
    if (_revealed.length == 2) _revealed.clear();
  }
}
