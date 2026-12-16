import 'dart:math';

import 'package:flutter/widgets.dart';

import '../arcade/arcade_art.dart';
import '../puzzles/puzzle_art.dart';
import 'garden_engine.dart';

class GardenArt extends CustomPainter {
  const GardenArt(this.game, this.time, {this.preview = false});
  final GardenEngine game;
  final double time;
  final bool preview;

  static const _petals = [
    Color(0xfff3a5aa),
    Color(0xffffcf76),
    Color(0xffc7a2ea),
    Color(0xfff5c2a4),
    Color(0xffa9d6fc),
    Color(0xffeeb0d4),
  ];

  @override
  void paint(Canvas c, Size s) {
    final bounds = Offset.zero & s;
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xff276263), Color(0xff79aa80), Color(0xffc5cf8c)],
      ).createShader(bounds);
    c.drawRect(bounds, paint);
    paint.shader = null;
    final u = min(s.width, s.height);
    c.drawCircle(
      Offset(s.width * .77, s.height * .12),
      u * .078,
      paint..color = const Color(0xffffdea0),
    );
    final meadow = Path()
      ..moveTo(0, s.height * .26)
      ..quadraticBezierTo(
        s.width * .26,
        s.height * .12,
        s.width * .55,
        s.height * .30,
      )
      ..quadraticBezierTo(
        s.width * .76,
        s.height * .35,
        s.width,
        s.height * .22,
      )
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(meadow, paint..color = const Color(0xff79a577));
    for (var i = 0; i < 32; i++) {
      final x = (i * 73.0 + 17) % s.width;
      final y = s.height * (.25 + (i * 13 % 73) / 100);
      final sway = sin(time * 1.5 + i) * u * .007;
      c.drawLine(
        Offset(x, y),
        Offset(x + sway, y - u * .024),
        paint
          ..color = const Color(0xffa9cc8b)
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
      if (i % 5 == 0) {
        c.drawCircle(
          Offset(x + sway, y - u * .024),
          u * .006,
          paint..color = const Color(0xffe5e9a0),
        );
      }
    }
    for (var i = 0; i < 3; i++) {
      final x = s.width * (.5 + sin(time * .73 + i * 2.5) * .43);
      final y = s.height * (.16 + i * .22 + cos(time * 1.3 + i) * .040);
      _butterfly(c, Offset(x, y), u * .024, _petals[i], sin(time * 17 + i));
    }
    for (final plant in game.plants) {
      _plant(
        c,
        Offset(plant.position.dx * s.width, plant.position.dy * s.height),
        u * (preview ? .122 : .098),
        plant,
      );
    }
    final hovered = game.hovered;
    final showWater = game.pouring && hovered != null;
    final anchor = Offset(game.can.dx * s.width, game.can.dy * s.height);
    final can = showWater ? anchor.translate(-u * .058, -u * .103) : anchor;
    _can(c, can, u * (preview ? .133 : .098), showWater);
    if (showWater) {
      final plant = Offset(
        hovered.position.dx * s.width,
        hovered.position.dy * s.height,
      );
      for (var i = 0; i < 10; i++) {
        final progress = (time * 3 + i / 10) % 1;
        final from = can.translate(u * .05, -u * .02);
        final pos = Offset.lerp(
          from,
          plant,
          progress,
        )!.translate(0, -sin(progress * pi) * u * .045);
        _drop(c, pos, u * (.007 + i % 3 * .002), const Color(0xffd3f8fe));
      }
    }
    if (game.complete) confetti(c, s, time, const Color(0xffffe6a9));
  }

  void _plant(Canvas c, Offset center, double u, GardenPlant plant) {
    final paint = Paint();
    final thirsty = plant.thirsty || (preview && plant.id == 1);
    final sway = sin(time * 2 + plant.id) * u * (thirsty ? .12 : .2);
    final stem = center.translate(
      sway,
      -u * (thirsty ? .62 : .86 + plant.growth * .28),
    );
    c.drawOval(
      Rect.fromCenter(
        center: center.translate(0, u * .57),
        width: u * 1.88,
        height: u * .35,
      ),
      paint..color = const Color(0xff527b58),
    );
    final pot = Path()
      ..moveTo(center.dx - u * .66, center.dy + u * .12)
      ..lineTo(center.dx + u * .66, center.dy + u * .12)
      ..lineTo(center.dx + u * .44, center.dy + u * .64)
      ..lineTo(center.dx - u * .44, center.dy + u * .64)
      ..close();
    c.drawPath(pot, paint..color = const Color(0xffba7966));
    roundBox(
      c,
      Rect.fromCenter(
        center: center.translate(0, u * .16),
        width: u * 1.48,
        height: u * .21,
      ),
      u * .08,
      const Color(0xffde9b7b),
    );
    final green = thirsty ? const Color(0xff6e814d) : const Color(0xff2a674f);
    c.drawLine(
      center,
      stem,
      paint
        ..color = green
        ..strokeWidth = u * .095,
    );
    for (final side in [-1, 1]) {
      c.save();
      c.translate(center.dx + side * u * .27, center.dy - u * .22);
      c.rotate(side * (thirsty ? .44 : -.47));
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: u * .61, height: u * .23),
        paint..color = green,
      );
      c.restore();
    }
    final bloom = preview && plant.id != 1 ? .85 : plant.growth;
    if (bloom > .05 && !thirsty) {
      for (var i = 0; i < 6; i++) {
        final angle = i * pi / 3;
        c.drawCircle(
          stem + Offset(cos(angle), sin(angle)) * u * .31 * bloom,
          u * .24 * bloom,
          paint..color = _petals[plant.id],
        );
      }
      c.drawCircle(
        stem,
        u * .22 * bloom,
        paint..color = const Color(0xffffe08a),
      );
    } else {
      c.drawOval(
        Rect.fromCenter(center: stem, width: u * .35, height: u * .48),
        paint..color = _petals[plant.id],
      );
    }
    if (thirsty) {
      final badge = center.translate(
        u * .62,
        -u * 1.05 + sin(time * 6 + plant.id) * u * .07,
      );
      c.drawCircle(badge, u * .33, paint..color = const Color(0xff38495d));
      _drop(c, badge, u * .23, const Color(0xffbceef9));
    }
    final age = game.time - plant.bloomAt;
    if (age >= 0 && age < .7) {
      for (var i = 0; i < 6; i++) {
        final angle = i * pi / 3;
        paintStar(
          c,
          stem + Offset(cos(angle), sin(angle)) * u * (.36 + age),
          u * .12,
          const Color(0xffffe6a9).withValues(alpha: 1 - age / .7),
        );
      }
    }
  }

  void _can(Canvas c, Offset center, double u, bool pouring) {
    c.save();
    c.translate(center.dx, center.dy);
    if (pouring) c.rotate(.27);
    final p = Paint()
      ..color = const Color(0xff6c5290)
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * .12;
    c.drawOval(
      Rect.fromCenter(
        center: Offset(-u * .46, -u * .12),
        width: u * .71,
        height: u * .64,
      ),
      p,
    );
    p.style = PaintingStyle.fill;
    c.drawPath(
      Path()
        ..moveTo(u * .2, u * .16)
        ..lineTo(u * .78, -u * .28)
        ..lineTo(u * .92, -u * .14)
        ..lineTo(u * .38, u * .27)
        ..close(),
      p..color = const Color(0xff7e61a4),
    );
    roundBox(
      c,
      Rect.fromCenter(center: Offset.zero, width: u * 1.02, height: u * .73),
      u * .19,
      const Color(0xff9b7dbc),
    );
    roundBox(
      c,
      Rect.fromCenter(
        center: Offset(0, -u * .34),
        width: u * .63,
        height: u * .14,
      ),
      u * .07,
      const Color(0xffc5a9d7),
    );
    paintStar(c, Offset(0, u * .04), u * .19, const Color(0xffffdf98));
    c.restore();
  }

  void _drop(Canvas c, Offset p, double r, Color color) {
    c.drawPath(
      Path()
        ..moveTo(p.dx, p.dy - r)
        ..quadraticBezierTo(p.dx - r * 1.4, p.dy + r * .7, p.dx, p.dy + r)
        ..quadraticBezierTo(p.dx + r * 1.4, p.dy + r * .7, p.dx, p.dy - r)
        ..close(),
      Paint()..color = color,
    );
  }

  void _butterfly(Canvas c, Offset p, double u, Color color, double flap) {
    c.save();
    c.translate(p.dx, p.dy);
    for (final side in [-1, 1]) {
      final spread = .7 + flap.abs() * .5;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(side * u * .67 * spread, -u * .16),
          width: u * 1.4 * spread,
          height: u * 1.36,
        ),
        Paint()..color = color,
      );
      c.drawCircle(
        Offset(side * u * .72 * spread, -u * .18),
        u * .23,
        Paint()..color = const Color(0xfffdf3d5),
      );
    }
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: u * .24, height: u * .91),
      Paint()..color = const Color(0xff51415c),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(GardenArt oldDelegate) => true;
}
