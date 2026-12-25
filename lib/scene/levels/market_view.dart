import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import '../../sim/game_sim.dart';
import '../../sim/levels/market.dart';
import '../district_view.dart';
import '../furniture.dart';
import '../materials.dart';
import '../mesh_kit.dart';

/// Level 4: stalls under a torn roof, in the morning mist.
class MarketView extends DistrictView {
  MarketView(super.scene, super.m, super.fx, super.district);

  @override
  List<Shot> get shots => [
        (Vector3(3.2, 1.5, 30), Vector3(1.2, 1.8, 24), Vector3(-3, 2.2, 0)),
        (Vector3(-13, 1.5, 1.6), Vector3(-6, 1.7, 1.2), Vector3(14, 1.6, -1)),
        (Vector3(2.6, 2.2, 34.4), Vector3(4.6, 2.0, 35.6), Vector3(10.6, 1.4, 31)),
      ];

  @override
  void scenery() {
    final kit = MeshKit();
    ground(kit, m.asphalt, -50, -50, 50, 50);
    kit
      ..tint = linear(0xa9a59a)
      ..box(m.concrete, 0, 0, -.5, 31, .03, 30, tile: 3);
    litter(kit, math.Random(14), 260, -33, -32, 33, 37);
    // Crushed fruit and straw between the stalls.
    final rng = math.Random(15);
    for (var i = 0; i < 120; i++) {
      final x = rng.nextDouble() * 60 - 30, z = rng.nextDouble() * 62 - 30;
      if (district.colliders.any((c) => c.contains(x, z, .1))) continue;
      kit
        ..at(x, .032, z, rng.nextDouble() * 6)
        ..tint = linear(const [0x8f7a3e, 0x6d3a24, 0x55622f][i % 3]) * (.5 + rng.nextDouble() * .5)
        ..floor(paint, 0, 0, 0, .10 + rng.nextDouble() * .5, .05 + rng.nextDouble() * .16);
    }
    kit
      ..reset()
      ..tint = white;
    add(kit.build('ground', shadows: false));
    ruins();
    skyline();
    fires();
    district.fires.forEach(fireLight);
    streetLamps(const {0, 2});
    vegetation();
    _roof();
    _edges();

    // Lamps in the truck and a flare beside it.
    light(Vector3(6.4, 2.4, 32.4), 0xffd9a0, 10, 8, DistrictView.steady, keep: true);
    light(Vector3(2.4, .5, 30.4), 0x6fe36a, 9, 6, (t) => .7 + .2 * math.sin(t * 17) + .1 * math.sin(t * 41), keep: true);
    add(fx.coloured(0x6fae5a, rate: 6, size: .9, height: 7)..position = Vector3(2.4, .1, 30.4));
  }

  void _roof() {
    final roof = MeshKit();
    final rng = math.Random(18);
    // Two pitches of sheet metal, with holes where the light falls in.
    const ridge = 7.6, eave = 5.0, half = 15.5;
    for (var i = 0; i < 12; i++) {
      final z0 = -15.0 + i * 2.45, z1 = z0 + 2.45;
      for (final s in const [-1.0, 1.0]) {
        for (var k = 0; k < 4; k++) {
          if (rng.nextDouble() < .24) continue;
          final a = k / 4, b = (k + 1) / 4, sag = rng.nextDouble() * .12;
          Vector3 v(double t, double z) => Vector3(s * half * t, ridge + (eave - ridge) * t - sag, z);
          final tone = .5 + rng.nextDouble() * .4;
          roof.tint = Vector4(tone, tone * .97, tone * .9, 1);
          final p = [v(a, z0), v(a, z1), v(b, z1), v(b, z0)];
          final uv = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1.6), Vector2(0, 1.6)];
          roof.quad(m.rib, s > 0 ? p : p.reversed.toList(), s > 0 ? uv : uv.reversed.toList());
          final under = [for (final q in s > 0 ? p.reversed : p) q - Vector3(0, .03, 0)];
          roof
            ..tint = Vector4(tone * .6, tone * .58, tone * .55, 1)
            ..quad(m.rib, under, s > 0 ? uv.reversed.toList() : uv);
        }
      }
    }
    roof.tint = linear(0x3f4a45);
    for (final z in const [-13.0, 0.0, 12.0]) {
      roof.box(m.metal, 0, 4.86, z, 31, .22, .16, bottom: true);
      for (var x = -13.0; x <= 13; x += 2.6) {
        final top = ridge + (eave - ridge) * (x.abs() / half) - .1;
        roof.box(m.metal, x, 5.05, z, .07, top - 5.05, .07);
      }
    }
    for (final x in const [-13.0, -4.5, 4.5, 13.0]) {
      roof.box(m.metal, x, 4.9, -.5, .14, .16, 27, bottom: true);
    }
    // Strings of dead bulbs, a few still lit.
    for (final z in const [-6.2, 1.2, 7.4]) {
      for (var i = 0; i <= 26; i++) {
        final x = -13 + i.toDouble(), y = 3.75 - .30 * math.sin(((x + 13) % 8.6) / 8.6 * math.pi);
        roof
          ..tint = linear(0x15181a)
          ..box(m.plain, x, y, z, 1.02, .025, .025, bottom: true);
        if (i % 2 == 0) {
          final on = (i * 5 + z.round()) % 7 == 0;
          roof
            ..tint = on ? white : linear(0x6d6a5c)
            ..cylinder(on ? m.lampGlass : m.glass, x, y - .13, z, .03, .055, .12, sides: 7);
        }
      }
    }
    roof
      ..at(0, 0, 14.9)
      ..tint = white;
    buildSign(roof, m, Sign.market, 0, 3.35, .2, 3.8);
    roof.at(0, 0, -15.6, math.pi);
    buildSign(roof, m, Sign.market, 0, 3.35, .2, 3.8);
    roof.reset();
    add(roof.build('roof'));
    light(Vector3(-6, 3.4, 1.2), 0xffc88a, 10, 7, (t) => bad(t, 3, .5));
    light(Vector3(8, 3.4, 7.4), 0xffc88a, 10, 7, (t) => bad(t, 9, .6));
  }

  void _edges() {
    final kit = MeshKit();
    for (final (x, z, yaw, w) in const [(-10.5, -34.2, 0.0, 3.4), (15.5, -34.2, 0.0, 3.4), (-33.4, 0.0, math.pi / 2, 8.4), (35.2, -8.5, -math.pi / 2, 3.4), (35.2, 21.5, -math.pi / 2, 3.4), (-34.6, 33.5, math.pi / 2, 3.4), (1.0, 38.7, math.pi, 28.0)]) {
      barricade(kit, x, z, yaw, w);
    }
    // Tarpaulins stretched over the outer lanes.
    for (final (x, z, w, d, hex, stripe) in const [(-20.0, 3.0, 6.0, 5.0, 0x7a6a4a, 0), (19.6, 11.6, 6.5, 5.0, 0x3f5a5c, 0x8a8f84), (4.0, 17.4, 7.0, 4.0, 0x8c3a2c, 0xb8ac90), (-3.0, -16.6, 7.0, 3.6, 0x4f6a3c, 0)]) {
      buildCloth(kit, m, [Vector3(x - w / 2, 3.6, z - d / 2), Vector3(x + w / 2, 3.9, z - d / 2), Vector3(x + w / 2, 3.5, z + d / 2), Vector3(x - w / 2, 3.8, z + d / 2)], hex, sag: .5, stripe: stripe);
      kit.tint = linear(0x4b3a2a);
      for (final (px, pz, h) in [(x - w / 2, z - d / 2, 3.6), (x + w / 2, z - d / 2, 3.9), (x + w / 2, z + d / 2, 3.5), (x - w / 2, z + d / 2, 3.8)]) {
        if (district.colliders.any((c) => c.contains(px, pz, .1))) continue;
        kit.cylinder(m.plain, px, 0, pz, .05, .04, h, sides: 6);
      }
    }
    kit.tint = white;
    kit.at(-23.6, 0, -20.33);
    buildSign(kit, m, Sign.fish, 0, 2.5, .06, 1.5);
    kit.at(-29.4, 0, 21.68);
    buildSign(kit, m, Sign.bread, 0, 2.6, .06, 1.5);
    kit.at(Market.truck.x - 1.6, 0, 31.05, math.pi);
    buildSign(kit, m, Sign.evacuation, 0, 1.75, .08, 1.7, lit: true);
    kit.reset();
    add(kit.build('edges'));
  }

  @override
  void animate(double dt, GameSim sim) {}
}
