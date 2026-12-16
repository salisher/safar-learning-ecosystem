import 'dart:math';

import 'package:flutter/widgets.dart';

import '../arcade/arcade_art.dart';
import '../arcade/arcade_model.dart';
import 'railway_model.dart';

class RailwayPainter extends CustomPainter {
  const RailwayPainter(this.model);
  final RailwayModel model;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / arcadeSize.width,
      size.height / arcadeSize.height,
    );
    paintSky(canvas, const [Color(0xffefdcaf), Color(0xffc9daa0)]);
    final paint = Paint();
    for (var i = 0; i < 33; i++) {
      final x = (i * 79 + 29) % 400.0;
      final y = (i * 67 + 21) % 410.0;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 28, height: 13),
        paint..color = const Color(0x55a8bc7e),
      );
      if (y < 85 || y > 365 || x < 29) {
        final sway = sin(i + model.time * 1.1) * 2;
        canvas.drawLine(
          Offset(x, y),
          Offset(x + sway, y - 12),
          paint
            ..color = const Color(0xff9a794c)
            ..strokeWidth = 3,
        );
        canvas.drawCircle(
          Offset(x + sway, y - 14),
          7,
          paint..color = const Color(0xff83aa68),
        );
      }
    }
    _yardSign(canvas);
    for (var lane = 0; lane < model.lanes; lane++) {
      final train = model.trains
          .where((train) => train.lane == lane)
          .firstOrNull;
      _rails(canvas, lane, null);
      _rails(canvas, lane, 0);
      _rails(canvas, lane, 1);
      final chosen = train?.locked == true ? train?.route : train?.choice;
      if (chosen != null) _highlight(canvas, lane, chosen);
      for (var branch = 0; branch < 2; branch++) {
        final station = model.stationAt(lane, branch);
        final arrived =
            train != null && train.arrived != null && train.route == branch;
        _station(
          canvas,
          model.trackPosition(lane, 1, branch),
          station,
          arrived,
        );
        _switch(canvas, lane, branch, train);
      }
      final siding = model.trackPosition(lane, 1, null);
      paintLabel(
        canvas,
        'Spare',
        siding.translate(16, -10),
        const Color(0xff494339),
        fontSize: 9,
      );
      if (train != null) {
        _movingTrain(canvas, train);
      } else if (model.time == 0) {
        _engine(
          canvas,
          model.trackPosition(lane, .21, null),
          model.stationAt(lane, 0),
          0,
        );
      }
    }
    paintBursts(canvas, model);
    canvas.restore();
  }

  void _yardSign(Canvas canvas) {
    final paint = Paint()
      ..color = const Color(0xff71553d)
      ..strokeWidth = 4;
    canvas.drawLine(const Offset(146, 44), const Offset(146, 57), paint);
    canvas.drawLine(const Offset(254, 44), const Offset(254, 57), paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(130, 17, 140, 32),
        const Radius.circular(8),
      ),
      paint..color = const Color(0xff81543c),
    );
    paintLabel(
      canvas,
      'SAFAR RAILWAY',
      const Offset(200, 33),
      const Color(0xfffff0bb),
      fontSize: 13,
    );
  }

  void _rails(Canvas canvas, int lane, int? branch) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    final start = branch == null ? 0 : 17;
    for (var i = start; i <= 35; i++) {
      final p = model.trackPosition(lane, i / 35, branch);
      canvas.drawLine(
        p.translate(0, -8),
        p.translate(0, 8),
        paint
          ..color = const Color(0xff9f7856)
          ..strokeWidth = 3.3,
      );
    }
    for (final dy in [-4.0, 4.0]) {
      final path = Path();
      for (var i = start; i <= 35; i++) {
        final p = model.trackPosition(lane, i / 35, branch);
        if (i == start) {
          path.moveTo(p.dx, p.dy + dy);
        } else {
          path.lineTo(p.dx, p.dy + dy);
        }
      }
      canvas.drawPath(
        path,
        paint
          ..style = PaintingStyle.stroke
          ..color = const Color(0xff565553)
          ..strokeWidth = 1.8,
      );
    }
  }

  void _highlight(Canvas canvas, int lane, int branch) {
    final path = Path();
    for (var i = 17; i <= 35; i++) {
      final p = model.trackPosition(lane, i / 35, branch);
      if (i == 17) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = model.stationAt(lane, branch).color,
    );
  }

  void _switch(Canvas canvas, int lane, int branch, RailwayTrain? train) {
    final point = model.switchPosition(lane, branch);
    final station = model.stationAt(lane, branch);
    final available = train != null && !train.locked;
    final selected = train?.choice == branch;
    final paint = Paint()
      ..color = const Color(0xff7e674f)
      ..strokeWidth = 2;
    final junction = model.trackPosition(lane, RailwayModel.lockPoint, null);
    canvas.drawLine(point, junction, paint);
    canvas.drawCircle(
      point,
      selected ? 19 : 16,
      paint..color = const Color(0xff45465a),
    );
    canvas.drawCircle(
      point,
      selected ? 16 : 13,
      paint
        ..color = available || selected
            ? station.color
            : Color.lerp(station.color, const Color(0xffc2bba7), .55)!,
    );
    _symbol(canvas, point, station, 7, const Color(0xff303545));
    if (selected) {
      canvas.drawCircle(
        point,
        21,
        paint
          ..color = const Color(0xfffffcdf)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  void _station(
    Canvas canvas,
    Offset point,
    RailwayStation station,
    bool arrived,
  ) {
    final p = point.translate(2, 0);
    final paint = Paint();
    if (arrived) {
      canvas.drawCircle(
        p,
        31 + 3 * sin(model.time * 12),
        paint..color = station.color.withValues(alpha: .43),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: p.translate(0, -7), width: 51, height: 30),
        const Radius.circular(6),
      ),
      paint..color = const Color(0xfff8edd4),
    );
    final roof = Path()
      ..moveTo(p.dx - 30, p.dy - 16)
      ..lineTo(p.dx, p.dy - 30)
      ..lineTo(p.dx + 30, p.dy - 16)
      ..close();
    canvas.drawPath(roof, paint..color = station.color);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: p.translate(0, -6), width: 46, height: 14),
        const Radius.circular(4),
      ),
      paint..color = const Color(0xff424450),
    );
    paintLabel(
      canvas,
      station.label,
      p.translate(0, -6),
      const Color(0xfffff5de),
      fontSize: 10,
    );
    _symbol(canvas, p.translate(0, -21), station, 4.5, const Color(0xff303545));
  }

  void _movingTrain(Canvas canvas, RailwayTrain train) {
    final t = model.trainProgress(train);
    final position = model.trackPosition(train.lane, t, train.route);
    final ahead = model.trackPosition(
      train.lane,
      min(1, t + .015),
      train.route,
    );
    final angle = t >= 1
        ? 0.0
        : atan2(ahead.dy - position.dy, ahead.dx - position.dx);
    _engine(canvas, position, train.station, angle);
    final paint = Paint();
    for (var i = 0; i < 3; i++) {
      final phase = (model.time * 1.5 + i / 3) % 1;
      canvas.drawCircle(
        position.translate(10 - phase * 22, -21 - phase * 14),
        2 + phase * 5,
        paint
          ..color = const Color(0xfffff7df).withValues(alpha: (1 - phase) * .8),
      );
    }
  }

  void _engine(
    Canvas canvas,
    Offset position,
    RailwayStation station,
    double angle,
  ) {
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.rotate(angle);
    final paint = Paint();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-28, -9, 52, 13),
        const Radius.circular(4),
      ),
      paint..color = const Color(0xff4c4650),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-19, -21, 35, 18),
        const Radius.circular(6),
      ),
      paint..color = station.color,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-24, -24, 17, 20),
        const Radius.circular(4),
      ),
      paint..color = station.color,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(6, -28, 7, 13),
        const Radius.circular(2),
      ),
      paint..color = const Color(0xff464553),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-22, -21, 11, 9),
        const Radius.circular(2),
      ),
      paint..color = const Color(0xfff8f0d6),
    );
    for (final x in [-18.0, -4.0, 13.0]) {
      canvas.drawCircle(
        Offset(x, 3),
        5.5,
        paint..color = const Color(0xff343541),
      );
      canvas.drawCircle(
        Offset(x, 3),
        2.5,
        paint..color = const Color(0xffd5c098),
      );
    }
    _symbol(
      canvas,
      const Offset(2, -12),
      station,
      5.5,
      const Color(0xff333545),
    );
    canvas.restore();
  }

  void _symbol(
    Canvas canvas,
    Offset p,
    RailwayStation station,
    double radius,
    Color color,
  ) {
    final paint = Paint()..color = color;
    switch (station) {
      case RailwayStation.rose:
        canvas.drawCircle(p, radius * .7, paint);
      case RailwayStation.sky:
        canvas.drawRect(
          Rect.fromCenter(center: p, width: radius * 1.3, height: radius * 1.3),
          paint,
        );
      case RailwayStation.sun:
        paintStar(canvas, p, radius, color);
      case RailwayStation.mint:
        canvas.drawPath(
          Path()
            ..moveTo(p.dx, p.dy - radius)
            ..lineTo(p.dx + radius, p.dy + radius * .7)
            ..lineTo(p.dx - radius, p.dy + radius * .7)
            ..close(),
          paint,
        );
      case RailwayStation.plum:
        canvas.drawPath(
          Path()
            ..moveTo(p.dx, p.dy - radius)
            ..lineTo(p.dx + radius, p.dy)
            ..lineTo(p.dx, p.dy + radius)
            ..lineTo(p.dx - radius, p.dy)
            ..close(),
          paint,
        );
      case RailwayStation.coral:
        canvas.drawRect(
          Rect.fromCenter(center: p, width: radius * 1.7, height: radius * .5),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(center: p, width: radius * .5, height: radius * 1.7),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(RailwayPainter oldDelegate) => true;
}
