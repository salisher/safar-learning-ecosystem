import 'dart:math';

import 'package:flutter/widgets.dart';

import '../arcade/arcade_art.dart';

class PuzzleGrid {
  const PuzzleGrid(this.columns, this.rows, {this.inset = 12});
  final int columns, rows;
  final double inset;
  double unit(Size s) =>
      min((s.width - 2 * inset) / columns, (s.height - 2 * inset) / rows);
  Offset origin(Size s) => Offset(
    (s.width - unit(s) * columns) / 2,
    (s.height - unit(s) * rows) / 2,
  );
  Point<int>? hit(Offset p, Size s) {
    final local = (p - origin(s)) / unit(s);
    final x = local.dx.floor(), y = local.dy.floor();
    return x >= 0 && y >= 0 && x < columns && y < rows ? Point(x, y) : null;
  }

  Offset center(Point<int> p, Size s) =>
      origin(s) + Offset(p.x + .5, p.y + .5) * unit(s);
}

void roundBox(Canvas c, Rect bounds, double radius, Color color) {
  c.drawRRect(
    RRect.fromRectAndRadius(bounds, Radius.circular(radius)),
    Paint()..color = color,
  );
}

void confetti(Canvas c, Size s, double time, Color color) {
  for (var i = 0; i < 21; i++) {
    final point = Offset(
      s.width * ((i * 37 % 100) / 100),
      s.height * ((i * 53 / 100 + time * .3) % 1),
    );
    paintStar(
      c,
      point,
      2 + i % 5.0,
      Color.lerp(color, const Color(0xffffed9f), i % 4 / 3)!,
    );
  }
}

void sweepCells(
  Offset from,
  Offset to,
  double unit,
  void Function(Offset) visit,
) {
  final slices = max(1, ((to - from).distance / (unit * .24)).ceil());
  for (var i = 1; i <= slices; i++) {
    visit(Offset.lerp(from, to, i / slices)!);
  }
}
