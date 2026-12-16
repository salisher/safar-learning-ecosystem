import 'dart:math';

import 'package:flutter/widgets.dart';

import '../arcade/arcade_art.dart';
import '../arcade/arcade_model.dart';
import 'river_model.dart';

class RiverPainter extends CustomPainter {
  const RiverPainter(this.model);
  final RiverModel model;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / arcadeSize.width,
      size.height / arcadeSize.height,
    );
    paintSky(canvas, const [Color(0xffa4e2c1), Color(0xffe6f2b4)]);
    final stream = Path()
      ..moveTo(0, 82)
      ..quadraticBezierTo(125, 65, 219, 87)
      ..quadraticBezierTo(308, 105, 400, 83)
      ..lineTo(400, 330)
      ..quadraticBezierTo(301, 352, 216, 326)
      ..quadraticBezierTo(132, 305, 0, 333)
      ..close();
    canvas.drawShadow(stream, const Color(0xff398176), 5, false);
    canvas.save();
    canvas.clipPath(stream);
    paintSky(canvas, const [
      Color(0xff338487),
      Color(0xff58b2ba),
      Color(0xff276c88),
    ]);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 44; i++) {
      final x = (i * 71 + model.time * (22 + i % 5 * 7)) % 448 - 24;
      final y = 80.0 + i * 43 % 246;
      final wave = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + 12, y + 4, x + 28 + i % 7, y);
      canvas.drawPath(
        wave,
        paint
          ..color = i % 3 == 0
              ? const Color(0x8de2ffef)
              : const Color(0x6097e2de),
      );
    }
    canvas.restore();
    for (var i = 0; i < 38; i++) {
      final x = (i * 59 + 9) % 400.0;
      final y = i.isEven ? 10.0 + i * 17 % 57 : 347.0 + i * 23 % 58;
      final sway = sin(model.time + i) * 3;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x + sway, y), width: 9, height: 16),
        paint
          ..style = PaintingStyle.fill
          ..color = i % 3 == 0
              ? const Color(0xfffefaac)
              : const Color(0xff74b88c),
      );
    }
    _sign(canvas, const Offset(318, 44), 'Finish');
    _sign(canvas, const Offset(73, 372), 'Start');

    for (final platform in model.rows.expand((row) => row)) {
      if (platform.kind != RiverPlatformKind.bank) _platform(canvas, platform);
    }
    if (model.recovering) {
      final p = model.turtlePosition;
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xffdbfaff);
      canvas.drawOval(Rect.fromCenter(center: p, width: 44, height: 25), paint);
      canvas.drawOval(
        Rect.fromCenter(center: p, width: 61, height: 34),
        paint..color = const Color(0x9fdbfaff),
      );
    } else {
      _turtle(canvas, model.turtlePosition, model.jump != null);
    }
    paintBursts(canvas, model);
    canvas.restore();
  }

  void _sign(Canvas canvas, Offset p, String label) {
    final paint = Paint()
      ..color = const Color(0xff946e49)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(p, p.translate(0, 16), paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: p, width: 63, height: 24),
        const Radius.circular(7),
      ),
      paint..color = const Color(0xfff4d68d),
    );
    paintLabel(canvas, label, p, const Color(0xff3d542f), fontSize: 13);
  }

  void _platform(Canvas canvas, RiverPlatform platform) {
    final p = model.position(platform);
    final paint = Paint()..color = const Color(0x47203a46);
    canvas.drawOval(
      Rect.fromCenter(center: p.translate(0, 8), width: 70, height: 22),
      paint,
    );
    if (model.windows.containsKey(platform)) {
      canvas.drawOval(
        Rect.fromCenter(
          center: p,
          width: 74 + sin(model.time * 5) * 3,
          height: 39,
        ),
        paint
          ..color = const Color(0xffefffb0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      paint.style = PaintingStyle.fill;
    }
    switch (platform.kind) {
      case RiverPlatformKind.log:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: p, width: 64, height: 25),
            const Radius.circular(10),
          ),
          paint..color = const Color(0xff995d3f),
        );
        canvas.drawOval(
          Rect.fromCenter(center: p.translate(-27, 0), width: 13, height: 23),
          paint..color = const Color(0xffdbab70),
        );
        for (final offset in [-6.0, 4.0]) {
          canvas.drawLine(
            p.translate(-15, offset),
            p.translate(24, offset),
            paint
              ..color = const Color(0xffc18356)
              ..strokeWidth = 2,
          );
        }
      case RiverPlatformKind.lily:
        canvas.drawArc(
          Rect.fromCenter(center: p, width: 62, height: 35),
          .34,
          pi * 2 - .7,
          true,
          paint..color = const Color(0xff67bb72),
        );
        for (final dy in [-7.0, 5.0]) {
          canvas.drawLine(
            p.translate(-16, dy),
            p.translate(12, 0),
            paint
              ..color = const Color(0xff447e58)
              ..strokeWidth = 1.5,
          );
        }
      case RiverPlatformKind.island:
        canvas.drawOval(
          Rect.fromCenter(center: p, width: 89, height: 45),
          paint..color = const Color(0xffecce86),
        );
        canvas.drawOval(
          Rect.fromCenter(center: p.translate(0, -4), width: 75, height: 32),
          paint..color = const Color(0xff9bd28d),
        );
        canvas.drawLine(
          p.translate(20, 2),
          p.translate(20, -28),
          paint
            ..color = const Color(0xff655339)
            ..strokeWidth = 2,
        );
        canvas.drawPath(
          Path()
            ..moveTo(p.dx + 20, p.dy - 28)
            ..lineTo(p.dx + 39, p.dy - 21)
            ..lineTo(p.dx + 20, p.dy - 16)
            ..close(),
          paint..color = const Color(0xffffeb8a),
        );
      case RiverPlatformKind.bank:
        break;
    }
    if (model.blocked(platform)) {
      for (var i = 0; i < 3; i++) {
        final drift = p.translate(13 + i * 5, -10 + i * 6.0);
        canvas.drawLine(
          drift.translate(-14, -5),
          drift.translate(11, 4),
          paint
            ..color = const Color(0xff633548)
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round,
        );
      }
      paintLabel(
        canvas,
        '!',
        p.translate(-17, -15),
        const Color(0xffffed96),
        fontSize: 17,
      );
    } else if (platform.hasStar) {
      paintStar(
        canvas,
        p.translate(12, -10 + sin(model.time * 4 + platform.row) * 3),
        11,
        const Color(0xffffd669),
      );
    }
  }

  void _turtle(Canvas canvas, Offset position, bool jumping) {
    canvas.save();
    canvas.translate(position.dx, position.dy - 6);
    if (jumping) canvas.rotate(-.12);
    final paint = Paint();
    final paddle = sin(model.time * (jumping ? 13 : 3)) * 3;
    for (final side in [-1, 1]) {
      for (final end in [-1, 1]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(side * (15 + paddle), end * 9.0),
            width: 13,
            height: 8,
          ),
          paint..color = const Color(0xffa8d779),
        );
      }
    }
    canvas.drawOval(
      const Rect.fromLTWH(-15, -14, 30, 30),
      paint..color = const Color(0xff315f51),
    );
    canvas.drawOval(
      const Rect.fromLTWH(-12, -13, 24, 25),
      paint..color = const Color(0xff58964d),
    );
    canvas.drawOval(
      const Rect.fromLTWH(-7, -9, 14, 15),
      paint..color = const Color(0xff81b860),
    );
    canvas.drawOval(
      const Rect.fromLTWH(-9, -24, 18, 15),
      paint..color = const Color(0xffb9e282),
    );
    for (final x in [-4.0, 4.0]) {
      canvas.drawCircle(
        Offset(x, -18),
        1.55,
        paint..color = const Color(0xff243e46),
      );
      canvas.drawCircle(
        Offset(x * 1.4, -15),
        1.2,
        paint..color = const Color(0xffecb788),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RiverPainter oldDelegate) => true;
}
