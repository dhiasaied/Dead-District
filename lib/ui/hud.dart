import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/strings.dart';
import '../game/game_controller.dart';
import '../sim/civilian.dart';
import '../sim/district.dart';
import '../sim/game_sim.dart';
import '../sim/levels/harbour.dart';
import '../sim/levels/metro.dart';
import '../sim/levels/quarter.dart';
import '../sim/player.dart';
import '../sim/zombie.dart';
import 'icons.dart';
import 'theme.dart';
import 'touch_controls.dart';

/// The head-up display. In discreet mode each part appears when it matters
/// and leaves again.
class Hud extends StatelessWidget {
  const Hud(this.game, {super.key});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final s = game.strings;
    return IgnorePointer(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: game.pulse,
          builder: (context, _) {
            final sim = game.sim, p = sim.player, always = game.settings.fullHud, size = MediaQuery.sizeOf(context);
            bool recent(double t, double hold) => always || game.clock - t < hold;
            final near = sim.interaction, goal = sim.goal, compact = size.height < 340;
            final flashing = sim.rules.batteryDrain > 0 && p.battery < 25;
            final asking = near != null && !(near.device?.active ?? false);
            List<Widget> notices(TextAlign align) => [
                  for (final n in game.notices)
                    Text(n.text, textAlign: align, style: Look.label.copyWith(color: Look.bone.withValues(alpha: (3.6 - (game.clock - n.born)).clamp(0, 1).toDouble()), shadows: Look.shadow)),
                ];
            // The request sits beside its button, never over it.
            final area = Offset.zero & (MediaQuery.paddingOf(context).deflateSize(size)), layout = ControlLayout(area, game.settings);
            final hand = layout.centre(Control.interact), r = layout.radius(Control.interact), fromRight = hand.dx > area.width / 2;
            return Stack(
              children: [
                if (p.hiding == null) Center(child: _Crosshair(player: p)),
                if (game.clock - game.warnedAt < 2.6) Center(child: CustomPaint(size: const Size.square(190), painter: _WarningPainter(game.warnedAngle))),
                Positioned(
                  left: 12,
                  top: 10,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        label: s.objective,
                        child: RepaintBoundary(
                          child: SizedBox.square(dimension: compact ? 80 : 100, child: CustomPaint(painter: MiniMapPainter(sim, game.pulse, always))),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: math.max(130, size.width * .30)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Appear(recent(game.objectiveSeen, 7), child: _Objective(s.goalText(goal), goal.goal == Goal.hold ? null : _distance(sim))),
                            _Appear(
                              always || sim.contamination > .55 || sim.district.id == LevelId.plant,
                              child: _Contamination(sim, sim.toxic ? s.toxicAir : s.contamination, s.percent((sim.contamination * 100).round())),
                            ),
                            if (sim.rules.batteryDrain > 0)
                              _Appear(
                                always || flashing || game.clock - game.objectiveSeen < 7,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Semantics(
                                    label: s.battery,
                                    child: Row(
                                      children: [
                                        GlyphIcon(Glyph.battery, size: 18, color: flashing ? Look.alertText : Look.bone),
                                        const SizedBox(width: 6),
                                        Text(s.percent(p.battery.round()), style: Look.label.copyWith(fontSize: 15, color: flashing ? Look.alertText : Look.bone, shadows: Look.shadow)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (goal.goal == Goal.hold)
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(padding: const EdgeInsets.only(top: 12), child: Text(clockText(sim.holdLeft), style: Look.number.copyWith(fontSize: 34, shadows: Look.shadow, fontFeatures: const [FontFeature.tabularFigures()]))),
                  ),
                if (asking)
                  Positioned(
                    left: fromRight ? null : hand.dx + r + 8,
                    right: fromRight ? area.width - hand.dx + r + 8 : null,
                    bottom: (area.height - hand.dy - 22).clamp(60, area.height * .7).toDouble(),
                    width: math.max(150, math.min(300, (fromRight ? hand.dx : area.width - hand.dx) - r - 16 - 180 * area.shortestSide / 380)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: fromRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                      children: [
                        ...notices(fromRight ? TextAlign.right : TextAlign.left),
                        const SizedBox(height: 4),
                        _Prompt(s.prompt(sim.district.id, near.kind, near.device?.kind, near.spot?.kind), near.device?.progress ?? near.civilian?.progress ?? 0, game.keyboardInUse ? 'E' : null),
                      ],
                    ),
                  ),
                // Vital signs, bottom centre: clear of both thumbs.
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!asking) ...notices(TextAlign.center),
                        const SizedBox(height: 8),
                        if (p.crouching || p.hiding != null) _Stealth(sim, s),
                        if (game.keyboardInUse && p.itemCount > 0) _Appear(recent(game.itemSeen, 4), child: _Item(p, s)),
                        _Appear(recent(game.ammoSeen, 3.5), child: _Ammo(p, s)),
                        const SizedBox(height: 7),
                        _Appear(recent(game.healthSeen, 4), child: _Bar(p.health / Player.maxHealth, p.health < 35 ? Look.alert : Look.bone, 8, s.health)),
                        const SizedBox(height: 4),
                        _Appear(recent(game.staminaSeen, 1.2), child: _Bar(p.stamina / Player.maxStamina, p.exhausted ? Look.accent : const Color(0xFF8FB4C8), 4, s.stamina)),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static int _distance(GameSim sim) {
    final (x, z) = sim.objective;
    return math.sqrt(math.pow(x - sim.player.x, 2) + math.pow(z - sim.player.z, 2)).round();
  }
}

class _Appear extends StatelessWidget {
  const _Appear(this.shown, {required this.child});
  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(opacity: shown ? 1 : 0, duration: Duration(milliseconds: shown ? 140 : 600), child: child);
}

class _Objective extends StatelessWidget {
  const _Objective(this.text, this.metres);
  final String text;
  final int? metres;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: Look.label.copyWith(shadows: Look.shadow)),
          if (metres != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text('$metres m', style: Look.label.copyWith(fontSize: 16, color: Look.accent, shadows: Look.shadow))),
        ],
      );
}

class _Contamination extends StatelessWidget {
  const _Contamination(this.sim, this.label, this.value);
  final GameSim sim;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final danger = sim.toxic;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label  $value', style: Look.label.copyWith(fontSize: 15, color: danger ? Look.alertText : Look.toxic, shadows: Look.shadow)),
          const SizedBox(height: 4),
          _Bar(sim.contamination, danger ? Look.alert : Look.toxic, 5, label, width: 130),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value, this.color, this.height, this.label, {this.width = 190});
  final double value, height, width;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        value: '${(value * 100).round()} %',
        child: Container(
          width: width,
          height: height,
          color: const Color(0xB307090B),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(widthFactor: value.clamp(0, 1).toDouble(), heightFactor: 1, child: ColoredBox(color: color)),
        ),
      );
}

class _Ammo extends StatelessWidget {
  const _Ammo(this.player, this.s);
  final Player player;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    if (player.reloading > 0) return Text(s.reloading, style: Look.label.copyWith(shadows: Look.shadow));
    final low = player.rounds <= 3;
    return Semantics(
      label: s.ammo,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlyphIcon(Glyph.ammo, size: 18, color: low ? Look.alertText : Look.bone),
          const SizedBox(width: 8),
          Text('${player.rounds}', style: Look.number.copyWith(color: low ? Look.alertText : Look.bone, shadows: Look.shadow)),
          Text(' / ${player.reserve}', style: Look.label.copyWith(color: const Color(0xFFCDD1D0), shadows: Look.shadow)),
        ],
      ),
    );
  }
}

/// Whether anyone is on to the player, while crouched or hidden.
class _Stealth extends StatelessWidget {
  const _Stealth(this.sim, this.s);
  final GameSim sim;
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final seen = sim.spotted, color = seen ? Look.alertText : Look.bone;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlyphIcon(sim.player.hiding == null ? Glyph.crouch : Glyph.hide, size: 18, color: color),
          const SizedBox(width: 7),
          Text(seen ? s.seen : s.hidden, style: Look.label.copyWith(fontSize: 16, color: color, shadows: Look.shadow)),
        ],
      ),
    );
  }
}

/// What is in the hand to throw, for keyboard players.
class _Item extends StatelessWidget {
  const _Item(this.player, this.s);
  final Player player;
  final Strings s;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlyphIcon(itemGlyph(player.item), size: 18),
          const SizedBox(width: 7),
          Text('${s.itemName(player.item)}  ${player.itemCount}', style: Look.label.copyWith(fontSize: 16, shadows: Look.shadow)),
        ],
      );
}

/// The view from inside a hiding place: a dark slit, under the buttons.
class HidingView extends StatelessWidget {
  const HidingView(this.game, {super.key});
  final GameController game;

  @override
  Widget build(BuildContext context) => IgnorePointer(child: ListenableBuilder(listenable: game.pulse, builder: (context, _) => game.sim.player.hiding == null ? const SizedBox.shrink() : _slit));

  static const _slit = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [Expanded(flex: 13, child: ColoredBox(color: Color(0xF207090B))), Spacer(flex: 74), Expanded(flex: 13, child: ColoredBox(color: Color(0xF207090B)))],
      );
}

/// Points at what the dog heard.
class _WarningPainter extends CustomPainter {
  _WarningPainter(this.angle);
  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-angle);
    final r = size.width / 2, head = Path()
      ..moveTo(0, -r)
      ..lineTo(15, -r + 18)
      ..lineTo(0, -r + 12)
      ..lineTo(-15, -r + 18)
      ..close();
    canvas
      ..drawPath(
          head,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = Look.ink)
      ..drawPath(head, Paint()..color = Look.alertText);
  }

  @override
  bool shouldRepaint(_WarningPainter o) => o.angle != angle;
}

class _Prompt extends StatelessWidget {
  const _Prompt(this.text, this.progress, this.keyName);
  final String text;
  final double progress;
  final String? keyName;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const ShapeDecoration(color: Color(0xE60B0E10), shape: Look.shape),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(keyName == null ? text : '[$keyName]  $text', style: Look.label.copyWith(fontSize: 16)),
            if (progress > 0) Padding(padding: const EdgeInsets.only(top: 6), child: _Bar(progress, Look.toxic, 5, text, width: 120)),
          ],
        ),
      );
}

/// Opens with movement and closes when aiming.
class _Crosshair extends StatelessWidget {
  const _Crosshair({required this.player});
  final Player player;

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(64), painter: _CrosshairPainter(player.aiming, player.speed, player.recoil));
}

class _CrosshairPainter extends CustomPainter {
  _CrosshairPainter(this.aiming, this.speed, this.recoil);
  final bool aiming;
  final double speed, recoil;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final gap = (aiming ? 3.0 : 7 + speed * 1.6) + recoil * 6, len = aiming ? 6.0 : 5.0;
    void stroke(Color color, double w) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = w;
      for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
        canvas.drawLine(c + d * gap, c + d * (gap + len), paint);
      }
      canvas.drawCircle(c, w * .55, paint);
    }

    stroke(const Color(0x99000000), 3.4);
    stroke(Look.bone.withValues(alpha: aiming ? 1 : .7), 1.6);
  }

  @override
  bool shouldRepaint(_CrosshairPainter o) => true;
}

/// Turning map of the streets around the player.
class MiniMapPainter extends CustomPainter {
  MiniMapPainter(this.sim, Listenable tick, this.always) : super(repaint: tick);
  final GameSim sim;
  final bool always;

  static const _metres = 26.0;
  static final Map<LevelId, ui.Picture> _plans = {};

  static ui.Picture _draw(District d) {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    c.drawRect(const Rect.fromLTRB(-41, -41, 41, 41), Paint()..color = const Color(0xFF39424A));
    if (d.id == LevelId.quarter) {
      final yard = Paint()..color = const Color(0xFF262D33);
      for (final sx in const [-1.0, 1.0]) {
        for (final sz in const [-1.0, 1.0]) {
          c.drawRect(Rect.fromPoints(Offset(sx * 7.2, sz * 6.2), Offset(sx * 41, sz * 41)), yard);
        }
      }
    }
    if (d is Harbour) c.drawRect(const Rect.fromLTRB(-41, -41, 41, Harbour.quay), Paint()..color = const Color(0xFF12262F));
    if (d is Metro) {
      final deep = Paint()..color = const Color(0xFF16313A);
      for (var x = -37.0; x < 39; x++) {
        for (var z = -38.0; z < 36; z++) {
          if (d.inWater(x + .5, z + .5)) c.drawRect(Rect.fromLTWH(x, z, 1.05, 1.05), deep);
        }
      }
    }
    final wall = Paint()..color = const Color(0xFF0B0E11), thing = Paint()..color = const Color(0xFF5B666E);
    for (final b in [...d.buildings, if (d.id == LevelId.quarter) Quarter.kiosk]) {
      c.drawRect(Rect.fromLTRB(b.x0, b.z0, b.x1, b.z1), wall);
    }
    for (final w in d.walls) {
      if (w.base == 0 && w.height > 1.2) c.drawRect(Rect.fromLTRB(w.x0, w.z0, w.x1, w.z1).inflate(.3), Paint()..color = d.ambience.indoor ? Look.bone : wall.color);
    }
    void shape(Placement v, double w, double l, {bool round = false}) {
      c
        ..save()
        ..translate(v.x, v.z)
        ..rotate(-v.yaw);
      final r = Rect.fromCenter(center: Offset.zero, width: w, height: l);
      round ? c.drawOval(r, thing) : c.drawRect(r, thing);
      c.restore();
    }

    for (final v in d.cars) {
      shape(v, 1.8, 4.2);
    }
    if (d.id == LevelId.quarter) shape(Quarter.bus, 2.5, 10.2);
    for (final p in d.props) {
      if (p.kind.width * p.kind.depth > 1.4) shape(Placement(p.x, p.z, p.yaw), p.kind.width, p.kind.depth, round: p.kind.round);
    }
    return recorder.endRecording();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero), r = size.width / 2, k = r / _metres;
    final p = sim.player, sn = math.sin(p.yaw), cs = math.cos(p.yaw);
    Offset place(double x, double z) {
      final dx = x - p.x, dz = z - p.z;
      return centre + Offset(-cs * dx + sn * dz, -(sn * dx + cs * dz)) * k;
    }

    canvas
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: centre, radius: r)))
      ..drawColor(const Color(0xCC07090B), BlendMode.srcOver)
      ..save()
      ..translate(centre.dx, centre.dy)
      ..transform(Float64List.fromList([-cs * k, -sn * k, 0, 0, sn * k, -cs * k, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]))
      ..translate(-p.x, -p.z)
      ..drawPicture(_plans[sim.district.id] ??= _draw(sim.district))
      ..restore();

    for (final l in sim.district.loot) {
      if (l.taken || (l.hidden && !l.discovered)) continue;
      // Ammunition is square: people are round and off-white too.
      if (l.kind == LootKind.ammo) {
        canvas.drawRect(Rect.fromCenter(center: place(l.x, l.z), width: 4.4, height: 4.4), Paint()..color = Look.accent);
        continue;
      }
      canvas.drawCircle(place(l.x, l.z), 2.4, Paint()..color = switch (l.kind) { LootKind.ammo => Look.accent, LootKind.medkit => const Color(0xFF6FE39A), LootKind.battery => const Color(0xFF7FC4FF), _ => const Color(0xFFCDBE93) });
    }
    // Infected show up when seen by the vision, or when already hunting.
    for (final z in sim.zombies) {
      if (!z.alive) continue;
      if (!p.vision && z.marked <= 0 && z.state != ZombieState.chase && z.state != ZombieState.attack && z.state != ZombieState.scream) continue;
      canvas.drawCircle(place(z.x, z.z), z.kind == ZombieKind.brute ? 4.4 : 3, Paint()..color = Look.alert);
    }
    // The dog is sand-coloured, lures are rings.
    canvas.drawCircle(place(sim.echo.x, sim.echo.z), 2.4, Paint()..color = const Color(0xFFD9C7A3));
    for (final t in sim.thrown) {
      canvas.drawCircle(
          place(t.position.x, t.position.z),
          4.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = Look.bone);
    }
    for (final c in sim.civilians) {
      if (c.state == CivilianState.following || c.state == CivilianState.down) canvas.drawCircle(place(c.x, c.z), 3, Paint()..color = c.state == CivilianState.down ? Look.alertText : Look.bone);
    }
    canvas.restore();

    final (ox, oz) = sim.objective;
    var o = place(ox, oz) - centre;
    final far = o.distance > r - 7;
    if (far) o = o / o.distance * (r - 7);
    canvas
      ..drawCircle(centre + o, 6, Paint()..color = Look.ink)
      ..drawCircle(centre + o, 4.4, Paint()..color = Look.toxic)
      ..drawPath(
        Path()
          ..moveTo(centre.dx, centre.dy - 7)
          ..lineTo(centre.dx + 5, centre.dy + 5)
          ..lineTo(centre.dx, centre.dy + 2)
          ..lineTo(centre.dx - 5, centre.dy + 5)
          ..close(),
        Paint()..color = Look.bone,
      )
      ..drawCircle(
        centre,
        r - .75,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0x99A3AAAE),
      );
    // Contamination runs around the rim.
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: r - 1.5),
      -math.pi / 2,
      2 * math.pi * sim.contamination,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = sim.toxic ? Look.alert : Look.toxic,
    );
  }

  @override
  bool shouldRepaint(MiniMapPainter o) => o.sim != sim || o.always != always;
}
