import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../core/quality.dart';
import '../sim/district.dart';
import '../sim/game_sim.dart';
import 'buildings.dart';
import 'effects.dart';
import 'furniture.dart';
import 'levels/harbour_view.dart';
import 'levels/hospital_view.dart';
import 'levels/market_view.dart';
import 'levels/metro_view.dart';
import 'levels/plant_view.dart';
import 'levels/quarter_view.dart';
import 'materials.dart';
import 'mesh_kit.dart';
import 'throwables.dart';
import 'props.dart';
import 'rig.dart';

typedef Shot = (Vector3 from, Vector3 to, Vector3 look);

final Vector4 white = Vector4(1, 1, 1, 1);

class _Lamp {
  _Lamp(this.light, this.node, this.power, this.flicker, this.keep);
  final PointLight light;
  final Node node;
  final double power;
  final double Function(double t) flicker;

  /// Lit on every graphics preset.
  final bool keep;
}

class _Machine {
  _Machine(this.device, this.lamp, this.light, this.item, this.wheel);
  final int device;
  final PhysicallyBasedMaterial lamp;
  final PointLight light;

  /// Something picked up, or a part that turns.
  final Node? item, wheel;
}

/// Draws one level: what every level has (walls, props, machines, crates,
/// supplies, clues, the way out) here, its own scenery in the subclasses.
abstract class DistrictView {
  DistrictView(this.scene, this.m, this.fx, this.district);

  factory DistrictView.of(Scene scene, Materials m, Effects fx, District d) => switch (d.id) {
        LevelId.quarter => QuarterView(scene, m, fx, d),
        LevelId.hospital => HospitalView(scene, m, fx, d),
        LevelId.metro => MetroView(scene, m, fx, d),
        LevelId.market => MarketView(scene, m, fx, d),
        LevelId.plant => PlantView(scene, m, fx, d),
        LevelId.harbour => HarbourView(scene, m, fx, d),
      };

  final Scene scene;
  final Materials m;
  final Effects fx;
  District district;

  /// Everything of this level hangs here, so leaving it is one removal.
  final Node root = Node(name: 'level');

  final List<Node> _crates = [], _grilles = [], _ivy = [];
  final Map<Loot, Node> _loot = {};
  final List<_Lamp> _lamps = [];

  /// Glow in the air: material, colour, strength, flicker.
  final List<(SpriteMaterial, Vector3, double, double Function(double))> _halos = [];
  final List<_Machine> _machines = [];
  late final Node _clues;
  late final PhysicallyBasedMaterial paint, _ammo, _medkit, _battery, _gateGlow;
  late final UnlitMaterial _clue;
  Node? _door;
  PointLight? _doorLight;
  late Placement _doorAt;
  double clock = 0, vision = 0, open = 0;

  // --- what a level provides -------------------------------------------------

  void scenery();

  /// Moves whatever only this level has.
  void animate(double dt, GameSim sim) {}

  /// Slow travelling shots behind the menus and the briefing.
  List<Shot> get shots;

  /// Where the opening shot starts, for a player standing at [p].
  (Vector3 eye, Vector3 look) opening(Vector3 p) {
    final high = Vector3(p.x + 4.5, 15, p.z + 3);
    return (high, (Vector3(0, 2, -6) - high).normalized());
  }

  /// How wet the ground is, 0..1.
  double wetness(GameSim sim) => (sim.rain * 1.5).clamp(0.0, 1.0);

  // --- construction ----------------------------------------------------------

  void add(Node n) => root.add(n);

  double groundAt(double x, double z) => district.groundHeight(x, z);

  PhysicallyBasedMaterial flat(String n, int hex, double rough, {int? glow, double power = 0}) => PhysicallyBasedMaterial()
    ..name = n
    ..baseColorFactor = linear(hex)
    ..roughnessFactor = rough
    ..metallicFactor = 0
    ..emissiveFactor = linear(glow ?? 0)
    ..emissiveStrength = power;

  void build() {
    paint = flat('paint', 0x9a968a, .8)..depthLayer = 1;
    _ammo = flat('ammo', 0x4c5630, .6, glow: 0xffa030, power: .10);
    _medkit = flat('medkit', 0xd8d4c8, .6, glow: 0x9fffb0, power: .08);
    _battery = flat('battery', 0x2c4a63, .5, glow: 0x7fc4ff, power: .25);
    _gateGlow = flat('gateGlow', 0x202020, .8, glow: 0xffd9a0);
    _clue = UnlitMaterial(colorTexture: m.glow)
      ..name = 'clue'
      ..alphaMode = AlphaMode.blend
      ..depthLayer = 2;

    scenery();
    _walls();
    _props();
    _devices();
    _bars();
    _traces();
    for (final c in district.crates) {
      final kit = MeshKit()..at(c.x, groundAt(c.x, c.z), c.z, c.yaw);
      buildCrate(kit, m);
      _crates.add(kit.build('crate', static: false));
      add(_crates.last);
    }
    scene.add(root);
  }

  void dispose() => scene.remove(root);

  /// Flat ground in 10 m squares, so per-light work stays local.
  void ground(MeshKit kit, Material material, double x0, double z0, double x1, double z1, {double y = 0, double tile = 5, double step = 10}) {
    for (var x = x0; x < x1 - .01; x += step) {
      for (var z = z0; z < z1 - .01; z += step) {
        final a = math.min(x + step, x1), b = math.min(z + step, z1);
        kit.quad(material, [Vector3(x, y, b), Vector3(a, y, b), Vector3(a, y, z), Vector3(x, y, z)], [Vector2(x / tile, b / tile), Vector2(a / tile, b / tile), Vector2(a / tile, z / tile), Vector2(x / tile, z / tile)]);
      }
    }
  }

  void ceilingPlane(MeshKit kit, Material material, double x0, double z0, double x1, double z1, double y, {double tile = 4}) {
    for (var x = x0; x < x1 - .01; x += 10) {
      for (var z = z0; z < z1 - .01; z += 10) {
        final a = math.min(x + 10, x1), b = math.min(z + 10, z1);
        kit.quad(material, [Vector3(x, y, z), Vector3(a, y, z), Vector3(a, y, b), Vector3(x, y, b)], [Vector2(x / tile, z / tile), Vector2(a / tile, z / tile), Vector2(a / tile, b / tile), Vector2(x / tile, b / tile)]);
      }
    }
  }

  void _walls() {
    // Grouped in squares of 20 m, so rooms behind the camera are not drawn.
    final kits = <(int, int), MeshKit>{};
    for (final w in district.walls) {
      final x = (w.x0 + w.x1) / 2, z = (w.z0 + w.z1) / 2, dx = w.x1 - w.x0, dz = w.z1 - w.z0;
      final kit = kits.putIfAbsent((x ~/ 20, z ~/ 20), MeshKit.new);
      final surface = switch (w.style) { WallStyle.brick => m.brick, WallStyle.concrete => m.concrete, WallStyle.tile => m.tile, WallStyle.metal => m.rib };
      if (w.style != WallStyle.tile || w.height < 2) {
        kit
          ..tint = linear(w.style == WallStyle.tile ? 0x9aa09a : 0xd9d2c6)
          ..box(surface, x, w.base, z, dx, w.height - w.base, dz, tile: 1.6, bottom: w.base > 0, ground: .6);
        continue;
      }
      // Glazed up to shoulder height, bare plaster above.
      const dado = 1.55;
      if (w.base < dado) {
        kit
          ..tint = linear(wallTint)
          ..box(m.tile, x, w.base, z, dx, dado - w.base, dz, tile: 1.6, ground: .55)
          ..tint = linear(0x2e4a4c)
          ..box(m.plain, x, dado, z, dx + .02, .07, dz + .02);
      }
      final from = math.max(w.base, dado);
      kit
        ..tint = linear(plasterTint)
        ..box(m.concrete, x, from, z, dx, w.height - from, dz, tile: 3.4, bottom: w.base > 0);
    }
    for (final k in kits.values) {
      add(k.build('walls'));
    }
  }

  int get wallTint => 0xd6dad2;
  int get plasterTint => 0xb4b8ae;

  void _props() {
    final kits = <(int, int), MeshKit>{};
    for (final p in district.props) {
      final kit = kits.putIfAbsent((p.x ~/ 20, p.z ~/ 20), MeshKit.new)..at(p.x, groundAt(p.x, p.z), p.z, p.yaw);
      buildProp(kit, m, p);
    }
    for (final (list, make) in <(List<Placement>, void Function(MeshKit, Placement))>[
      (district.cars, (k, c) => buildCar(k, m, c.variant)),
      (district.barriers, (k, _) => buildBarrier(k, m)),
      (district.trees, (k, t) => buildTree(k, m, t.variant)),
    ]) {
      for (final p in list) {
        final kit = kits.putIfAbsent((p.x ~/ 20, p.z ~/ 20), MeshKit.new)..at(p.x, groundAt(p.x, p.z), p.z, p.yaw);
        make(kit, p);
        if (list == district.cars) kit.floor(m.contact, 0, .014, 0, 3.3, 6.2);
      }
    }
    for (final k in kits.values) {
      add(k.build('props'));
    }
  }

  // --- light -----------------------------------------------------------------

  double bad(double t, double seed, double health) {
    // A failing tube: mostly on, with nervous gaps.
    final n = math.sin(t * 13.1 + seed) * math.sin(t * 7.3 + seed * 2.1) * math.sin(t * 1.7 + seed * .7);
    return n > health ? .06 : 1 - .08 * math.sin(t * 90);
  }

  static double steady(double t) => 1;

  /// Lights are listed by importance: a preset keeps the first ones.
  PointLight light(Vector3 at, int hex, double range, double power, double Function(double) flicker, {bool keep = false}) {
    final l = PointLight(color: linear3(hex), range: range);
    final node = Node(name: 'light')
      ..position = at
      ..addComponent(PointLightComponent(l));
    add(node);
    _lamps.add(_Lamp(l, node, power, flicker, keep));
    return l;
  }

  void halo(Vector3 at, int hex, double size, double strength, double Function(double) flicker, {bool cone = false}) {
    final (node, material) = fx.halo(size, cone: cone);
    add(node..position = at);
    _halos.add((material, linear3(hex), strength, flicker));
  }

  void streetLamps(Set<int> lit, {int colour = 0xffc88a, double power = 22}) {
    final kit = MeshKit();
    for (var i = 0; i < district.lamps.length; i++) {
      final l = district.lamps[i];
      kit.at(l.x, groundAt(l.x, l.z), l.z, l.yaw);
      buildLamp(kit, m, lit: lit.contains(i));
      if (!lit.contains(i)) continue;
      double flicker(double t) => bad(t, i * 3.0, i.isEven ? .25 : .75);
      final x = l.x + math.sin(l.yaw) * 1.3, z = l.z + math.cos(l.yaw) * 1.3, y = groundAt(l.x, l.z);
      light(Vector3(x, 5.3, z), colour, 15, power * 1.25, flicker);
      halo(Vector3(x, y + 5.55, z), colour, 2.6, .55, flicker);
      halo(Vector3(x, y + 2.75, z), colour, 5.6, .16, flicker, cone: true);
    }
    add(kit.build('lamps'));
  }

  void fires() {
    final kit = MeshKit();
    for (final f in district.fires) {
      final y = groundAt(f.x, f.z);
      kit.at(f.x, y, f.z);
      buildFireBarrel(kit, m);
      add(fx.fire()..position = Vector3(f.x, y + .84, f.z));
    }
    add(kit.build('barrels'));
  }

  void fireLight(Placement f) {
    double flicker(double t) => .82 + .12 * math.sin(t * 9 + f.x) + .10 * math.sin(t * 23 + f.x * 3);
    final at = Vector3(f.x, groundAt(f.x, f.z) + 1.35, f.z);
    light(at, 0xff8a3a, 10, 11, flicker);
    halo(at, 0xff7a2a, 3.4, .22, flicker);
  }

  // --- streets ---------------------------------------------------------------

  void rubble(MeshKit kit, math.Random rng, double x, double z, double radius, int count) {
    for (var i = 0; i < count; i++) {
      final a = rng.nextDouble() * 6.28, r = math.sqrt(rng.nextDouble()) * radius, s = (.12 + rng.nextDouble() * .42) * (1.2 - r / radius * .7);
      final k = .5 + rng.nextDouble() * .45;
      final px = x + math.sin(a) * r, pz = z + math.cos(a) * r;
      kit
        ..transform = (Matrix4.translationValues(px, groundAt(px, pz) - s * .15, pz)
          ..rotateY(rng.nextDouble() * 6)
          ..rotateX(rng.nextDouble() * .6)
          ..rotateZ(rng.nextDouble() * .6))
        ..tint = Vector4(k, k * .98, k * .95, 1)
        ..box(i % 4 == 0 ? m.brick : m.concrete, 0, 0, 0, s * 1.5, s * .7, s, tile: 1.4);
    }
    kit
      ..reset()
      ..tint = white;
  }

  /// Papers and planks nobody will pick up.
  void litter(MeshKit kit, math.Random rng, int count, double x0, double z0, double x1, double z1) {
    for (var i = 0; i < count; i++) {
      final x = x0 + rng.nextDouble() * (x1 - x0), z = z0 + rng.nextDouble() * (z1 - z0);
      if (district.colliders.any((c) => c.contains(x, z, .15))) continue;
      final k = .25 + rng.nextDouble() * .5;
      kit
        ..at(x, groundAt(x, z), z, rng.nextDouble() * 6)
        ..tint = Vector4(k, k * .96, k * .86, 1);
      if (i % 6 == 0) {
        kit.box(m.concrete, 0, 0, 0, .14 + rng.nextDouble() * .9, .05, .12, tile: 1);
      } else {
        kit.floor(paint, 0, .008, 0, .21, .29);
      }
    }
    kit
      ..reset()
      ..tint = white;
  }

  /// A ruined block per footprint, each its own node.
  void ruins() {
    final rng = math.Random(4);
    for (final b in district.buildings) {
      final kit = MeshKit();
      buildRuin(kit, m, b);
      for (final (x, z) in [(b.x0, b.z1), (b.x1, b.z1), (b.x1, b.z0), (b.x0, b.z0)]) {
        if (x.abs() < 37 && z.abs() < 37 && rng.nextDouble() < .8) rubble(kit, rng, x, z, 1.5, 12);
      }
      add(kit.build('ruin ${b.seed}'));
    }
  }

  /// Concrete quarantine wall with barbed wire, facing [yaw].
  void barricade(MeshKit kit, double x, double z, double yaw, double w, {bool signs = true}) {
    final rng = math.Random((x * 13 + z * 7).round());
    kit.at(x, 0, z, yaw);
    final n = math.max(2, (w / 2.4).round());
    for (var i = 0; i < n; i++) {
      final u = -w / 2 + (i + .5) * w / n, k = .55 + rng.nextDouble() * .3;
      kit
        ..tint = Vector4(k, k * 1.02, k * 1.04, 1)
        ..box(m.concrete, u, 0, rng.nextDouble() * .12 - .35, w / n - .05, 3.7 + rng.nextDouble() * .3, .6, ground: .4);
    }
    kit
      ..tint = white
      ..box(m.hazard, 0, .5, .17, w, .5, .06, tile: .5);
    if (signs && w >= 6) {
      kit
        ..panel(m.quarantineSign, -w * .22, 1.4, .205, 2.9, 1.8)
        ..panel(m.quarantineSign, w * .27, 1.5, .205, 2.4, 1.5);
    }
    // Coils of barbed wire.
    kit.tint = linear(0x555a5c);
    for (var i = 0; i < w * 2; i++) {
      kit.box(m.plain, -w / 2 + i * .5, 4 + (i.isEven ? .28 : 0), -.15 + (i % 4 < 2 ? .14 : -.14), .52, .02, .02, bottom: true);
    }
    kit
      ..reset()
      ..tint = white;
  }

  void skyline() {
    final far = MeshKit();
    buildSkyline(far, m);
    add(far.build('skyline', shadows: false));
    // Something is still burning, far away.
    for (final (x, z, s) in const [(-78.0, -96.0, 13.0), (92.0, 60.0, 10.0)]) {
      add(fx.smokeColumn(rate: 1.6, size: s, height: 34, dark: .03)..position = Vector3(x, 18, z));
    }
  }

  /// Ivy that spreads with the contamination, one mesh per growth stage.
  void vegetation({int creepers = 0, bool Function(double x, double z)? clear}) {
    const stages = 8;
    final rng = math.Random(77);
    final kits = [for (var i = 0; i < stages; i++) MeshKit()];
    final pods = MeshKit();
    for (final b in district.buildings) {
      for (final (origin, dir, normal, length) in [
        (Vector3(b.x0, 0, b.z1), Vector3(1, 0, 0), Vector3(0, 0, 1), b.x1 - b.x0),
        (Vector3(b.x1, 0, b.z0), Vector3(-1, 0, 0), Vector3(0, 0, -1), b.x1 - b.x0),
        (Vector3(b.x1, 0, b.z1), Vector3(0, 0, -1), Vector3(1, 0, 0), b.z1 - b.z0),
        (Vector3(b.x0, 0, b.z0), Vector3(0, 0, 1), Vector3(-1, 0, 0), b.z1 - b.z0),
      ]) {
        final middle = origin + dir * (length / 2);
        if (middle.x.abs() > 38 || middle.z.abs() > 38) continue;
        final vines = (length / 5).round();
        for (var v = 0; v < vines; v++) {
          // Each vine climbs from the pavement, one patch per growth stage.
          var s = rng.nextDouble() * (length - 2) + 1, y = -.35;
          final reach = 3 + rng.nextInt(stages - 2);
          for (var k = 0; k < reach; k++) {
            final size = 1.5 + rng.nextDouble() * .8 - k * .06;
            final foot = origin + dir * s;
            // Keep doors and their signs readable.
            if (clear?.call(foot.x, foot.z) ?? false) break;
            final o = origin + dir * s + normal * (.05 + rng.nextDouble() * .09);
            final roll = rng.nextInt(4);
            final uv = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)];
            final tone = .55 + rng.nextDouble() * .5;
            if (y + size > b.height * .55 + 1) break;
            for (var layer = 0; layer < 2; layer++) {
              final d = dir * (size / 2), lean = normal * (.10 + layer * .16);
              final base = o + dir * (layer * .5 - .25) + normal * (layer * .03);
              kits[k]
                ..tint = Vector4(tone, tone, tone, 1)
                ..quad(m.ivy, [base - d + Vector3(0, y, 0), base + d + Vector3(0, y, 0), base + d + Vector3(0, y + size, 0) + lean, base - d + Vector3(0, y + size, 0) + lean],
                    [for (var i = 0; i < 4; i++) uv[(i + roll + layer) % 4]]);
            }
            s = (s + rng.nextDouble() * 1.6 - .8).clamp(.8, length - .8).toDouble();
            y += size * .62;
          }
          final foot = origin + dir * s + normal * .35;
          if (rng.nextDouble() < .7) this.pods(pods, rng, foot.x, foot.z);
        }
      }
    }
    // Growth creeping out over the ground.
    for (var i = 0; i < creepers; i++) {
      final q = rng.nextInt(4), sx = q.isEven ? 1.0 : -1.0, sz = q < 2 ? 1.0 : -1.0;
      final along = rng.nextBool();
      final x = sx * (along ? 7.6 + rng.nextDouble() * 28 : 7.0 + rng.nextDouble() * 2.4), z = sz * (along ? 6.4 + rng.nextDouble() * 2.2 : 6.6 + rng.nextDouble() * 30);
      final size = .7 + rng.nextDouble() * 1.2, tone = .4 + rng.nextDouble() * .4;
      kits[rng.nextInt(stages)]
        ..tint = Vector4(tone, tone, tone, 1)
        ..at(x, 0, z, rng.nextDouble() * 6)
        ..floor(m.ivy, 0, .115 + i * .0004, 0, size, size)
        ..reset();
    }
    for (var i = 0; i < stages; i++) {
      final n = kits[i].build('ivy $i', shadows: false);
      _ivy.add(n);
      add(n);
    }
    add(pods.build('pods', shadows: false));
  }

  /// Glowing growths at the foot of walls.
  void pods(MeshKit kit, math.Random rng, double x, double z) {
    for (var i = 0; i < 3 + rng.nextInt(4); i++) {
      final r = .04 + rng.nextDouble() * .09, a = rng.nextDouble() * 6.28, d = rng.nextDouble() * .45;
      final px = x + math.sin(a) * d, pz = z + math.cos(a) * d, y = groundAt(px, pz), h = .08 + rng.nextDouble() * .28;
      kit
        ..tint = white
        ..cylinder(m.spores, px, y, pz, r * .35, r * .3, h, sides: 6, cap: false)
        ..cylinder(m.spores, px, y + h, pz, r, r * .75, r * .6, sides: 8, cap: false)
        ..cylinder(m.spores, px, y + h + r * .6, pz, r * .75, .001, r * .5, sides: 8, cap: false);
    }
  }

  // --- the way out and the machines ------------------------------------------

  /// Rolling door that rises when the level can be left. [at] is on the wall.
  void shutter(Placement at, {Sign? sign, Material? picture, bool sandbags = false}) {
    _doorAt = at;
    final y = groundAt(at.x + math.sin(at.yaw), at.z + math.cos(at.yaw));
    final kit = MeshKit()
      ..at(at.x, y, at.z, at.yaw)
      ..tint = linear(0x4c5658)
      ..box(m.metal, -2.25, 0, .12, .4, 3.4, .34)
      ..box(m.metal, 2.25, 0, .12, .4, 3.4, .34)
      ..box(m.metal, 0, 3.1, .12, 4.9, .5, .34, bottom: true)
      ..tint = white
      ..box(_gateGlow, 0, .02, .05, 4.1, 3.08, .02);
    if (district.ceiling == null) {
      kit.box(m.hazard, 0, 3.62, .12, 4.9, .16, .36, tile: .6);
      if (picture != null) kit.panel(picture, 0, 3.95, .12, 4.0, 1.0);
      if (sign != null) buildSign(kit, m, sign, 0, 3.85, .16, 2.4, lit: true);
    } else if (sign != null) {
      buildSign(kit, m, sign, 0, 2.62, .32, 1.1, lit: true);
    }
    if (sandbags) {
      kit.tint = linear(0x7a705a);
      for (var row = 0; row < 3; row++) {
        for (var i = 0; i < 3 - row; i++) {
          for (final s in const [-1.0, 1.0]) {
            kit.roller(m.concrete, s * (2.95 + i * .52 + row * .26), .14 + row * .24, .55, .15, .5, sides: 8);
          }
        }
      }
    }
    kit.reset();
    add(kit.build('gate'));

    final door = MeshKit()..tint = linear(0x6d7470);
    for (var i = 0; i < 10; i++) {
      door.box(m.metal, 0, i * .305, 0, 4.08, .29, i.isEven ? .09 : .06, tile: 1.6, bottom: true);
    }
    door
      ..tint = white
      ..box(m.hazard, 0, .02, .03, 4.08, .26, .07, tile: .5);
    _door = door.build('door', static: false)..rotation = turnY(at.yaw);
    add(_door!);
    _doorLight = light(Vector3(at.x + math.sin(at.yaw) * 1.6, y + 2.2, at.z + math.cos(at.yaw) * 1.6), 0xffd9a0, 11, 0, steady, keep: true);
  }

  void _devices() {
    final kit = MeshKit();
    for (var i = 0; i < district.devices.length; i++) {
      final d = district.devices[i], y = groundAt(d.x, d.z);
      kit.at(d.x, y, d.z, d.yaw);
      final lamp = flat('status', 0x101010, .3);
      final screen = MeshKit()..at(d.x, y, d.z, d.yaw);
      Node? item, wheel;
      Vector3 local(double ahead, double up) => Vector3(d.x + math.sin(d.yaw) * ahead, y + up, d.z + math.cos(d.yaw) * ahead);
      switch (d.kind) {
        case DeviceKind.purifier:
          buildPurifier(kit, m);
          screen
            ..box(lamp, .42, .72, .56, .46, .30, .02)
            ..box(lamp, 0, 1.35, 0, .16, .22, .16);
        case DeviceKind.generator:
          buildDevice(kit, m, d.kind);
          screen
            ..box(lamp, .55, .62, .60, .60, .20, .02)
            ..box(lamp, -.3, 1.54, .3, .14, .16, .14);
        case DeviceKind.winch:
          buildDevice(kit, m, d.kind);
          screen.box(lamp, 0, .52, .26, .30, .12, .02);
          final w = MeshKit()
            ..tint = linear(0xc8a22a)
            ..box(m.metal, 0, -.26, 0, .05, .52, .05)
            ..roller(m.metal, .09, .26, 0, .03, .20, sides: 8);
          wheel = w.build('crank', static: false)
            ..position = Vector3(d.x, y + 1.0, d.z) + Vector3(math.cos(d.yaw), 0, -math.sin(d.yaw)) * .36
            ..rotation = turnY(d.yaw);
        case DeviceKind.valve:
          buildDevice(kit, m, d.kind);
          kit.at(d.x, y, d.z, d.yaw);
          buildSign(kit, m, Sign.values[Sign.valve1.index + i], 0, 1.28, -.02, .80, lit: true);
          screen.box(lamp, .62, 1.16, .12, .12, .12, .05);
          final w = MeshKit();
          buildWheel(w, m);
          wheel = w.build('wheel', static: false)
            ..position = local(.24, .95)
            ..rotation = turnY(d.yaw);
        case DeviceKind.beacon:
          buildDevice(kit, m, d.kind);
          screen.cylinder(lamp, 0, 1.16, 0, .22, .16, .34, sides: 14);
        case DeviceKind.fuse:
          final f = MeshKit()
            ..tint = linear(0xd8d2c0)
            ..roller(m.plain, 0, .30, 0, .085, .34, sides: 14)
            ..tint = linear(0xb8863a)
            ..roller(m.metal, -.20, .30, 0, .095, .10, sides: 14)
            ..roller(m.metal, .20, .30, 0, .095, .10, sides: 14);
          item = f.build('fuse', static: false)..position = Vector3(d.x, y + .62, d.z);
          // A little wall box that lost its cover.
          kit
            ..tint = linear(0x5d666a)
            ..box(m.metal, 0, 0, -.18, .62, .72, .30)
            ..tint = white;
          screen.box(lamp, 0, .50, -.02, .40, .10, .02);
      }
      final lampNode = screen.build('status', shadows: false);
      add(lampNode);
      final glow = PointLight(color: Vector3(1, .1, .05), range: 7);
      add(Node(name: 'status light')
        ..position = local(d.kind == DeviceKind.fuse ? .4 : 1.1, d.kind == DeviceKind.fuse ? 1.1 : 1.7)
        ..addComponent(PointLightComponent(glow)));
      if (item != null) add(item);
      if (wheel != null) add(wheel);
      _machines.add(_Machine(i, lamp, glow, item, wheel));
    }
    kit.reset();
    add(kit.build('machines'));
  }

  void _bars() {
    for (final g in district.grilles) {
      final c = g.collider, along = c.maxX - c.minX > c.maxZ - c.minZ, w = along ? c.maxX - c.minX : c.maxZ - c.minZ;
      final kit = MeshKit()..tint = linear(0x5d5648);
      for (var x = -w / 2 + .12; x < w / 2; x += .26) {
        kit.box(m.metal, x, 0, 0, .05, 3.9, .05);
      }
      for (final y in const [.25, 1.6, 3.0]) {
        kit.box(m.metal, 0, y, 0, w, .09, .08, bottom: true);
      }
      kit.tint = white;
      buildSign(kit, m, Sign.doNotCross, 0, 1.75, .09, 1.5);
      final node = kit.build('grille', static: false)
        ..position = Vector3((c.minX + c.maxX) / 2, 0, (c.minZ + c.maxZ) / 2)
        ..rotation = turnY(along ? 0 : -math.pi / 2);
      _grilles.add(node);
      add(node);
    }
  }

  /// Footprints and stains that only the infection vision reveals.
  void _traces() {
    final kit = MeshKit();
    final rng = math.Random(5);
    for (final path in district.trails) {
      var side = 1.0;
      for (var i = 0; i + 1 < path.length; i++) {
        final (ax, az) = path[i];
        final (bx, bz) = path[i + 1];
        final len = math.sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az)), yaw = math.atan2(bx - ax, bz - az);
        for (var d = 0.0; d < len; d += .62) {
          final x = ax + (bx - ax) * d / len, z = az + (bz - az) * d / len, k = .5 + rng.nextDouble() * .5;
          side = -side;
          kit
            ..at(x, math.max(groundAt(x, z), district.inWater(x, z) ? .37 : 0) + .012, z, yaw + rng.nextDouble() * .3 - .15)
            ..tint = Vector4(k, k, k, 1)
            ..floor(_clue, side * .14, 0, 0, .20, .46);
          if (rng.nextDouble() < .06) kit.floor(_clue, 0, 0, .2, 1.1, 1.3);
        }
      }
    }
    kit.reset();
    _clues = kit.build('clues', shadows: false)..visible = false;
    add(_clues);
  }

  Node _lootNode(Loot l) {
    final kit = MeshKit()..at(l.x, groundAt(l.x, l.z), l.z, l.x);
    switch (l.kind) {
      case LootKind.ammo:
        kit
          ..box(_ammo, 0, 0, 0, .42, .24, .26)
          ..tint = linear(0xd89a20)
          ..box(m.plain, 0, .09, 0, .426, .05, .266)
          ..tint = linear(0x20241a)
          ..box(m.plain, 0, .24, 0, .20, .03, .05);
      case LootKind.medkit:
        kit
          ..box(_medkit, 0, 0, 0, .44, .28, .20)
          ..tint = linear(0x1f7a46)
          ..box(m.plain, 0, .06, 0, .06, .16, .21)
          ..box(m.plain, 0, .11, 0, .16, .06, .211)
          ..tint = linear(0x303030)
          ..box(m.plain, 0, .28, 0, .18, .04, .05);
      case LootKind.battery:
        for (final x in const [-.11, .11]) {
          kit
            ..tint = white
            ..cylinder(_battery, x, 0, 0, .085, .085, .30, sides: 12)
            ..tint = linear(0xc9a24a)
            ..cylinder(m.metal, x, .30, 0, .035, .035, .04, sides: 8)
            ..cylinder(m.metal, x, .20, 0, .088, .088, .05, sides: 12);
        }
      case LootKind.bottle || LootKind.radio || LootKind.flare:
        addThrowable(kit, m, l.kind.thrown!, scale: 1.35);
    }
    return kit.build('loot', static: false);
  }

  // --- each game, each frame -------------------------------------------------

  /// Starts drawing another game in the same level.
  void restart(District next) {
    district = next;
    for (final n in _loot.values) {
      root.remove(n);
    }
    _loot.clear();
    open = 0;
  }

  void applyQuality(Quality q) {
    var i = 0;
    for (final l in _lamps) {
      l.node.visible = l.keep || i++ < q.flickerLights;
    }
  }

  void update(double dt, GameSim sim) {
    clock += dt;
    final c = sim.contamination;
    vision += ((sim.player.vision ? 1 : 0) - vision) * (1 - math.exp(-dt * 6));

    for (final l in _lamps) {
      l.light.intensity = l.power * l.flicker(clock);
    }
    // Wet air shows more of the light.
    final haze = .8 + sim.rain * .7;
    for (final (material, c, strength, flicker) in _halos) {
      final k = strength * haze * flicker(clock);
      material.tint = Vector4(c.x * k, c.y * k, c.z * k, 1);
    }

    // Rain darkens and polishes the road until it mirrors the lights.
    final wet = wetness(sim);
    m.asphalt
      ..roughnessFactor = 1 - wet * .55
      ..baseColorFactor = Vector4(2.9 - wet * 1.0, 2.9 - wet * 1.0, 2.95 - wet * .95, 1);
    m.concrete.roughnessFactor = 1 - wet * .35;

    // Vegetation follows the contamination.
    for (var i = 0; i < _ivy.length; i++) {
      _ivy[i].visible = c > i / _ivy.length * .8 - .08;
    }
    m.spores.emissiveStrength = (.15 + c * c * 3.2) * (.8 + .2 * math.sin(clock * 1.6)) + vision * 1.5;
    m.ivy
      ..emissiveFactor = linear(0x4c8a10)
      ..emissiveStrength = math.max(0, c - .55) * .10;

    _clues.visible = vision > .03;
    _clue.baseColorFactor = Vector4(.35, 1.0, .12, .55 * vision);

    for (final s in _machines) {
      final d = district.devices[s.device], ready = sim.usable(d);
      final blink = d.active ? 1.0 : (d.progress > 0 ? .5 + .5 * math.sin(clock * 18) : .45 + .45 * math.sin(clock * 3));
      final waiting = d.kind == DeviceKind.fuse ? Vector3(1, .62, .16) : Vector3(1, .06, .03);
      final tone = d.active ? Vector3(.12, 1, .32) : (d.progress > 0 ? Vector3(1, .6, .08) : waiting);
      final gone = d.kind == DeviceKind.fuse && d.active;
      s.lamp
        ..emissiveFactor = Vector4(tone.x, tone.y, tone.z, 1)
        ..emissiveStrength = gone ? 0 : (ready || d.active ? (d.active && d.kind == DeviceKind.beacon ? .8 : 1 + blink * (d.active ? 1.6 : 4)) : .5);
      s.light
        ..color = tone
        ..intensity = gone ? 0 : (ready || d.active ? (d.active && d.kind == DeviceKind.beacon ? .7 : 1 + blink * (d.active ? 1.8 : 3.4)) : .4);
      s.item?.visible = !d.active;
      s.item?.rotation = turnY(clock * 1.4);
      if (s.item case final n?) _outline(n, Vector4(1, .75, .2, vision));
      s.wheel?.rotation = turnY(d.yaw) * (d.kind == DeviceKind.winch ? turnX(-d.progress * 22) : turnZ(-d.progress * 14));
    }
    for (var i = 0; i < _grilles.length; i++) {
      final n = _grilles[i], up = n.position.y, target = district.grilles[i].open ? 3.05 : 0.0;
      if ((up - target).abs() > .001) n.position = Vector3(n.position.x, up + (target - up).clamp(-dt * 6, dt * 1.6), n.position.z);
    }

    for (var i = 0; i < _crates.length; i++) {
      _crates[i].visible = !district.crates[i].broken;
    }
    for (final l in district.loot) {
      final node = _loot[l] ??= () {
        final n = _lootNode(l);
        add(n);
        return n;
      }();
      node.visible = !l.taken && (!l.hidden || l.discovered);
      _outline(
          node,
          switch (l.kind) {
            LootKind.ammo => Vector4(1, .62, .1, vision),
            LootKind.medkit => Vector4(.3, 1, .5, vision),
            LootKind.battery => Vector4(.4, .75, 1, vision),
            _ => Vector4(.95, .92, .86, vision),
          });
    }

    open += ((sim.exitOpen ? 1 : 0) - open) * (1 - math.exp(-dt * 1.2));
    if (_door case final n?) {
      n.position = Vector3(_doorAt.x + math.sin(_doorAt.yaw) * .10, groundAt(_doorAt.x + math.sin(_doorAt.yaw), _doorAt.z + math.cos(_doorAt.yaw)) + open * 2.75, _doorAt.z + math.cos(_doorAt.yaw) * .10);
      _gateGlow.emissiveStrength = open * 1.8;
      _doorLight!.intensity = open * 14;
    }
    animate(dt, sim);
  }

  void _outline(Node node, Vector4 color) {
    final on = color.w > .03;
    for (final n in [node, ...node.children]) {
      n.highlightColor = on ? color : null;
    }
  }
}
