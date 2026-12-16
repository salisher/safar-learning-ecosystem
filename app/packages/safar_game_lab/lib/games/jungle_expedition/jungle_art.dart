import 'dart:math';

import 'package:flutter/widgets.dart';

import '../arcade/arcade_art.dart';
import '../puzzles/puzzle_art.dart';
import 'jungle_engine.dart';

class JungleArt extends CustomPainter {
  const JungleArt(this.model, this.time);
  final JungleEngine model;
  final double time;

  @override
  void paint(Canvas c, Size s) {
    final board = PuzzleGrid(model.map.width, model.map.height);
    final u = board.unit(s), o = board.origin(s);
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xff153a2b));
    c.save();
    c.translate(o.dx, o.dy);
    final brush = Paint();
    for (var y = 0; y < model.map.height; y++) {
      for (var x = 0; x < model.map.width; x++) {
        final p = Point(x, y);
        final tile = model.map.at(p);
        final r = Rect.fromLTWH(x * u, y * u, u, u);
        c.drawRect(
          r,
          brush
            ..color = (x + y).isEven
                ? const Color(0xffb2bf78)
                : const Color(0xffa4b46d),
        );
        c.drawOval(
          Rect.fromCenter(
            center: r.center.translate(-u * .27, u * .29),
            width: u * .14,
            height: u * .06,
          ),
          brush..color = const Color(0xff7a975b),
        );
        if (tile == '~' || tile == '=') {
          c.drawRect(r, brush..color = const Color(0xff41888b));
          for (var i = 0; i < 3; i++) {
            final dy = (time * .6 + i / 3) % 1;
            c.drawLine(
              r.topLeft + Offset(u * .14, dy * u),
              r.topLeft + Offset(u * .75, dy * u),
              brush
                ..color = const Color(0xff87bfb0)
                ..strokeWidth = 2,
            );
          }
        }
        final center = r.center;
        switch (tile) {
          case '#':
            if ((x + y).isEven) {
              c.drawOval(
                Rect.fromCenter(
                  center: center,
                  width: u * .85,
                  height: u * .67,
                ),
                brush..color = const Color(0xff7b8275),
              );
              c.drawOval(
                Rect.fromCenter(
                  center: center.translate(-u * .07, -u * .11),
                  width: u * .64,
                  height: u * .45,
                ),
                brush..color = const Color(0xffadb2a1),
              );
            } else {
              final sway = sin(time * 1.5 + x) * u * .05;
              roundBox(
                c,
                Rect.fromCenter(
                  center: center.translate(0, u * .2),
                  width: u * .2,
                  height: u * .55,
                ),
                u * .08,
                const Color(0xff714732),
              );
              for (var i = 0; i < 3; i++) {
                c.drawCircle(
                  center.translate(
                    (i - 1) * u * .19 + sway,
                    -u * (.12 + (i % 2) * .15),
                  ),
                  u * .26,
                  brush
                    ..color = i == 1
                        ? const Color(0xff408255)
                        : const Color(0xff266846),
                );
              }
            }
          case '=':
            for (var i = 0; i < 5; i++) {
              roundBox(
                c,
                Rect.fromLTWH(
                  r.left + i * u / 5,
                  r.top + u * .19,
                  u * .18,
                  u * .62,
                ),
                2,
                const Color(0xffc49a62),
              );
            }
          case 'G':
            for (final side in [-1, 1]) {
              roundBox(
                c,
                Rect.fromCenter(
                  center: center.translate(side * u * .32, 0),
                  width: u * .11,
                  height: u * .69,
                ),
                3,
                const Color(0xff695146),
              );
            }
            if (model.items & 1 == 0) {
              c.drawLine(
                center.translate(-u * .31, u * .18),
                center.translate(u * .31, -u * .19),
                brush
                  ..color = const Color(0xff8a5e42)
                  ..strokeWidth = u * .14,
              );
            }
          case 'K':
            if (model.items & 1 == 0) {
              final gold = brush
                ..color = const Color(0xfff7d36c)
                ..strokeWidth = u * .09;
              c.drawCircle(center.translate(-u * .17, 0), u * .12, gold);
              c.drawLine(center, center.translate(u * .26, 0), gold);
              c.drawLine(
                center.translate(u * .2, 0),
                center.translate(u * .2, u * .15),
                gold,
              );
            }
          case 'O':
            if (model.items & 2 == 0) {
              paintStar(c, center, u * .34, const Color(0xffffe396));
            }
          case '!':
            if (model.obstacle(p)) {
              c.drawOval(
                Rect.fromCenter(
                  center: center,
                  width: u * .66,
                  height: u * .28,
                ),
                brush..color = const Color(0xff6e5735),
              );
              c.drawCircle(
                center.translate(u * .25, -u * .04),
                u * .14,
                brush..color = const Color(0xffa97949),
              );
              c.drawCircle(
                center.translate(u * .29, -u * .09),
                u * .025,
                brush..color = const Color(0xff30251e),
              );
            }
          case 'T':
            roundBox(
              c,
              Rect.fromCenter(center: center, width: u * .7, height: u * .5),
              u * .1,
              const Color(0xff88503b),
            );
            roundBox(
              c,
              Rect.fromCenter(
                center: center.translate(
                  0,
                  model.discovered ? -u * .25 : -u * .09,
                ),
                width: u * .68,
                height: u * .24,
              ),
              u * .08,
              const Color(0xffdb9b54),
            );
            paintStar(c, center, u * .13, const Color(0xffffdd76));
        }
      }
    }
    Offset at(Point<int> p) => Offset((p.x + .5) * u, (p.y + .5) * u);
    final trail = model.draft.isNotEmpty
        ? model.draft
        : [model.position, ...model.route];
    for (var i = 1; i < trail.length; i++) {
      c.drawLine(
        at(trail[i - 1]),
        at(trail[i]),
        brush
          ..strokeCap = StrokeCap.round
          ..strokeWidth = u * .15
          ..color = const Color(0xfdfff0a6),
      );
    }
    final person = Offset.lerp(
      at(model.previous),
      at(model.position),
      model.fraction,
    )!;
    final bob = model.fraction == 1
        ? 0.0
        : sin(model.fraction * pi * 2) * u * .045;
    c.drawOval(
      Rect.fromCenter(
        center: person.translate(0, u * .29),
        width: u * .51,
        height: u * .16,
      ),
      brush..color = const Color(0x55466340),
    );
    final p = person.translate(0, bob);
    roundBox(
      c,
      Rect.fromCenter(
        center: p.translate(0, u * .16),
        width: u * .42,
        height: u * .39,
      ),
      u * .1,
      const Color(0xffdf6849),
    );
    c.drawCircle(
      p.translate(0, -u * .06),
      u * .19,
      brush..color = const Color(0xffa36543),
    );
    c.drawOval(
      Rect.fromCenter(
        center: p.translate(0, -u * .16),
        width: u * .59,
        height: u * .17,
      ),
      brush..color = const Color(0xffffd879),
    );
    c.drawCircle(
      p.translate(u * .07, -u * .04),
      u * .025,
      brush..color = const Color(0xff312834),
    );
    c.restore();
    if (model.discovered) confetti(c, s, time, const Color(0xffffcb6e));
  }

  @override
  bool shouldRepaint(JungleArt oldDelegate) => true;
}
