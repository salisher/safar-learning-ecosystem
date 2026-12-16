import 'dart:math' as math;

import 'package:flutter/widgets.dart';

enum OrchardArt { mango, leaf, basket }

class OrchardIcon extends StatelessWidget {
  const OrchardIcon(this.art, {super.key, this.size = 48});
  final OrchardArt art;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _ObjectPainter(art));
}

class _ObjectPainter extends CustomPainter {
  const _ObjectPainter(this.art);
  final OrchardArt art;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final paint = Paint();
    switch (art) {
      case OrchardArt.mango:
        final body = Path()
          ..moveTo(53, 22)
          ..cubicTo(20, 16, 6, 49, 14, 70)
          ..cubicTo(23, 97, 58, 98, 82, 70)
          ..cubicTo(100, 48, 76, 33, 53, 22)
          ..close();
        canvas.drawPath(
          body,
          paint
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xffffe586), Color(0xffffba39), Color(0xffed8136)],
            ).createShader(const Rect.fromLTWH(12, 20, 76, 70)),
        );
        paint.shader = null;
        canvas.drawPath(
          body,
          paint
            ..color = const Color(0xffb65b29)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        canvas.drawArc(
          const Rect.fromLTWH(22, 31, 43, 43),
          3.45,
          1.05,
          false,
          paint
            ..color = const Color(0xffffecaa)
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          const Offset(54, 25),
          const Offset(59, 12),
          paint
            ..color = const Color(0xff78523a)
            ..strokeWidth = 4,
        );
        canvas.drawPath(
          Path()
            ..moveTo(58, 16)
            ..quadraticBezierTo(65, 0, 88, 9)
            ..quadraticBezierTo(80, 26, 58, 16),
          paint
            ..style = PaintingStyle.fill
            ..color = const Color(0xff397653),
        );
      case OrchardArt.leaf:
        final leaf = Path()
          ..moveTo(15, 77)
          ..cubicTo(12, 34, 48, 20, 88, 19)
          ..cubicTo(89, 57, 61, 84, 15, 77)
          ..close();
        canvas.drawPath(leaf, paint..color = const Color(0xff398965));
        canvas.drawPath(
          Path()
            ..moveTo(15, 77)
            ..quadraticBezierTo(50, 32, 88, 19)
            ..cubicTo(48, 20, 12, 34, 15, 77),
          paint..color = const Color(0xff6bb583),
        );
        canvas.drawPath(
          Path()
            ..moveTo(10, 85)
            ..quadraticBezierTo(42, 53, 72, 32),
          paint
            ..color = const Color(0xffd6ebad)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      case OrchardArt.basket:
        canvas.drawOval(
          const Rect.fromLTWH(4, 77, 92, 12),
          paint..color = const Color(0x30634b38),
        );
        final body = Path()
          ..moveTo(8, 36)
          ..lineTo(18, 73)
          ..quadraticBezierTo(20, 82, 29, 83)
          ..lineTo(71, 83)
          ..quadraticBezierTo(81, 82, 83, 73)
          ..lineTo(92, 36)
          ..close();
        canvas.drawPath(body, paint..color = const Color(0xffcd8c53));
        canvas.save();
        canvas.clipPath(body);
        for (var x = 14.0; x <= 90; x += 13) {
          canvas.drawLine(
            Offset(x, 35),
            Offset(x + (50 - x) * .28, 86),
            paint
              ..color = const Color(0xffa96339)
              ..strokeWidth = 3,
          );
        }
        for (var y = 51.0; y < 83; y += 11) {
          canvas.drawLine(
            Offset(8, y),
            Offset(92, y),
            paint
              ..color = const Color(0xffedb578)
              ..strokeWidth = 3,
          );
        }
        canvas.restore();
        canvas.drawOval(
          const Rect.fromLTWH(7, 26, 86, 22),
          paint..color = const Color(0xff90512f),
        );
        canvas.drawOval(
          const Rect.fromLTWH(7, 26, 86, 22),
          paint
            ..color = const Color(0xffedba7c)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5,
        );
    }
  }

  @override
  bool shouldRepaint(_ObjectPainter oldDelegate) => art != oldDelegate.art;
}

class OrchardBackdrop extends StatelessWidget {
  const OrchardBackdrop({super.key});

  @override
  Widget build(BuildContext context) => const RepaintBoundary(
    child: CustomPaint(painter: _OrchardPainter(), child: SizedBox.expand()),
  );
}

class _OrchardPainter extends CustomPainter {
  const _OrchardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final w = size.width;
    final h = size.height;
    final unit = math.min(w, h);
    canvas.drawRect(
      Offset.zero & size,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffa9dced), Color(0xffe8f7ed)],
        ).createShader(Offset.zero & size),
    );
    paint.shader = null;
    canvas.drawCircle(
      Offset(w * .78, h * .20),
      unit * .075,
      paint..color = const Color(0xffffe8a4),
    );
    for (final cloud in [Offset(w * .22, h * .21), Offset(w * .59, h * .29)]) {
      paint.color = const Color(0xbffffefa);
      canvas.drawOval(
        Rect.fromCenter(center: cloud, width: unit * .24, height: unit * .055),
        paint,
      );
      canvas.drawCircle(
        cloud.translate(-unit * .025, -unit * .017),
        unit * .035,
        paint,
      );
      canvas.drawCircle(
        cloud.translate(unit * .026, -unit * .011),
        unit * .028,
        paint,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .57)
        ..quadraticBezierTo(w * .23, h * .37, w * .50, h * .56)
        ..quadraticBezierTo(w * .77, h * .37, w, h * .53)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      paint..color = const Color(0xffaed4ad),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .68)
        ..cubicTo(w * .38, h * .53, w * .54, h * .72, w, h * .61)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      paint..color = const Color(0xffc7dda2),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * .52, h * .65)
        ..cubicTo(w * .71, h * .75, w * .19, h * .81, w * .31, h)
        ..lineTo(w * .70, h)
        ..cubicTo(w * .47, h * .83, w * .82, h * .74, w * .55, h * .65)
        ..close(),
      paint..color = const Color(0xffe0d3a0),
    );
    for (final tree in [
      (x: .17, y: .69, scale: .78),
      (x: .80, y: .72, scale: .84),
      (x: .03, y: .84, scale: 1.22),
      (x: .99, y: .88, scale: 1.12),
    ]) {
      _tree(canvas, Offset(w * tree.x, h * tree.y), unit * tree.scale);
    }
    final random = math.Random(51);
    for (var i = 0; i < 58; i++) {
      final x = random.nextDouble() * w;
      final y = h * (.72 + random.nextDouble() * .27);
      if (x > w * .33 && x < w * .65) continue;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + 3, y - 5),
        paint
          ..color = const Color(0xff90b97b)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
      if (i % 5 == 0) {
        canvas.drawCircle(
          Offset(x + 3, y - 6),
          2.5,
          paint..color = const Color(0xffffebae),
        );
      }
    }
  }

  void _tree(Canvas canvas, Offset base, double scale) {
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.scale(scale / 300);
    final paint = Paint();
    canvas.drawOval(
      const Rect.fromLTWH(-53, -12, 106, 23),
      paint..color = const Color(0x25716e4d),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-14, 0)
        ..quadraticBezierTo(-2, -32, -13, -80)
        ..lineTo(-38, -109)
        ..lineTo(-30, -115)
        ..lineTo(0, -89)
        ..lineTo(23, -121)
        ..lineTo(31, -114)
        ..lineTo(11, -75)
        ..quadraticBezierTo(8, -27, 18, 0)
        ..close(),
      paint..color = const Color(0xff997251),
    );
    for (final lobe in [
      (x: -41.0, y: -111.0, r: 33.0),
      (x: 37.0, y: -108.0, r: 32.0),
      (x: -17.0, y: -138.0, r: 38.0),
      (x: 23.0, y: -137.0, r: 35.0),
      (x: -1.0, y: -110.0, r: 45.0),
    ]) {
      final center = Offset(lobe.x, lobe.y);
      canvas.drawCircle(center, lobe.r, paint..color = const Color(0xff78b68c));
      canvas.drawCircle(
        center.translate(-2, -7),
        lobe.r * .86,
        paint..color = const Color(0xff91c99b),
      );
    }
    for (final fruit in [
      const Offset(-44, -112),
      const Offset(12, -91),
      const Offset(37, -127),
    ]) {
      canvas.drawOval(
        Rect.fromCenter(center: fruit, width: 8, height: 11),
        paint..color = const Color(0xfff9cd6f),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrchardPainter oldDelegate) => false;
}
