import 'dart:math';

import 'package:flutter/widgets.dart';

import '../arcade/arcade_art.dart';
import '../puzzles/puzzle_art.dart';
import 'potion_engine.dart';
import 'potion_levels.dart';

const ingredientColors = [
  Color(0xff95d8a2),
  Color(0xfff3a2b5),
  Color(0xffa2d8fb),
  Color(0xffffce81),
  Color(0xffbca8fb),
  Color(0xffeff1a1),
];

class IngredientArt extends CustomPainter {
  const IngredientArt(this.ingredient);
  final Ingredient ingredient;
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    final radius = min(s.width, s.height) * .32;
    final tone = ingredientColors[ingredient.index];
    final paint = Paint()..color = tone;
    switch (ingredient) {
      case Ingredient.leaf:
        c.save();
        c.translate(center.dx, center.dy);
        c.rotate(.53);
        c.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: radius * 1.1,
            height: radius * 2,
          ),
          paint,
        );
        c.drawLine(
          Offset(0, radius * .8),
          Offset(0, -radius * .5),
          paint
            ..color = const Color(0xff4e8965)
            ..strokeWidth = 2,
        );
        c.restore();
      case Ingredient.berry:
        for (final (x, y) in [(-.5, -.18), (.45, -.18), (0.0, .55)]) {
          c.drawCircle(
            center.translate(x * radius, y * radius),
            radius * .54,
            paint,
          );
        }
        c.drawCircle(
          center.translate(-radius * .52, -radius * .3),
          radius * .13,
          paint..color = const Color(0xffffe2e9),
        );
      case Ingredient.crystal:
        c.drawPath(
          Path()
            ..moveTo(center.dx, center.dy - radius)
            ..lineTo(center.dx + radius * .69, center.dy - radius * .22)
            ..lineTo(center.dx + radius * .4, center.dy + radius)
            ..lineTo(center.dx - radius * .48, center.dy + radius * .76)
            ..lineTo(center.dx - radius * .7, center.dy - radius * .28)
            ..close(),
          paint,
        );
        c.drawLine(
          center.translate(0, -radius * .8),
          center.translate(0, radius * .7),
          paint
            ..color = const Color(0xffe3f5fe)
            ..strokeWidth = 2,
        );
      case Ingredient.petal:
        for (var i = 0; i < 5; i++) {
          c.drawCircle(
            center + Offset(cos(i * pi * .4), sin(i * pi * .4)) * radius * .56,
            radius * .46,
            paint,
          );
        }
        c.drawCircle(
          center,
          radius * .31,
          paint..color = const Color(0xffbf7444),
        );
      case Ingredient.drop:
        c.drawPath(
          Path()
            ..moveTo(center.dx, center.dy - radius)
            ..cubicTo(
              center.dx - radius * 1.8,
              center.dy + radius * .7,
              center.dx - radius * .4,
              center.dy + radius * 1.3,
              center.dx,
              center.dy + radius,
            )
            ..cubicTo(
              center.dx + radius,
              center.dy + radius,
              center.dx + radius * .85,
              center.dy,
              center.dx,
              center.dy - radius,
            )
            ..close(),
          paint,
        );
      case Ingredient.seed:
        paintStar(c, center, radius, tone);
    }
  }

  @override
  bool shouldRepaint(IngredientArt oldDelegate) =>
      ingredient != oldDelegate.ingredient;
}

class CauldronArt extends CustomPainter {
  const CauldronArt(this.game, this.time);
  final PotionEngine game;
  final double time;

  @override
  void paint(Canvas c, Size s) {
    final p = s.center(Offset.zero), u = min(s.width, s.height);
    final area = Offset.zero & s;
    final paint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xff624275), Color(0xff271d43)],
        radius: .8,
      ).createShader(area);
    c.drawRect(area, paint);
    paint.shader = null;
    for (var i = 0; i < 17; i++) {
      final point = Offset(
        (i * 57.0) % s.width,
        (i * 43.0 - time * (i % 3 + 2) * 4) % s.height,
      );
      paintStar(
        c,
        point,
        1.5 + i % 3,
        const Color(0xffcdb0e9).withValues(alpha: .25 + sin(time + i) * .17),
      );
    }
    for (final side in [-1, 1]) {
      c.drawOval(
        Rect.fromCenter(
          center: p.translate(side * u * .3, u * .06),
          width: u * .16,
          height: u * .14,
        ),
        paint..color = const Color(0xff9586a9),
      );
      c.drawOval(
        Rect.fromCenter(
          center: p.translate(side * u * .15, u * .3),
          width: u * .1,
          height: u * .18,
        ),
        paint..color = const Color(0xff242039),
      );
    }
    c.drawOval(
      Rect.fromCenter(
        center: p.translate(0, u * .12),
        width: u * .62,
        height: u * .53,
      ),
      paint..color = const Color(0xff39354d),
    );
    final liquid = game.added.isEmpty
        ? const Color(0xff9d89cf)
        : game.added
              .map((item) => ingredientColors[item.index])
              .reduce((a, b) => Color.lerp(a, b, .45)!);
    c.drawOval(
      Rect.fromCenter(
        center: p.translate(0, -u * .04),
        width: u * .66,
        height: u * .28,
      ),
      paint..color = const Color(0xffa68eb5),
    );
    c.drawOval(
      Rect.fromCenter(
        center: p.translate(0, -u * .04),
        width: u * .57,
        height: u * .21,
      ),
      paint..color = liquid,
    );
    for (var i = 0; i < 12; i++) {
      final rise = (time * (.54 + i % 3 * .13) + i * .21) % 1;
      final point = p.translate(
        (i % 7 - 3) * u * .066 + sin(time * 2 + i) * u * .014,
        -u * (.05 + rise * .46),
      );
      c.drawCircle(
        point,
        (1 - rise) * u * .035 + 2,
        paint..color = liquid.withValues(alpha: (1 - rise) * .58),
      );
    }
    if (game.phase == PotionPhase.stirring && !game.celebrating) {
      c.drawArc(
        Rect.fromCircle(center: p, radius: u * .33),
        -pi / 2,
        pi * 2 * game.gestureProgress,
        false,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xffffdc9c),
      );
      paint.style = PaintingStyle.fill;
      final t = time * 3 + game.gestureProgress * 2 * pi;
      c.drawLine(
        p.translate(cos(t) * u * .16, sin(t) * u * .065),
        p.translate(cos(t) * u * .25, -u * .33 + sin(t) * u * .07),
        paint
          ..strokeWidth = u * .031
          ..color = const Color(0xffe0b080),
      );
    }
    if (game.celebrating) {
      final owl = p.translate(0, -u * .26 + sin(time * 11) * u * .07);
      for (final side in [-1, 1]) {
        c.drawOval(
          Rect.fromCenter(
            center: owl.translate(side * u * .19, sin(time * 15) * u * .06),
            width: u * .2,
            height: u * .12,
          ),
          paint..color = const Color(0xfff1a5bd),
        );
      }
      c.drawOval(
        Rect.fromCenter(center: owl, width: u * .32, height: u * .32),
        paint..color = const Color(0xfff7c587),
      );
      for (final side in [-1, 1]) {
        final eye = owl.translate(side * u * .067, -u * .02);
        c.drawCircle(eye, u * .061, paint..color = const Color(0xfffff3d6));
        c.drawCircle(eye, u * .026, paint..color = const Color(0xff35264b));
      }
      paintStar(
        c,
        owl.translate(0, u * .05),
        u * .037,
        const Color(0xffbc6d56),
      );
      confetti(c, s, time, liquid);
    }
  }

  @override
  bool shouldRepaint(CauldronArt oldDelegate) => true;
}
