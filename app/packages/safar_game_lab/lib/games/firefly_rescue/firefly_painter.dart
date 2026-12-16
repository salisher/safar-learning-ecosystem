import 'dart:math';

import 'package:flutter/widgets.dart';

import '../arcade/arcade_art.dart';
import '../arcade/arcade_model.dart';
import 'firefly_model.dart';

class FireflyPainter extends CustomPainter {
  const FireflyPainter(this.model);
  final FireflyModel model;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / arcadeSize.width,
      size.height / arcadeSize.height,
    );
    final light = min(1.0, model.rescued / 18);
    paintSky(canvas, [
      const Color(0xff101433),
      Color.lerp(const Color(0xff274258), const Color(0xff467d67), light)!,
    ]);
    final paint = Paint();
    canvas.drawCircle(
      const Offset(326, 54),
      31,
      paint..color = const Color(0xff99add4),
    );
    canvas.drawCircle(
      const Offset(337, 43),
      27,
      paint..color = const Color(0xff161c3b),
    );
    for (var i = 0; i < 30; i++) {
      final point = Offset((i * 79 + 11) % 400.0, (i * 39 + 12) % 326.0);
      final shimmer = .16 + (sin(i + model.time * 1.8) + 1) * .18;
      canvas.drawCircle(
        point,
        i % 4 == 0 ? 2.1 : 1.1,
        paint
          ..color = Color.lerp(
            const Color(0xffa9bdd8),
            const Color(0xfffce9a7),
            light,
          )!.withValues(alpha: shimmer),
      );
    }

    for (var i = 0; i < 7; i++) {
      final x = 7.0 + i * 66;
      final sway = sin(model.time * .9 + i) * 5;
      final base = 365.0 - i % 3 * 18;
      final top = 92.0 + i % 4 * 24;
      final tree = Path()
        ..moveTo(x - 12, base)
        ..quadraticBezierTo(x - 5, top + 90, x + sway, top)
        ..quadraticBezierTo(x + 7, top + 95, x + 13, base)
        ..close();
      canvas.drawPath(tree, paint..color = const Color(0xff1b3342));
      for (var j = 0; j < 3; j++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x + sway + (j - 1) * 17, top + j % 2 * 15),
            width: 61,
            height: 66,
          ),
          paint
            ..color = Color.lerp(
              const Color(0xff234658),
              const Color(0xff386751),
              light,
            )!,
        );
      }
    }

    final ground = Path()
      ..moveTo(0, 346)
      ..quadraticBezierTo(90, 316, 194, 347)
      ..quadraticBezierTo(287, 371, 400, 335)
      ..lineTo(400, 410)
      ..lineTo(0, 410)
      ..close();
    canvas.drawPath(ground, paint..color = const Color(0xff142e36));
    for (var i = 0; i < 31; i++) {
      final x = (i * 59 % 400).toDouble();
      final y = 353.0 + i * 13 % 52;
      final sway = sin(i + model.time * 1.5) * 5;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x + sway, y - 7), width: 5, height: 17),
        paint
          ..color = Color.lerp(
            const Color(0xff31545c),
            const Color(0xff6cae6c),
            light,
          )!,
      );
      if (i % 3 == 0 && light > .08) {
        canvas.drawCircle(
          Offset(x, y - 12),
          2.5 + light * 2,
          paint..color = const Color(0xffffda74).withValues(alpha: light),
        );
      }
    }

    _lantern(canvas);
    for (final fly in model.flies.where((fly) => !fly.collected)) {
      _fly(canvas, model.position(fly), fly.hue, model.time * 11 + fly.phase);
    }
    for (final flight in model.flights) {
      final t = ((model.time - flight.start) / .62).clamp(0.0, 1.0);
      final p = Offset.lerp(
        flight.from,
        FireflyModel.lantern,
        t,
      )!.translate(0, -sin(pi * t) * 25);
      _fly(canvas, p, flight.hue, model.time * 20);
    }
    paintBursts(canvas, model);
    canvas.restore();
  }

  void _lantern(Canvas canvas) {
    const center = FireflyModel.lantern;
    final hue = model.target.color;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [hue.withValues(alpha: .47), hue.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: center, radius: 80));
    canvas.drawCircle(center, 80, paint);
    paint.shader = null;
    canvas.drawLine(
      const Offset(200, 0),
      const Offset(200, 45),
      paint
        ..color = const Color(0xffa99164)
        ..strokeWidth = 3,
    );
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 58, height: 60),
      const Radius.circular(12),
    );
    canvas.drawRRect(body, paint..color = const Color(0xff76572c));
    canvas.drawRRect(body.deflate(5), paint..color = hue);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(164, 42, 72, 12),
        const Radius.circular(6),
      ),
      paint..color = const Color(0xffd8a752),
    );
    paintLabel(
      canvas,
      model.target.label,
      center.translate(0, -4),
      const Color(0xff1b263b),
      fontSize: 13,
    );
    for (var i = 0; i <= model.target.index; i++) {
      canvas.drawCircle(
        center.translate((i - model.target.index / 2) * 5, 11),
        1.5,
        paint..color = const Color(0xff26344e),
      );
    }
    if (model.accepting) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(171, 114, 58, 5),
          const Radius.circular(3),
        ),
        paint..color = const Color(0xff385465),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(171, 114, 58 * model.timeLeftFraction, 5),
          const Radius.circular(3),
        ),
        paint..color = hue,
      );
    }
  }

  void _fly(Canvas canvas, Offset point, FireflyHue hue, double flutter) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          hue.color.withValues(alpha: .6),
          hue.color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: point, radius: 27));
    canvas.drawCircle(point, 27, paint);
    paint.shader = null;
    final wing = 10 + sin(flutter) * 4;
    for (final side in [-1, 1]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: point.translate(side * 8, -7),
          width: wing,
          height: 15,
        ),
        paint..color = const Color(0xffebfafb).withValues(alpha: .75),
      );
    }
    canvas.drawOval(
      Rect.fromCenter(center: point, width: 17, height: 23),
      paint..color = hue.color,
    );
    canvas.drawCircle(
      point.translate(0, -8),
      5,
      paint..color = const Color(0xff26344e),
    );
    for (var i = 0; i <= hue.index; i++) {
      canvas.drawCircle(
        point.translate((i - hue.index / 2) * 3, 4),
        1.05,
        paint..color = const Color(0xff26344e),
      );
    }
  }

  @override
  bool shouldRepaint(FireflyPainter oldDelegate) => true;
}
