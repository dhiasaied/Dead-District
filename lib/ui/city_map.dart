import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../sim/district.dart';
import '../sim/zombie.dart';
import 'icons.dart';
import 'theme.dart';

/// The city from above. Each level is a place on the way to the harbour;
/// the quarters around it light up again once it has been won.
class CityMap extends StatefulWidget {
  const CityMap(this.game, {super.key, required this.onBack});
  final GameController game;
  final VoidCallback onBack;

  /// Centre of each place, as a fraction of the map.
  static const places = {
    LevelId.quarter: Offset(.10, .62), LevelId.hospital: Offset(.26, .25), LevelId.metro: Offset(.43, .62), //
    LevelId.market: Offset(.59, .25), LevelId.plant: Offset(.755, .62), LevelId.harbour: Offset(.905, .25),
  };

  @override
  State<CityMap> createState() => _CityMapState();
}

class _CityMapState extends State<CityMap> {
  LevelId? _refused;

  void _tap(LevelId id) {
    final game = widget.game;
    game.audio?.ui();
    if (game.canPlay(id)) {
      game.openLevel(id);
    } else {
      setState(() => _refused = id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game, s = game.strings, campaign = game.campaign;
    return ColoredBox(
      color: const Color(0xFF0A0D0F),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          children: [
            PageHeader(
              s.cityMap,
              back: s.back,
              onBack: widget.onBack,
              trailing: Row(children: [const GlyphIcon(Glyph.star, size: 20, filled: true, color: Look.accent), const SizedBox(width: 8), Text('${campaign.totalStars}/${LevelId.values.length * 3}', style: Look.label)]),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final size = box.biggest;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _CityPainter({for (final id in LevelId.values) id: campaign.stars(id) > 0})))),
                      for (final id in LevelId.values)
                        Positioned(
                          left: (CityMap.places[id]!.dx * size.width - 74).clamp(0, size.width - 148).toDouble(),
                          top: CityMap.places[id]!.dy * size.height - 28,
                          width: 148,
                          child: _Place(game, id, onTap: () => _tap(id)),
                        ),
                    ],
                  );
                },
              ),
            ),
            SizedBox(
              height: 24,
              child: Semantics(
                liveRegion: true,
                child: Text(_refused == null ? s.mission(campaign.next) : s.lockedHint(_refused!), maxLines: 1, overflow: TextOverflow.ellipsis, style: Look.body.copyWith(color: _refused == null ? Look.ash : Look.accent)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Place extends StatelessWidget {
  const _Place(this.game, this.id, {required this.onTap});
  final GameController game;
  final LevelId id;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = game.strings, open = game.canPlay(id), stars = game.campaign.stars(id), next = open && id == game.campaign.next;
    final name = s.levelName(id);
    return Pressable(
      onTap: onTap,
      autofocus: next,
      label: '${s.levelNumber(id)}, $name, ${open ? s.starsOf(stars) : s.locked}',
      builder: (context, pressed, focused) {
        final fill = pressed ? Look.held : (next ? Look.accent : (open ? const Color(0xFF20272C) : const Color(0xFF0F1315)));
        final front = pressed || next ? Look.ink : (open ? Look.bone : Look.ash);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: ShapeDecoration(color: fill, shape: Look.shape.copyWith(side: BorderSide(color: focused && next ? Look.focusOnLight : focused || open ? Look.bone : const Color(0xFF59636A), width: focused ? 3 : 1.5))),
              child: open ? Text('${id.index + 1}', style: Look.title.copyWith(fontSize: 38, color: front)) : GlyphIcon(Glyph.lock, size: 22, color: front),
            ),
            const SizedBox(height: 5),
            ColoredBox(
              color: const Color(0xFF0A0D0F),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Column(
                  children: [
                    Text(name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.visible, softWrap: false, style: Look.label.copyWith(fontSize: 16, color: open ? Look.bone : Look.ash)),
                    if (open) Padding(padding: const EdgeInsets.only(top: 3), child: Stars(stars, size: 16, label: '')),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CityPainter extends CustomPainter {
  _CityPainter(this.won);
  final Map<LevelId, bool> won;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    final w = size.width, h = size.height, rng = math.Random(6);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF12171A));

    // Building blocks on a slightly turned grid.
    canvas
      ..save()
      ..translate(w / 2, h / 2)
      ..rotate(-.10);
    const cell = 34.0;
    final n = (w / cell).ceil(), k = (h / cell).ceil() + 3;
    for (var i = -n; i <= n; i++) {
      for (var j = -k; j <= k; j++) {
        // Avenues are left open.
        if (i % 5 == 0 || j % 4 == 0) continue;
        final x = i * cell, y = j * cell;
        const c = .995, s = -.0998;
        final at = Offset((x * c - y * s + w / 2) / w, (x * s + y * c + h / 2) / h);
        var lit = false;
        for (final e in CityMap.places.entries) {
          final d = Offset((at.dx - e.value.dx) * w, (at.dy - e.value.dy) * h).distance;
          if (won[e.key]! && d < 96) lit = true;
        }
        final tone = rng.nextInt(3);
        final color = lit ? const [Color(0xFF5C5954), Color(0xFF716D67), Color(0xFF4B4945)][tone] : const [Color(0xFF1D2428), Color(0xFF222A2F), Color(0xFF191F23)][tone];
        final r = Rect.fromLTWH(x + 2, y + 2, cell - 5, cell - 5);
        if (rng.nextDouble() < .35) {
          canvas
            ..drawRect(Rect.fromLTRB(r.left, r.top, r.center.dx - 1, r.bottom), Paint()..color = color)
            ..drawRect(Rect.fromLTRB(r.center.dx + 1, r.top, r.right, r.center.dy), Paint()..color = color);
        } else {
          canvas.drawRect(r, Paint()..color = color);
        }
      }
    }
    canvas.restore();

    // The canal, then the sea behind the harbour.
    final water = Paint()..color = const Color(0xFF0B1D26);
    final canal = Path()
      ..moveTo(w * .30, h * 1.1)
      ..quadraticBezierTo(w * .37, h * .62, w * .50, h * .46)
      ..quadraticBezierTo(w * .66, h * .28, w * .70, -h * .1);
    canvas
      ..drawPath(
          canal,
          Paint()
            ..color = water.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 24)
      ..drawPath(
          Path()
            ..moveTo(w * .80, -1)
            ..lineTo(w * .86, h * .13)
            ..lineTo(w * .945, h * .17)
            ..lineTo(w * .97, h * .44)
            ..lineTo(w + 1, h * .56)
            ..lineTo(w + 1, -1)
            ..close(),
          water);

    // The way, solid where it has been travelled.
    final ids = LevelId.values;
    for (var i = 0; i + 1 < ids.length; i++) {
      final a = CityMap.places[ids[i]]!, b = CityMap.places[ids[i + 1]]!;
      final from = Offset(a.dx * w, a.dy * h), to = Offset(b.dx * w, b.dy * h), done = won[ids[i]]!;
      final paint = Paint()
        ..color = done ? Look.accent : const Color(0xFF6C757A)
        ..strokeWidth = done ? 4 : 2.5;
      if (done) {
        canvas.drawLine(from, to, paint);
      } else {
        final d = to - from, len = d.distance;
        for (var t = 0.0; t < len; t += 14) {
          canvas.drawLine(from + d * (t / len), from + d * (math.min(t + 7, len) / len), paint);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CityPainter o) => o.won.toString() != won.toString();
}

/// What the player reads before a mission.
class Briefing extends StatelessWidget {
  const Briefing(this.game, {super.key});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final s = game.strings, id = game.level, rules = game.sim.rules, best = game.campaign.best(id);
    Widget row(Glyph icon, Color color, String text) => Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlyphIcon(icon, size: 20, color: color),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: Look.body)),
            ],
          ),
        );
    return SidePanel(
      width: 456,
      footer: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          ActionButton(s.start, Glyph.play, main: true, autofocus: true, onTap: () {
            game.audio?.ui();
            game.startGame();
          }),
          ActionButton(s.map, Glyph.map, onTap: () {
            game.audio?.ui();
            game.openMap();
          }),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(s.levelNumber(id), style: Look.label.copyWith(color: Look.accent)),
          const SizedBox(height: 4),
          Semantics(header: true, child: Text(s.levelName(id), style: Look.title)),
          const SizedBox(height: 10),
          Text(s.story(id), style: Look.body),
          const SizedBox(height: 6),
          row(Glyph.goal, Look.bone, s.mission(id)),
          row(switch (id) { LevelId.hospital => Glyph.runner, LevelId.metro => Glyph.battery, LevelId.market => Glyph.brute, _ => Glyph.danger }, id == LevelId.plant ? Look.toxic : Look.alertText, s.warning(id)),
          for (final k in s.newKinds(id)) row(switch (k) { ZombieKind.blind => Glyph.blind, ZombieKind.stalker => Glyph.stalker, _ => Glyph.screamer }, Look.alertText, s.kindHint(k)),
          if (id == LevelId.quarter) row(Glyph.dog, Look.bone, s.echoHint),
          row(Glyph.star, Look.accent, '${s.starTime(clockText(rules.par))}. ${s.starAccuracy((rules.accuracy * 100).round())}.'),
          if (best != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(children: [Stars(best.stars, label: s.starsOf(best.stars)), const SizedBox(width: 10), Text('${s.best} ${clockText(best.time)}', style: Look.small.copyWith(color: Look.ash))]),
            ),
        ],
      ),
    );
  }
}
