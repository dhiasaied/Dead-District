import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../sim/district.dart';
import '../../sim/game_sim.dart';
import '../../sim/levels/hospital.dart';
import '../district_view.dart';
import '../furniture.dart';
import '../materials.dart';
import '../mesh_kit.dart';

/// Level 2: black corridors whose ceiling lights come back sector by sector.
class HospitalView extends DistrictView {
  HospitalView(super.scene, super.m, super.fx, super.district);

  static const _h = Hospital.roof;

  /// Ceiling lamps: x, z and the order in which their sector wakes up.
  static const _tubes = [
    (-14.0, 0.0, 1), (0.0, 0.0, 2), (14.0, 0.0, 3), (26.0, 0.0, 3), (-25.0, 0.0, 0), (0.0, 12.0, 4), (0.0, 23.0, 5), (0.0, -13.0, 2), //
    (-23.0, -13.0, 0), (-9.5, -13.0, 1), (9.5, -13.0, 2), (23.0, -13.0, 3), (-9.5, 9.5, 4), (-23.0, 9.5, 4), (9.5, 9.5, 4), (23.0, 9.5, 4), (-9.5, 23.5, 5), (-23.0, 23.5, 5), (9.5, 23.5, 5), (23.0, 23.5, 5),
  ];
  final List<PhysicallyBasedMaterial> _sectors = [];
  double _power = 0;

  @override
  int get wallTint => 0xc4d2c8;

  @override
  List<Shot> get shots => [
        (Vector3(.6, 1.5, 28), Vector3(.2, 1.6, 20), Vector3(0, 1.5, -10)),
        (Vector3(-26, 1.3, 1.2), Vector3(-19, 1.6, .6), Vector3(10, 1.4, -.4)),
        (Vector3(-5.2, 1.5, 19), Vector3(-7.6, 1.7, 20), Vector3(-12, 1.0, 27)),
      ];

  @override
  (Vector3, Vector3) opening(Vector3 p) => (Vector3(1.9, 2.9, 13), (Vector3(-.4, 1.0, 28) - Vector3(1.9, 2.9, 13)).normalized());

  @override
  double wetness(GameSim sim) => .15;

  /// One sector after the other, each with a nervous start.
  double _on(int sector) {
    final t = _power * 9 - sector * 1.35;
    if (t <= 0) return 0;
    return t < 1.1 ? (math.sin(t * 34) * math.sin(t * 13) > .1 ? 1 : .08) : 1;
  }

  @override
  void scenery() {
    final kit = MeshKit()..tint = white;
    ground(kit, m.floorTile, -30.5, -24.5, 30.5, 30.5, tile: 3.2);
    kit.tint = linear(0x8f938c);
    ceilingPlane(kit, m.concrete, -30.5, -24.5, 30.5, 30.5, _h);
    // Painted lines lead to the generator and to the ambulances.
    for (final (hex, x0, z0, x1, z1) in const [
      (0xc79a2c, -.55, 0.35, -.43, 30.0), (0xc79a2c, -23.6, .35, -.43, .47), (0xc79a2c, -23.6, -8.0, -23.48, .47), //
      (0x3f8a55, -.15, -.15, -.03, 30.0), (0x3f8a55, -.15, -.15, 29.6, -.03),
    ]) {
      kit
        ..tint = linear(hex) * .8
        ..floor(paint, (x0 + x1) / 2, .006, (z0 + z1) / 2, x1 - x0, z1 - z0);
    }
    final rng = math.Random(21);
    litter(kit, rng, 170, -30, -24, 30, 30);
    add(kit.build('floor', shadows: false));

    final lamps = MeshKit();
    for (var i = 0; i < 6; i++) {
      _sectors.add(flat('tube $i', 0xb8bcb4, .5, glow: 0xdfeee6));
    }
    for (final (x, z, s) in _tubes) {
      final corridor = x.abs() < 1 || z.abs() < 1, alongX = z.abs() < 1;
      for (final o in const [-1.6, 1.6]) {
        final px = alongX || !corridor ? x + o : x, pz = alongX || !corridor ? z : z + o;
        lamps
          ..tint = linear(0x7a807c)
          ..box(m.metal, px, _h - .10, pz, alongX || !corridor ? 1.5 : .34, .10, alongX || !corridor ? .34 : 1.5)
          ..tint = white
          ..box(_sectors[s], px, _h - .115, pz, alongX || !corridor ? 1.4 : .24, .02, alongX || !corridor ? .24 : 1.4, bottom: true);
      }
      light(Vector3(x, _h - .5, z), 0xdfeee6, 13, 15, (_) => _on(s));
    }
    // Pipes along the corridors, some hanging.
    for (final (x, z, w, yaw) in const [(-16.5, 2.2, 27.0, 0.0), (16.5, -2.2, 27.0, 0.0), (2.2, 16.5, 27.0, math.pi / 2), (-2.2, -13.5, 21.0, math.pi / 2)]) {
      lamps
        ..at(x, 0, z, yaw)
        ..tint = linear(0x7d8a86)
        ..roller(m.metal, 0, _h - .24, 0, .08, w, sides: 8)
        ..tint = linear(0x9a4a30)
        ..roller(m.metal, 0, _h - .42, .02, .05, w, sides: 8);
    }
    // Fallen ceiling panels.
    for (final (x, z) in const [(-1.4, 10.0), (12.0, 1.0), (-21.0, .8), (1.0, -17.0), (-20.0, 23.0), (21.0, 7.0)]) {
      for (var i = 0; i < 3; i++) {
        lamps
          ..transform = (Matrix4.translationValues(x + rng.nextDouble(), .04 + i * .05, z + rng.nextDouble())
            ..rotateY(rng.nextDouble() * 6)
            ..rotateX(rng.nextDouble() * .22))
          ..tint = linear(0xa9aca2)
          ..box(m.concrete, 0, 0, 0, 1.15, .03, .58, tile: 2, bottom: true);
      }
    }
    lamps.reset();
    void wall(Sign s, double x, double z, double yaw, double w, {bool lit = false, double y = 2.5}) {
      lamps.at(x, 0, z, yaw);
      buildSign(lamps, m, s, 0, y, .06, w, lit: lit);
    }

    wall(Sign.hospital, -8.6, 30.32, math.pi, 2.4, y: 1.8);
    wall(Sign.wardA, -2.33, 20.2, math.pi / 2, 1.2);
    wall(Sign.wardB, 2.33, 22.2, -math.pi / 2, 1.2);
    wall(Sign.generator, -21.2, -2.33, 0, 1.4);
    wall(Sign.surgery, -8.2, -2.33, 0, 1.3);
    wall(Sign.emergency, 12.8, 2.33, math.pi, 1.4);
    wall(Sign.exit, 4.4, -2.33, 0, 1.1, lit: true);
    wall(Sign.exit, 20.0, -2.33, 0, 1.1, lit: true);
    wall(Sign.generator, -25, -24.32, 0, 1.2, y: 2.2);
    lamps.reset();
    add(lamps.build('fittings'));

    // The only light before the power: two emergency lamps and the exit.
    light(Vector3(4.4, 2.5, -1.6), 0x46c878, 7, 2.6, DistrictView.steady, keep: true);
    light(Vector3(20, 2.5, -1.6), 0x46c878, 7, 2.6, DistrictView.steady, keep: true);
    light(Vector3(0, 2.8, 27), 0xb9d2dc, 9, 5, (t) => bad(t, 2, .12), keep: true);
    shutter(const Placement(30.32, 0, -math.pi / 2), sign: Sign.emergency);
  }

  @override
  void animate(double dt, GameSim sim) {
    _power = sim.power;
    for (var i = 0; i < _sectors.length; i++) {
      _sectors[i].emissiveStrength = _on(i) * 4;
    }
  }
}
