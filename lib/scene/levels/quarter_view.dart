import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import '../../sim/district.dart';
import '../../sim/game_sim.dart';
import '../../sim/levels/quarter.dart';
import '../buildings.dart';
import '../district_view.dart';
import '../materials.dart';
import '../mesh_kit.dart';
import '../props.dart';

/// Level 1: the crossing, the hotel, the fuel station and the shelter.
class QuarterView extends DistrictView {
  QuarterView(super.scene, super.m, super.fx, super.district);

  @override
  List<Shot> get shots => [
        (Vector3(2.6, 1.5, 35.5), Vector3(2.0, 2.0, 30.5), Vector3(-1.5, 2.6, 0)),
        (Vector3(8.2, 1.1, -3.0), Vector3(5.8, 1.5, -5.5), Vector3(-10, 5.2, -15)),
        (Vector3(23.6, 1.4, 11.2), Vector3(20.4, 1.7, 11.8), Vector3(18, 2.2, 24)),
        (Vector3(-1.8, 2.6, 21), Vector3(-2.6, 1.9, 18.6), Vector3(-11, 2.2, 15.6)),
      ];

  @override
  void scenery() {
    _ground();
    ruins();
    _street();
    skyline();
    _wrecks();
    fires();
    district.fires.take(2).forEach(fireLight);
    // Neon, then street lamps, then the remaining fires.
    light(Vector3(-8.7, 6.6, -14), 0xff2a1c, 13, 16, _hotel);
    light(Vector3(8.8, 4.0, -14.5), 0x38ff78, 10, 7, _pharmacy);
    streetLamps(const {1, 4, 5});
    district.fires.skip(2).forEach(fireLight);
    shutter(const Placement(-10, 16.5, math.pi / 2), picture: m.shelterSign, sandbags: true);
    vegetation(creepers: 90, clear: (x, z) => (x - Quarter.gate.x).abs() < .5 && (z - Quarter.gate.z).abs() < 4.2);
  }

  double _hotel(double t) => bad(t, 1.2, .22);
  double _pharmacy(double t) => bad(t, 4.4, .5);

  @override
  void animate(double dt, GameSim sim) {
    m.hotelSign.emissiveStrength = .2 + 4.8 * _hotel(clock);
    m.pharmacySign.emissiveStrength = .15 + 2.6 * _pharmacy(clock);
  }

  void _ground() {
    final kit = MeshKit();
    ground(kit, m.asphalt, -50, -50, 50, 50);
    // Raised pavements and yards, one slab per quadrant, with a kerb.
    for (final sx in const [-1.0, 1.0]) {
      for (final sz in const [-1.0, 1.0]) {
        const x0 = 7.2, x1 = 41.0, z0 = 6.2, z1 = 41.0;
        kit
          ..tint = linear(0xb9bcbe)
          ..box(m.concrete, sx * (x0 + x1) / 2, 0, sz * (z0 + z1) / 2, x1 - x0, .08, z1 - z0, tile: 4, ground: .6)
          ..tint = linear(0xd9d6cc)
          ..box(m.concrete, sx * (x0 - .1), 0, sz * (z0 + z1) / 2 - sz * .1, .22, .11, z1 - z0 + .2, tile: 1.5, ground: .6)
          ..box(m.concrete, sx * ((x0 + x1) / 2 + .01), 0, sz * (z0 - .1), x1 - x0, .11, .22, tile: 1.5, ground: .6);
      }
    }
    // Worn road markings.
    final rng = math.Random(12);
    void mark(double x, double z, double w, double d) {
      if (rng.nextDouble() < .18) return;
      final k = .45 + rng.nextDouble() * .5;
      kit
        ..tint = Vector4(k, k, k, 1)
        ..floor(paint, x, .006, z, w, d);
    }

    for (var t = -36.0; t <= 36; t += 4) {
      if (t.abs() > 11) mark(0, t, .16, 2.1);
      if (t.abs() > 12) mark(t, 0, 2.1, .16);
    }
    for (var i = -6; i <= 6; i++) {
      for (final s in const [-1.0, 1.0]) {
        mark(i * 1.02, s * 8.4, .5, 2.4);
        if (i.abs() < 6) mark(s * 9.4, i * .98, 2.4, .5);
      }
    }
    litter(kit, rng, 220, -38, -38, 38, 38);
    add(kit.build('ground', shadows: false));
  }

  void _street() {
    final rng = math.Random(4), kit = MeshKit();
    // Fuel station: shop and canopy.
    buildRuin(kit, m, Quarter.kiosk);
    const c = Quarter.canopy;
    for (final p in Quarter.canopyPillars) {
      kit
        ..tint = linear(0xa8a59a)
        ..box(m.metal, p.x, 0, p.z, .42, c.y, .42, ground: .5);
    }
    kit
      ..tint = linear(0xb0aca0)
      ..box(m.metal, (c.x0 + c.x1) / 2, c.y, (c.z0 + c.z1) / 2, c.x1 - c.x0, .55, c.z1 - c.z0, bottom: true)
      ..tint = linear(0x8c2a1e)
      ..box(m.metal, (c.x0 + c.x1) / 2, c.y + .12, (c.z0 + c.z1) / 2, c.x1 - c.x0 + .06, .28, c.z1 - c.z0 + .06, bottom: true)
      ..tint = white;
    for (final p in Quarter.pumps) {
      kit.at(p.x, .08, p.z);
      buildPump(kit, m);
    }
    kit.reset();
    for (final (x, z, yaw, w) in const [(0.0, -38.9, 0.0, 20.0), (0.0, 38.9, math.pi, 20.0), (-38.9, 0.0, math.pi / 2, 18.0), (38.9, 0.0, -math.pi / 2, 18.0)]) {
      barricade(kit, x, z, yaw, w);
    }
    kit
      // Shop signs along the avenue.
      ..at(-9.9, 6.2, -14, math.pi / 2)
      ..panel(m.hotelSign, 0, 0, .06, 5.2, 1.62)
      ..tint = linear(0x202020)
      ..box(m.plain, 0, -.08, -.02, 5.4, 1.78, .12)
      ..tint = white
      ..at(9.9, 3.75, -14.5, -math.pi / 2)
      ..panel(m.pharmacySign, 0, 0, .06, 4.2, 1.05)
      ..tint = linear(0x202020)
      ..box(m.plain, 0, -.08, -.02, 4.4, 1.21, .12)
      ..tint = white
      ..at(-7.9, 2.5, 31.6, 0)
      ..panel(m.exitSign, 0, 0, .05, 2.4, .75)
      ..tint = linear(0x4a5052)
      ..box(m.metal, 0, -.03, 0, 2.46, .81, .06)
      ..cylinder(m.metal, -.9, -2.5, -.06, .05, .05, 3.2, sides: 8)
      ..cylinder(m.metal, .9, -2.5, -.06, .05, .05, 3.2, sides: 8)
      ..reset()
      ..tint = white;
    for (final (x, z) in const [(-9.2, -7.4), (9.4, 34.0), (22.6, -28.4), (-29.0, -29.0), (11.0, 9.4), (-11.0, 26.4), (35.0, 11.0)]) {
      rubble(kit, rng, x, z, 1.7, 22);
    }
    add(kit.build('street'));
  }

  void _wrecks() {
    final kit = MeshKit()..at(Quarter.bus.x, 0, Quarter.bus.z, Quarter.bus.yaw);
    buildBus(kit, m);
    // Luggage dropped in a line that never reached the bus.
    final rng = math.Random(31);
    for (var i = 0; i < 9; i++) {
      kit
        ..at(-1.3 - rng.nextDouble() * 1.4, 0, 1.0 + i * .95, rng.nextDouble() * 3)
        ..tint = linear(const [0x5b2f24, 0x2d3d4a, 0x6b5b34, 0x383838][i % 4]);
      final lying = i.isOdd;
      kit
        ..box(m.plain, 0, 0, 0, .52, lying ? .22 : .62, lying ? .68 : .24)
        ..tint = linear(0x1a1a1a)
        ..box(m.plain, 0, lying ? .22 : .62, 0, .16, .05, .03);
    }
    kit
      ..reset()
      ..tint = white;
    add(kit.build('wrecks'));
  }
}
