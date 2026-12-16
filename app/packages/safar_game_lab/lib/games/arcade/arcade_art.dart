import 'dart:math';

import 'package:flutter/painting.dart';

import 'arcade_model.dart';

void paintSky(Canvas canvas, List<Color> colors) {
  final rect = Offset.zero & arcadeSize;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(rect),
  );
}

void paintBursts(Canvas canvas, ArcadeModel model) {
  for (final burst in model.bursts) {
    final age = ((model.time - burst.born) / .65).clamp(0.0, 1.0);
    final paint = Paint()..color = burst.color.withValues(alpha: 1 - age);
    for (var i = 0; i < 8; i++) {
      final angle = i * pi / 4;
      final point =
          burst.position + Offset(cos(angle), sin(angle)) * (6 + age * 33);
      canvas.drawCircle(point, 1 + (1 - age) * 3, paint);
    }
  }
}

void paintStar(Canvas canvas, Offset center, double radius, Color color) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final angle = i * pi / 5 - pi / 2;
    final tip =
        center +
        Offset(cos(angle), sin(angle)) * (i.isEven ? radius : radius * .48);
    if (i == 0) {
      path.moveTo(tip.dx, tip.dy);
    } else {
      path.lineTo(tip.dx, tip.dy);
    }
  }
  canvas.drawPath(path..close(), Paint()..color = color);
}

void paintLabel(
  Canvas canvas,
  String label,
  Offset center,
  Color color, {
  double fontSize = 15,
}) {
  final text = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
  text.dispose();
}
