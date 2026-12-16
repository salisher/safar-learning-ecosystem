import 'dart:math';

import 'package:flutter/widgets.dart';

import '../arcade/arcade_art.dart';
import '../puzzles/puzzle_art.dart';
import 'penguin_engine.dart';

class PenguinArt extends CustomPainter {
  const PenguinArt(this.game, this.time, {this.preview = false});
  final PenguinEngine game;
  final double time;
  final bool preview;

  @override
  void paint(Canvas c, Size s) {
    final scene = Offset.zero & s;
    final p = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xff335885), Color(0xff759ec0), Color(0xffd8ecf4)],
      ).createShader(scene);
    c.drawRect(scene, p);
    p.shader = null;
    final u = min(s.width, s.height);
    c.drawCircle(
      Offset(s.width * .8, s.height * .15),
      u * .08,
      p..color = const Color(0xfff9e8b9),
    );
    for (var i = 0; i < 4; i++) {
      final x = s.width * (.06 + .28 * i);
      final top = s.height * (.22 + (i % 2) * .14);
      final peak = Path()
        ..moveTo(x - u * .25, s.height * .75)
        ..lineTo(x, top)
        ..lineTo(x + u * .29, s.height * .75)
        ..close();
      c.drawPath(
        peak,
        p..color = i.isEven ? const Color(0xff7698b5) : const Color(0xff89adca),
      );
      c.drawPath(
        Path()
          ..moveTo(x - u * .08, top + u * .15)
          ..lineTo(x, top)
          ..lineTo(x + u * .095, top + u * .17)
          ..lineTo(x, top + u * .13)
          ..close(),
        p..color = const Color(0xffe1eff2),
      );
    }
    c.drawPath(
      Path()
        ..moveTo(0, s.height * .82)
        ..quadraticBezierTo(
          s.width * .24,
          s.height * .70,
          s.width * .56,
          s.height * .84,
        )
        ..quadraticBezierTo(
          s.width * .89,
          s.height * .95,
          s.width,
          s.height * .8,
        )
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close(),
      p..color = const Color(0xffe7f5f8),
    );
    for (var i = 0; i < 54; i++) {
      final x = ((i * 71.0 + sin(i + time * .6) * 18) % s.width);
      final y = ((i * 43.0 + time * (9 + i % 7 * 4)) % s.height);
      c.drawCircle(
        Offset(x, y),
        1 + i % 4 * .45,
        p..color = const Color(0xfff5fdff).withValues(alpha: .42 + i % 4 * .12),
      );
    }

    for (final item in game.falling) {
      _item(
        c,
        Offset(item.x * s.width, item.y * s.height),
        u * .053,
        item.kind,
        time + item.id,
      );
    }
    if (preview) {
      _item(
        c,
        Offset(s.width * .31, s.height * .29),
        u * .105,
        SnowDrop.fish,
        -.5,
      );
      _item(
        c,
        Offset(s.width * .68, s.height * .37),
        u * .071,
        SnowDrop.snowball,
        0,
      );
      _item(
        c,
        Offset(s.width * .79, s.height * .48),
        u * .074,
        SnowDrop.rubbish,
        1,
      );
    }
    final x = game.basketX * s.width;
    final reaction = game.reactionUntil > game.time;
    _penguin(c, Offset(x, s.height * .85), u * (preview ? .23 : .17), reaction);
    for (final burst in game.bursts) {
      final age = ((game.time - burst.born) / .64).clamp(0.0, 1.0);
      final color =
          (burst.good ? const Color(0xffffdd94) : const Color(0xffdff6ff))
              .withValues(alpha: 1 - age);
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4;
        final point =
            Offset(burst.x * s.width, burst.y * s.height) +
            Offset(cos(a), sin(a)) * u * (.017 + age * .11);
        paintStar(c, point, u * (.01 + .008 * (1 - age)), color);
      }
    }
    if (game.complete) confetti(c, s, time, const Color(0xfffbd18a));
  }

  void _penguin(Canvas c, Offset center, double unit, bool reaction) {
    c.save();
    c.translate(
      center.dx,
      center.dy - (reaction && game.happy ? 3 + sin(time * 18) * 3 : 0),
    );
    c.rotate(game.slide * .12);
    final paint = Paint();
    c.drawOval(
      Rect.fromCenter(
        center: Offset(0, unit * .55),
        width: unit * 1.5,
        height: unit * .29,
      ),
      paint..color = const Color(0xffb1d2e5),
    );
    for (final side in [-1, 1]) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(side * unit * .36, unit * .51),
          width: unit * .54,
          height: unit * .22,
        ),
        paint..color = const Color(0xffe6a760),
      );
      c.save();
      c.translate(side * unit * .57, unit * .08);
      c.rotate(side * (reaction ? .95 : .43));
      c.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: unit * .32,
          height: unit * .76,
        ),
        paint..color = const Color(0xff273c56),
      );
      c.restore();
    }
    c.drawOval(
      Rect.fromCenter(
        center: Offset(0, -unit * .18),
        width: unit * 1.29,
        height: unit * 1.48,
      ),
      paint..color = const Color(0xff27364d),
    );
    c.drawOval(
      Rect.fromCenter(
        center: Offset(0, unit * .02),
        width: unit,
        height: unit * 1.02,
      ),
      paint..color = const Color(0xfffdf5e5),
    );
    for (final side in [-1, 1]) {
      final eye = Offset(side * unit * .23, -unit * .37);
      c.drawCircle(
        eye,
        unit * (reaction && !game.happy ? .074 : .057),
        paint..color = const Color(0xff283544),
      );
      c.drawCircle(
        eye.translate(-unit * .017, -unit * .016),
        unit * .017,
        paint..color = const Color(0xfff9fdff),
      );
      c.drawOval(
        Rect.fromCenter(
          center: eye.translate(side * unit * .14, unit * .12),
          width: unit * .16,
          height: unit * .085,
        ),
        paint..color = const Color(0xffedb8b2),
      );
    }
    c.drawPath(
      Path()
        ..moveTo(-unit * .13, -unit * .24)
        ..lineTo(unit * .13, -unit * .24)
        ..quadraticBezierTo(unit * .06, -unit * .07, -unit * .13, -unit * .24),
      paint..color = const Color(0xffefab60),
    );
    roundBox(
      c,
      Rect.fromCenter(
        center: Offset(0, unit * .29),
        width: unit * 1.05,
        height: unit * .38,
      ),
      unit * .10,
      const Color(0xffbd8257),
    );
    for (var i = -2; i <= 2; i++) {
      c.drawLine(
        Offset(i * .18 * unit, unit * .17),
        Offset(i * .15 * unit, unit * .44),
        paint
          ..strokeWidth = unit * .034
          ..color = const Color(0xffe6ad72),
      );
    }
    roundBox(
      c,
      Rect.fromCenter(
        center: Offset(0, unit * .12),
        width: unit * 1.14,
        height: unit * .12,
      ),
      unit * .055,
      const Color(0xffe8b77d),
    );
    c.restore();
  }

  void _item(Canvas c, Offset center, double u, SnowDrop kind, double spin) {
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(sin(spin * 3) * .32);
    final paint = Paint();
    switch (kind) {
      case SnowDrop.fish:
        c.drawPath(
          Path()
            ..moveTo(-u * .42, 0)
            ..lineTo(-u, -u * .43)
            ..lineTo(-u, u * .43)
            ..close(),
          paint..color = const Color(0xffe38d63),
        );
        c.drawOval(
          Rect.fromCenter(
            center: Offset(u * .13, 0),
            width: u * 1.51,
            height: u * .91,
          ),
          paint..color = const Color(0xffffad79),
        );
        c.drawArc(
          Rect.fromCenter(
            center: Offset(u * .04, 0),
            width: u * .52,
            height: u * .63,
          ),
          -1.2,
          2.4,
          false,
          paint
            ..strokeWidth = 2
            ..style = PaintingStyle.stroke
            ..color = const Color(0xffd87858),
        );
        paint.style = PaintingStyle.fill;
        c.drawCircle(
          Offset(u * .55, -u * .09),
          u * .084,
          paint..color = const Color(0xff303a54),
        );
      case SnowDrop.snowball:
        c.drawCircle(
          Offset.zero,
          u * .66,
          paint..color = const Color(0xffedfaff),
        );
        c.drawCircle(
          Offset(-u * .13, -u * .12),
          u * .37,
          paint..color = const Color(0xfffbfeff),
        );
        c.drawCircle(
          Offset(u * .33, u * .27),
          u * .13,
          paint..color = const Color(0xffcadfeb),
        );
      case SnowDrop.rubbish:
        roundBox(
          c,
          Rect.fromCenter(
            center: Offset.zero,
            width: u * .92,
            height: u * 1.23,
          ),
          u * .2,
          const Color(0xff6d6790),
        );
        roundBox(
          c,
          Rect.fromCenter(
            center: Offset(0, -u * .54),
            width: u * .94,
            height: u * .21,
          ),
          u * .09,
          const Color(0xffc5bacd),
        );
        c.drawLine(
          Offset(-u * .21, -u * .1),
          Offset(u * .21, u * .24),
          paint
            ..strokeWidth = u * .13
            ..color = const Color(0xffece0eb),
        );
        c.drawLine(Offset(u * .21, -u * .1), Offset(-u * .21, u * .24), paint);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(PenguinArt oldDelegate) => true;
}
