import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../sim/district.dart';
import '../../sim/game_sim.dart';
import '../district_view.dart';
import '../furniture.dart';
import '../materials.dart';
import '../mesh_kit.dart';

/// Level 5: tanks and pipes, and a green breath at every open valve.
class PlantView extends DistrictView {
  PlantView(super.scene, super.m, super.fx, super.district);

  final List<Node> _steam = [];
  late final PhysicallyBasedMaterial _acid;

  @override
  List<Shot> get shots => [
        (Vector3(3, 1.6, 33), Vector3(1, 2.0, 27), Vector3(-6, 4, 0)),
        (Vector3(-27, 1.4, 9), Vector3(-27.6, 1.7, 5.4), Vector3(-20, 3, -14)),
        (Vector3(26.4, 1.6, 17), Vector3(27, 1.8, 13), Vector3(20, 3, -8)),
      ];

  @override
  void scenery() {
    _acid = flat('acid', 0x33470f, .06, glow: 0x9be34a, power: .1)..depthLayer = 1;
    final kit = MeshKit();
    ground(kit, m.asphalt, -50, -50, 50, 50);
    kit.tint = linear(0xa4a8a6);
    for (final (x, z, w, d) in const [(-21.0, -8.5, 13.0, 31.0), (21.0, -4.0, 13.0, 33.0), (0.0, -.5, 15.0, 14.0)]) {
      kit.box(m.concrete, x, 0, z, w, .03, d, tile: 4);
    }
    // Leaks spreading from the vats.
    final rng = math.Random(52);
    for (final (x, z) in const [(12.6, -1.4), (-12.8, 3.6), (6.6, -22.4), (-27.6, -25.0), (27.4, -23.4), (27.6, 12.4), (-27.6, 9.6)]) {
      for (var i = 0; i < 6; i++) {
        final r = .35 + rng.nextDouble() * .8, a = rng.nextDouble() * 6.28, px = x + math.sin(a) * .9, pz = z + math.cos(a) * .9;
        kit
          ..tint = white
          ..cylinder(_acid, px, .034 + i * .001, pz, r, r, .001, sides: 24);
      }
    }
    litter(kit, rng, 180, -35, -33, 35, 33);
    // Yellow lanes around the control house.
    kit.tint = linear(0xb8902e) * .8;
    for (var x = -30.0; x < 31; x += 2.4) {
      if (rng.nextDouble() < .8) {
        kit
          ..floor(paint, x, .036, 9.6, 1.5, .14)
          ..floor(paint, x, .036, -9.4, 1.5, .14);
      }
    }
    add(kit.build('ground', shadows: false));
    ruins();
    skyline();
    fires();
    vegetation();
    streetLamps(const {0, 1, 3, 5}, colour: 0xe8d8a0);
    district.fires.forEach(fireLight);
    _bridges();
    _edges();
    for (final d in district.devices) {
      final at = Vector3(d.x + math.sin(d.yaw) * .3, 1.2, d.z + math.cos(d.yaw) * .3);
      final n = fx.coloured(0x8fd04a, rate: 14, size: 1.1, height: 4.5, spread: .5)..position = at;
      _steam.add(n);
      add(n);
      light(at + Vector3(0, 1.4, 0), 0x8fe04a, 9, 5, (t) => d.active ? 0 : .8 + .2 * math.sin(t * 6 + d.x), keep: true);
    }
    shutter(const Placement(0, -38.3, 0), sign: Sign.northGate);
  }

  @override
  void restart(District next) {
    super.restart(next);
    for (final n in _steam) {
      n.visible = true;
    }
  }

  void _bridges() {
    final kit = MeshKit();
    // Pipe bridges overhead, on trestles.
    for (final (x, z, yaw, w) in const [(0.0, 11.6, 0.0, 62.0), (0.0, -11.4, 0.0, 62.0), (-14.6, 0.0, math.pi / 2, 24.0), (14.6, -1.0, math.pi / 2, 26.0)]) {
      kit.at(x, 0, z, yaw);
      for (final (y, o, r, hex) in const [(5.2, -.45, .22, 0x8c9a94), (5.2, .10, .16, 0xb8902e), (5.2, .55, .20, 0x6f3a26), (5.75, -.1, .14, 0x5f7a80)]) {
        kit
          ..tint = linear(hex)
          ..roller(m.metal, 0, y, o, r, w, sides: 10);
      }
      kit.tint = linear(0x4a5052);
      for (var u = -w / 2 + 3; u < w / 2; u += 8) {
        kit.box(m.metal, u, 4.86, 0, .16, .14, 1.6, bottom: true);
        for (final o in const [-.75, .75]) {
          final px = x + math.cos(yaw) * u + math.sin(yaw) * o, pz = z - math.sin(yaw) * u + math.cos(yaw) * o;
          if (district.colliders.any((c) => c.contains(px, pz, .1))) continue;
          kit.box(m.metal, u, 0, o, .13, 4.9, .13);
        }
      }
    }
    // Chimneys beyond the wall.
    for (final (x, z, h) in const [(-52.0, -30.0, 34.0), (-58.0, -18.0, 26.0), (55.0, -22.0, 38.0)]) {
      kit
        ..reset()
        ..tint = linear(0x8d8a82)
        ..cylinder(m.concrete, x, 0, z, 2.6, 1.7, h, sides: 18, tile: 6)
        ..tint = linear(0x8c2f22)
        ..cylinder(m.concrete, x, h - 5, z, 1.95, 1.85, 2, sides: 18, cap: false);
      add(fx.coloured(0x5d6a3a, rate: 1.4, size: 9, height: 26)..position = Vector3(x, h, z));
    }
    kit
      ..reset()
      ..tint = white
      ..at(0, 0, 5.02);
    buildSign(kit, m, Sign.toxic, 0, 3.0, .1, 3.0);
    kit.reset();
    add(kit.build('bridges'));
  }

  void _edges() {
    final kit = MeshKit();
    for (final s in const [-1.0, 1.0]) {
      // Sheet metal fence along the sides.
      for (var i = 0; i < 17; i++) {
        final z = -32 + i * 4.0, k = .5 + ((i * 37) % 10) * .03;
        kit
          ..tint = Vector4(k, k * 1.02, k * .98, 1)
          ..box(m.rib, s * 36.6, 0, z, .16, 3.8, 3.96, tile: 2.4, ground: .5)
          ..tint = linear(0x4a5052)
          ..box(m.metal, s * 36.4, 0, z - 2, .12, 4.0, .12);
      }
    }
    kit.tint = white;
    barricade(kit, 0, 38.6, math.pi, 16);
    // The north wall, on both sides of the gate.
    for (final x in const [-5.4, 5.4]) {
      barricade(kit, x, -38.5, 0, 5.4, signs: false);
    }
    add(kit.build('edges'));
  }

  @override
  void animate(double dt, GameSim sim) {
    for (var i = 0; i < _steam.length; i++) {
      final d = district.devices[i];
      _steam[i].visible = !d.active;
      if (!d.active && d.progress > 0) _steam[i].scale = Vector3.all(1 - d.progress * .7);
      if (d.progress == 0) _steam[i].scale = Vector3.all(1);
    }
    _acid.emissiveStrength = .09 + .03 * math.sin(clock * 1.3);
  }
}
