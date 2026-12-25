import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The icons of the game, drawn on a grid of 24 with one stroke width and
/// square ends.
enum Glyph {
  fire, aim, sprint, reload, heal, light, vision, interact, firstPerson, thirdPerson, pause, stick, swipe, //
  crouch, dodge, bottle, radio, flare, dog, hide, screamer, blind, stalker, //
  back, next, play, replay, menu, map, settings, controls, sound, shield, lock, star, time, target, danger, infected, runner, brute, battery, ammo, check, goal, people,
}

class GlyphIcon extends StatelessWidget {
  const GlyphIcon(this.glyph, {super.key, this.size = 24, this.color = const Color(0xFFE9E6DC), this.filled = false});
  final Glyph glyph;
  final double size;
  final Color color;

  /// Stars only: full instead of outlined.
  final bool filled;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CustomPaint(painter: GlyphPainter(glyph, color, filled)));
}

class GlyphPainter extends CustomPainter {
  const GlyphPainter(this.glyph, this.color, [this.filled = false]);
  final Glyph glyph;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.miter;
    final fill = Paint()..color = color;
    void lines(List<double> p, {bool close = false, bool solid = false}) {
      final path = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i], p[i + 1]);
      }
      if (close) path.close();
      canvas.drawPath(path, solid ? fill : line);
    }

    void ring(double x, double y, double r) => canvas.drawCircle(Offset(x, y), r, line);
    void dot(double x, double y, double r) => canvas.drawCircle(Offset(x, y), r, fill);
    void arc(double x, double y, double r, double from, double sweep) => canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), from * math.pi / 180, sweep * math.pi / 180, false, line);
    void box(double l, double t, double r, double b, {bool solid = false}) => canvas.drawRect(Rect.fromLTRB(l, t, r, b), solid ? fill : line);

    switch (glyph) {
      case Glyph.fire:
        // A round leaving the barrel.
        lines(const [10, 8, 16, 8, 21, 12, 16, 16, 10, 16], close: true, solid: true);
        box(7, 8, 8.6, 16, solid: true);
        lines(const [2, 9, 5, 9]);
        lines(const [1, 12, 5, 12]);
        lines(const [2, 15, 5, 15]);
      case Glyph.aim:
        ring(12, 12, 7);
        for (final p in const [[12.0, 1.0, 12.0, 8.0], [12.0, 16.0, 12.0, 23.0], [1.0, 12.0, 8.0, 12.0], [16.0, 12.0, 23.0, 12.0]]) {
          lines(p);
        }
        dot(12, 12, 1.3);
      case Glyph.sprint:
        dot(15.5, 3.8, 2.3);
        lines(const [7, 8.5, 12, 7, 15, 10, 19, 10.5]);
        lines(const [12.4, 7.4, 10.2, 13.4, 14.5, 16.5, 13.5, 22.5]);
        lines(const [10.4, 13, 8.5, 17.4, 3, 17.8]);
      case Glyph.reload:
        // Magazine under an upward arrow.
        lines(const [7, 12, 17, 12, 17, 22, 7, 22], close: true);
        lines(const [7, 16, 17, 16]);
        lines(const [12, 9, 12, 2.5]);
        lines(const [8, 6, 12, 2, 16, 6]);
      case Glyph.heal:
        box(3, 6, 21, 20);
        lines(const [8, 6, 8, 3, 16, 3, 16, 6]);
        box(11, 9, 13, 17, solid: true);
        box(8, 12, 16, 14, solid: true);
      case Glyph.light:
        // A flashlight pointing up, three rays.
        lines(const [6, 8, 18, 8, 18, 11, 15, 14.5, 15, 23, 9, 23, 9, 14.5, 6, 11], close: true);
        lines(const [12, 16, 12, 19]);
        lines(const [12, 5.5, 12, 1]);
        lines(const [7, 5.5, 4.6, 2]);
        lines(const [17, 5.5, 19.4, 2]);
      case Glyph.vision:
        lines(const [1.5, 12, 7, 6.2, 17, 6.2, 22.5, 12, 17, 17.8, 7, 17.8], close: true);
        dot(12, 12, 3.2);
      case Glyph.interact:
        // An open hand.
        lines(const [7, 13, 7, 6]);
        lines(const [10.4, 12, 10.4, 3]);
        lines(const [13.8, 12, 13.8, 3.6]);
        lines(const [17.2, 13, 17.2, 6]);
        lines(const [7, 12, 7, 14, 3.4, 11.6, 7.8, 19, 10, 22, 16, 22, 17.2, 18, 17.2, 12]);
      case Glyph.firstPerson:
        box(2, 5, 22, 19);
        lines(const [12, 9, 12, 15]);
        lines(const [9, 12, 15, 12]);
      case Glyph.thirdPerson:
        dot(12, 5.5, 3);
        lines(const [5, 21, 5, 14, 8, 11.5, 16, 11.5, 19, 14, 19, 21]);
      case Glyph.pause:
        box(6, 4, 10, 20, solid: true);
        box(14, 4, 18, 20, solid: true);
      case Glyph.stick:
        ring(12, 12, 9.5);
        dot(12, 12, 4);
      case Glyph.swipe:
        lines(const [2, 6, 22, 6]);
        lines(const [6, 2.5, 2.4, 6, 6, 9.5]);
        lines(const [18, 2.5, 21.6, 6, 18, 9.5]);
        lines(const [12, 22, 12, 11]);
        lines(const [8.5, 22, 8.5, 16.5]);
        lines(const [15.5, 22, 15.5, 16.5]);
      case Glyph.crouch:
        dot(15, 7.2, 2.6);
        lines(const [13.6, 10.4, 7.5, 13, 13, 16.4, 9.5, 21.5]);
        lines(const [7.8, 13, 5.5, 17.5, 8, 21.5]);
        lines(const [13.4, 10.6, 18.5, 14]);
      case Glyph.dodge:
        dot(17.5, 5, 2.4);
        lines(const [15.8, 7.4, 12, 13.4, 16, 17, 14.5, 22.5]);
        lines(const [12.2, 13.4, 9.6, 18.5, 5.5, 21]);
        lines(const [1.5, 7, 9, 7]);
        lines(const [1.5, 11.5, 7, 11.5]);
      case Glyph.bottle:
        lines(const [10, 2.5, 14, 2.5, 14, 8, 17, 11.5, 17, 22, 7, 22, 7, 11.5, 10, 8], close: true);
        lines(const [7, 14.5, 17, 14.5]);
        lines(const [7, 18.5, 17, 18.5]);
      case Glyph.radio:
        box(2, 9, 22, 21);
        ring(8, 15, 3);
        lines(const [14, 13, 19.5, 13]);
        lines(const [14, 17, 19.5, 17]);
        lines(const [16, 9, 20.5, 2]);
      case Glyph.flare:
        lines(const [8, 22, 13.5, 11.5, 16.6, 13.2, 11, 23.5], close: true);
        lines(const [16.4, 9.5, 18.6, 1.5]);
        lines(const [18.4, 11.5, 23, 8]);
        lines(const [13.4, 8.8, 11, 3]);
      case Glyph.dog:
        lines(const [5, 9, 3.4, 2.5, 8.5, 5.5, 15.5, 5.5, 20.6, 2.5, 19, 9, 17, 15, 14.5, 21, 9.5, 21, 7, 15], close: true);
        dot(9, 10.6, 1.3);
        dot(15, 10.6, 1.3);
        lines(const [9.8, 15.5, 14.2, 15.5, 12, 18.2], close: true, solid: true);
      case Glyph.hide:
        box(5, 2, 19, 22);
        lines(const [8, 6, 16, 6]);
        lines(const [8, 9, 16, 9]);
        lines(const [15.5, 13, 15.5, 17]);
      case Glyph.screamer:
        lines(const [6, 3, 18, 3, 19, 11, 16, 21, 8, 21, 5, 11], close: true);
        canvas.drawOval(const Rect.fromLTRB(9, 12, 15, 19), fill);
        dot(9.4, 8.2, 1.3);
        dot(14.6, 8.2, 1.3);
      case Glyph.blind:
        lines(const [6, 3, 18, 3, 19, 11, 16, 21, 8, 21, 5, 11], close: true);
        box(3, 7, 21, 11.4, solid: true);
        lines(const [9.5, 16.5, 14.5, 16.5]);
      case Glyph.stalker:
        lines(const [12, 1.5, 19, 7, 21, 16, 18, 22, 6, 22, 3, 16, 5, 7], close: true);
        lines(const [8, 12, 11, 13.6]);
        lines(const [16, 12, 13, 13.6]);
      case Glyph.back:
        lines(const [21, 12, 4, 12]);
        lines(const [11, 4.5, 3.5, 12, 11, 19.5]);
      case Glyph.next:
        lines(const [3, 12, 20, 12]);
        lines(const [13, 4.5, 20.5, 12, 13, 19.5]);
      case Glyph.play:
        lines(const [6, 3, 20, 12, 6, 21], close: true, solid: true);
      case Glyph.replay:
        arc(12, 13, 8, -60, 300);
        lines(const [10.5, 1.5, 16.2, 6, 10.8, 10], solid: true, close: true);
      case Glyph.menu:
        lines(const [3, 6, 21, 6]);
        lines(const [3, 12, 21, 12]);
        lines(const [3, 18, 15, 18]);
      case Glyph.map:
        lines(const [2, 5.5, 8.5, 3, 15.5, 6, 22, 3.5, 22, 18.5, 15.5, 21, 8.5, 18, 2, 20.5], close: true);
        lines(const [8.5, 3, 8.5, 18]);
        lines(const [15.5, 6, 15.5, 21]);
      case Glyph.settings:
        for (final (y, x) in const [(5.0, 15.0), (12.0, 7.0), (19.0, 17.0)]) {
          lines([2, y, 22, y]);
          box(x - 2, y - 3, x + 2, y + 3, solid: true);
        }
      case Glyph.controls:
        lines(const [6, 6, 18, 6, 22, 11, 21, 19, 17, 19, 15, 15, 9, 15, 7, 19, 3, 19, 2, 11], close: true);
        lines(const [6, 10.5, 10, 10.5]);
        lines(const [8, 8.5, 8, 12.5]);
        dot(16, 10.5, 1.5);
      case Glyph.sound:
        lines(const [2, 9, 6, 9, 12, 4, 12, 20, 6, 15, 2, 15], close: true, solid: true);
        arc(12, 12, 4.5, -50, 100);
        arc(12, 12, 9, -50, 100);
      case Glyph.shield:
        lines(const [12, 2, 21, 5, 21, 12, 17.5, 18, 12, 22, 6.5, 18, 3, 12, 3, 5], close: true);
        lines(const [8, 11.5, 11, 14.5, 16.5, 8.5]);
      case Glyph.lock:
        box(4, 11, 20, 22);
        lines(const [7.5, 11, 7.5, 6, 10, 3, 14, 3, 16.5, 6, 16.5, 11]);
        lines(const [12, 14.5, 12, 18.5]);
      case Glyph.star:
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final a = -math.pi / 2 + i * math.pi / 5, r = i.isEven ? 10.6 : 4.7;
          final p = Offset(12 + math.cos(a) * r, 12.8 + math.sin(a) * r);
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        path.close();
        canvas.drawPath(path, filled ? fill : (line..strokeWidth = 1.8));
      case Glyph.time:
        ring(12, 13.5, 8.5);
        lines(const [12, 8.5, 12, 14, 15.5, 16]);
        lines(const [9, 1.8, 15, 1.8]);
      case Glyph.target:
        ring(12, 12, 9.5);
        ring(12, 12, 4.6);
        dot(12, 12, 1.6);
      case Glyph.danger:
        lines(const [12, 2.5, 22.5, 21, 1.5, 21], close: true);
        lines(const [12, 9, 12, 15]);
        box(11, 16.6, 13, 18.6, solid: true);
      case Glyph.infected:
        dot(12, 5, 3);
        lines(const [6, 22, 7.5, 11, 16.5, 11, 18, 22]);
        lines(const [7.5, 11.5, 3, 15.5]);
        lines(const [16.5, 11.5, 21, 9]);
      case Glyph.runner:
        dot(18, 6, 2.5);
        lines(const [16, 8.5, 9, 12, 13, 16.5, 9.5, 22]);
        lines(const [9.5, 12, 6, 16.5, 1.5, 15.5]);
        lines(const [14, 9.5, 8, 6.5, 3, 8]);
      case Glyph.brute:
        dot(12, 4.2, 2.6);
        lines(const [3, 18, 3.5, 9.5, 8, 7.5, 16, 7.5, 20.5, 9.5, 21, 18]);
        lines(const [7, 8, 7, 22]);
        lines(const [17, 8, 17, 22]);
        lines(const [7, 16, 17, 16]);
      case Glyph.battery:
        box(2, 7, 19, 17);
        box(20, 10, 22.4, 14, solid: true);
        lines(const [11.5, 8.5, 8.5, 12, 12.5, 12, 9.5, 15.5]);
      case Glyph.ammo:
        for (final x in const [3.0, 10.0, 17.0]) {
          lines([x, 21, x, 9, x + 2, 4, x + 4, 9, x + 4, 21], close: true, solid: true);
        }
      case Glyph.check:
        lines(const [3, 12.5, 9.5, 19, 21, 5.5]);
      case Glyph.goal:
        lines(const [5, 23, 5, 2]);
        lines(const [5, 3, 20, 3, 16, 8, 20, 13, 5, 13], solid: true, close: true);
      case Glyph.people:
        dot(8, 6.5, 3);
        lines(const [2.5, 21, 2.5, 14, 5, 12, 11, 12, 13.5, 14, 13.5, 21]);
        dot(17, 8.5, 2.5);
        lines(const [16, 13, 19.5, 13, 21.5, 15, 21.5, 21]);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GlyphPainter o) => o.glyph != glyph || o.color != color || o.filled != filled;
}
