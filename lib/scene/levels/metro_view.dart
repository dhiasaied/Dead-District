import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../sim/district.dart';
import '../../sim/game_sim.dart';
import '../../sim/levels/metro.dart';
import '../district_view.dart';
import '../furniture.dart';
import '../materials.dart';
import '../mesh_kit.dart';

/// Level 3: black water between two platforms.
class MetroView extends DistrictView {
  MetroView(super.scene, super.m, super.fx, super.district);

  @override
  int get wallTint => 0xb9c2b8;
  @override
  int get plasterTint => 0x80867f;

  @override
  List<Shot> get shots => [
        (Vector3(-30, 2.2, 21.5), Vector3(-24, 1.8, 21), Vector3(-4, 1.3, 16)),
        (Vector3(1, 1.3, 13.4), Vector3(4.5, 1.6, 13), Vector3(24, 1.2, 17)),
        (Vector3(20, 1.4, -26.5), Vector3(12, 1.8, -27), Vector3(-20, 1.2, -24)),
      ];

  @override
  (Vector3, Vector3) opening(Vector3 p) => (Vector3(-15, 3.2, 17), (Vector3(-31, 1.6, 27) - Vector3(-15, 3.2, 17)).normalized());

  @override
  double wetness(GameSim sim) => .9;

  @override
  void scenery() {
    const p = Metro.platform, w = Metro.workshop, h = Metro.roof;
    final kit = MeshKit()..tint = linear(0x6d7370);
    // Track beds, under water.
    ground(kit, m.concrete, -36.5, 11.5, 29.5, 20.5);
    ground(kit, m.concrete, 20.5, -28.5, 29.5, 11.5);
    ground(kit, m.concrete, -36.5, -28.5, 22.5, -19.5);
    void slope(double x0, double z0, double x1, double z1, double y00, double y10, double y11, double y01) =>
        kit.quad(m.floorTile, [Vector3(x0, y01, z1), Vector3(x1, y11, z1), Vector3(x1, y10, z0), Vector3(x0, y00, z0)], [Vector2(x0 / 3, z1 / 3), Vector2(x1 / 3, z1 / 3), Vector2(x1 / 3, z0 / 3), Vector2(x0 / 3, z0 / 3)]);
    kit.tint = Vector4(1.5, 1.5, 1.5, 1);
    ground(kit, m.floorTile, -36.5, 20.5, -8.5, 35.5, y: p, tile: 3);
    slope(-8.5, 20.5, -4.5, 26.5, 0, 0, p, p);
    slope(-8.5, 26.5, -4.5, 35.5, p, p, p, p);
    ground(kit, m.floorTile, -36.5, -37.5, 18.5, -28.5, y: p, tile: 3);
    slope(18.5, -34.5, 22.5, -28.5, p, p, 0, 0);
    slope(18.5, -37.5, 22.5, -34.5, p, p, p, p);
    // Workshops, each with a ramp at its door.
    slope(2.5, 9, 18.5, 11.5, w, w, 0, 0);
    slope(2.5, 1.5, 18.5, 9, w, w, w, w);
    slope(18, -13.5, 20.5, -1.5, w, 0, 0, w);
    slope(4.5, -13.5, 18, -1.5, w, w, w, w);
    slope(29.5, -.5, 32, 9.5, 0, w, w, 0);
    slope(32, -.5, 38.5, 9.5, w, w, w, w);
    // The yellow line nobody crosses.
    kit
      ..tint = linear(0xc79a2c)
      ..floor(paint, -22.5, p + .006, 21.25, 28, .22)
      ..floor(paint, -9, p + .006, -29.25, 55, .22);
    litter(kit, math.Random(33), 120, -36, 21, -9, 35);
    litter(kit, math.Random(34), 120, -36, -37, 18, -29);
    kit.tint = linear(0x5a5f5c);
    for (final (x0, z0, x1, z1) in const [(-36.5, 11.5, -4.5, 35.5), (-4.5, 11.5, 29.5, 20.5), (2.5, 1.5, 18.5, 11.5), (20.5, -28.5, 29.5, 11.5), (29.5, -.5, 38.5, 9.5), (4.5, -13.5, 20.5, -1.5), (-36.5, -37.5, 22.5, -19.5)]) {
      ceilingPlane(kit, m.concrete, x0, z0, x1, z1, h);
    }
    add(kit.build('floors', shadows: false));

    final over = MeshKit();
    // Ribs of the vault and cables on the walls.
    for (var x = -34.0; x < 29; x += 5) {
      over
        ..tint = linear(0x4b504e)
        ..box(m.concrete, x, h - .38, x < -4 ? 23.5 : 16, .5, .38, x < -4 ? 24 : 9, bottom: true);
      if (x < 22) over.box(m.concrete, x, h - .38, -28.5, .5, .38, 18, bottom: true);
    }
    for (var z = -17.0; z < 11; z += 5) {
      over.box(m.concrete, 25, h - .38, z, 9, .38, .5, bottom: true);
    }
    for (final (x, z, yaw, w) in const [(-3.5, 11.75, 0.0, 65.0), (20.75, -4.0, math.pi / 2, 29.0), (-8.0, -19.75, 0.0, 56.0)]) {
      over.at(x, 0, z, yaw);
      for (var i = 0; i < 4; i++) {
        over
          ..tint = linear(const [0x1d2022, 0x2c3032, 0x4a2a20, 0x1d2022][i])
          ..roller(m.plain, 0, 2.55 + i * .12, .06, .035, w, sides: 6);
      }
    }
    over.reset();
    void sign(Sign s, double x, double y, double z, double yaw, double w, {bool lit = false}) {
      over.at(x, 0, z, yaw);
      buildSign(over, m, s, 0, y, .06, w, lit: lit);
    }

    for (final x in const [-32.0, -23.0, -14.0]) {
      sign(Sign.canal, x, p + 1.75, 35.33, math.pi, 2.2, lit: x == -23.0);
    }
    for (final x in const [-26.0, -12.0, 2.0, 13.0]) {
      sign(Sign.arsenal, x, p + 1.75, -37.33, 0, 2.2, lit: x == 2.0);
    }
    sign(Sign.line3, -36.33, p + 1.7, 31, math.pi / 2, 1.8);
    sign(Sign.pumpRoom, 13.4, 2.5, 11.68, 0, 1.4, lit: true);
    sign(Sign.pumpRoom, 20.68, 2.5, -3.6, math.pi / 2, 1.4, lit: true);
    sign(Sign.exitLeft, -24, 2.9, -30, math.pi / 2, 1.3, lit: true);
    over.at(-24, 0, -30.1);
    over
      ..reset()
      ..tint = white;
    // Things adrift.
    final rng = math.Random(9);
    for (var i = 0; i < 34; i++) {
      final a = rng.nextInt(3);
      final x = a == 0 ? -34 + rng.nextDouble() * 60 : (a == 1 ? 21.5 + rng.nextDouble() * 7 : -34 + rng.nextDouble() * 54), z = a == 0 ? 12.5 + rng.nextDouble() * 7 : (a == 1 ? -18 + rng.nextDouble() * 28 : -27.5 + rng.nextDouble() * 7);
      if (district.colliders.any((c) => c.contains(x, z, .4))) continue;
      over
        ..at(x, .30, z, rng.nextDouble() * 6)
        ..tint = linear(const [0x5b4631, 0x3a4a4e, 0x6a6558, 0x5b2f24][i % 4]);
      i % 3 == 0 ? over.box(m.plain, 0, 0, 0, .9 + rng.nextDouble(), .09, .16) : over.box(m.plain, 0, -.05, 0, .24, .16, .34);
    }
    over.reset();
    add(over.build('vault'));

    final water = MeshKit()..tint = white;
    for (final (x0, z0, x1, z1) in const [(-36.5, 11.5, 29.5, 27.0), (20.5, -28.5, 38.5, 11.5), (2.5, 8.5, 18.5, 11.5), (17.0, -13.5, 20.5, -1.5), (-36.5, -34.5, 22.5, -19.5)]) {
      ground(water, m.water, x0, z0, x1, z1, y: Metro.waterLevel, tile: 3.5, step: 12);
    }
    add(water.build('water', shadows: false));

    light(Vector3(-23, 3.2, 31), 0xbfd6dc, 13, 9, (t) => bad(t, 1, .10), keep: true);
    light(Vector3(18, 3.0, 14), 0xff3a24, 10, 4, (t) => .6 + .4 * math.sin(t * 2.2), keep: true);
    light(Vector3(24, 3.0, -12), 0xff3a24, 10, 4, (t) => .6 + .4 * math.sin(t * 2.2 + 2), keep: true);
    light(Vector3(2, 3.2, -34), 0xbfd6dc, 13, 9, (t) => bad(t, 5, .05));
    light(Vector3(10.5, 3.2, 6), 0xffc88a, 9, 6, (t) => bad(t, 8, .3));
    light(Vector3(12, 3.2, -7), 0xffc88a, 9, 6, (t) => bad(t, 11, .3));
    shutter(const Placement(-36.32, -33, math.pi / 2), sign: Sign.exit);
  }

  @override
  void animate(double dt, GameSim sim) {
    // Slow drift, livelier around whoever wades.
    final stir = sim.player.inWater ? sim.player.speed * .05 : 0.0;
    m.water
      ..normalTextureTransform = TextureTransform(offset: Vector2(math.sin(clock * .13) * .25, clock * .018))
      ..normalScale = .16 + stir
      ..roughnessFactor = .05
      ..baseColorFactor = linear(0x0a1413, .80);
  }
}
