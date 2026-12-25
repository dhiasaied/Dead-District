import 'dart:math' as math;

import '../colliders.dart';
import '../district.dart';

/// Level 1, District 07. Streets form a cross: the avenue runs along Z, the
/// boulevard along X.
class Quarter extends District {
  Quarter() {
    devices.addAll([Device(DeviceKind.purifier, 30.5, -20, 0), Device(DeviceKind.purifier, -28, -20.5, 1.57), Device(DeviceKind.purifier, 30, 30.6, 3.14)]);
    crates.addAll([
      Crate(8.6, 21.5, .3, LootKind.ammo), Crate(9.1, 22.8, 1, null), Crate(-8.7, 9.8, .2, LootKind.medkit), Crate(-8.9, -6.9, .6, LootKind.ammo), //
      Crate(9.2, -17, .1, LootKind.ammo), Crate(24, -13.2, .8, LootKind.medkit), Crate(34.5, -28, .4, LootKind.ammo), Crate(-28.4, -9.8, 1.1, LootKind.ammo),
      Crate(-12, 27, .5, LootKind.medkit), Crate(26.6, 29.4, .9, LootKind.ammo), Crate(33, 13, .2, LootKind.ammo), Crate(-31, 8.2, .7, null),
    ]);
    loot.addAll([
      Loot(LootKind.ammo, 3.6, 28.5), Loot(LootKind.medkit, 14, -21.8), Loot(LootKind.ammo, -24, -28), Loot(LootKind.ammo, 27, 12.6), //
      Loot(LootKind.ammo, -21, 26.2, hidden: true), Loot(LootKind.medkit, -36, -28.4, hidden: true), Loot(LootKind.ammo, 34.2, -11, hidden: true), Loot(LootKind.medkit, 11.6, 11, hidden: true),
    ]);
  }

  @override
  LevelId get id => LevelId.quarter;

  @override
  LevelRules get rules => const LevelRules(par: 270);

  @override
  Ambience get ambience => const Ambience(hour: 18.6);

  @override
  List<BuildingPlan> get buildings => const [
        BuildingPlan(-26, -26, -10, -9, 6, WallStyle.brick, 1), // hotel
        BuildingPlan(-40, -26, -30, -9, 4, WallStyle.concrete, 2),
        BuildingPlan(-40, -41, -10, -30, 7, WallStyle.concrete, 3),
        BuildingPlan(10, -20, 22, -9, 3, WallStyle.brick, 4), // pharmacy
        BuildingPlan(10, -41, 22, -24, 6, WallStyle.concrete, 5),
        BuildingPlan(36, -41, 41, -9, 5, WallStyle.concrete, 6),
        BuildingPlan(22, -41, 36, -30, 4, WallStyle.brick, 7),
        BuildingPlan(-28, 9, -10, 24, 3, WallStyle.concrete, 8), // shelter
        BuildingPlan(-40, 28, -10, 41, 7, WallStyle.brick, 9),
        BuildingPlan(-40, 9, -32, 28, 5, WallStyle.concrete, 10),
        BuildingPlan(36, 9, 41, 41, 4, WallStyle.concrete, 11),
        BuildingPlan(10, 36, 36, 41, 5, WallStyle.brick, 12),
      ];

  static const kiosk = BuildingPlan(28, 15, 36, 27, 1, WallStyle.concrete, 13);
  static const canopy = (x0: 13.0, z0: 14.0, x1: 25.0, z1: 28.0, y: 4.9);

  @override
  List<Placement> get cars => const [
        Placement(-4.6, 24, .12, 0), Placement(4.4, 17, 2.9, 1), Placement(-3.4, -14, .5, 2), Placement(4.9, -25, 3.3, 0), Placement(-19, 2.6, 1.75, 1), Placement(17, -3.2, 1.3, 2), //
        Placement(29, 3.3, 4.6, 0), Placement(26, -26.5, 1.57, 1), Placement(32.6, -13.5, .05, 2), Placement(16.6, 21, .08, 3), Placement(-34, -3.5, 1.1, 3),
      ];

  /// The evacuation bus that never left.
  static const bus = Placement(1.6, 4.4);

  @override
  List<Placement> get barriers => const [
        Placement(-5.4, 9.6), Placement(-2.8, 9.9), Placement(5.6, -9.6), Placement(3, -10), Placement(.4, -9.7), //
        Placement(-12.5, -1.4, 1.57), Placement(-12.2, -4, 1.57), Placement(12.4, 1.8, 1.57), Placement(12.6, 4.4, 1.57),
        Placement(0, -36), Placement(-3, -35.7), Placement(3.2, -36.2), Placement(24.6, -11, 0), Placement(28, -10.6, 0),
      ];

  @override
  List<Placement> get lamps => const [
        Placement(-7.7, 28, 1.57), Placement(7.7, 12, -1.57), Placement(-7.7, -12, 1.57), Placement(7.7, -28, -1.57), //
        Placement(-22, 6.7, 3.14), Placement(24, -6.7, 0), Placement(35, 6.7, 3.14),
      ];

  @override
  List<Placement> get fires => const [Placement(6.3, 25.5), Placement(-14.5, 5.2), Placement(24.4, -16.4), Placement(-27.9, -12.4)];
  static const pumps = <Placement>[Placement(16.5, 17.5), Placement(21.5, 17.5), Placement(16.5, 24.5), Placement(21.5, 24.5)];
  static const canopyPillars = <Placement>[Placement(14.2, 15.4), Placement(23.8, 15.4), Placement(14.2, 26.6), Placement(23.8, 26.6)];

  @override
  List<Placement> get trees => const [Placement(-8.4, 34, 0), Placement(33.6, -26, 1), Placement(31, 32.4, 2), Placement(12.4, 32.6, 3), Placement(-8.6, -20.6, 4)];

  @override
  List<List<(double, double)>> get trails => const [
        [(4, 34), (3, 26), (-6, 23), (-8.6, 26), (-21, 26.2)], [(-6, -29), (-20, -28.2), (-36, -28.4)], [(6, -4), (24, -5), (33, -7.5), (34.2, -11)], //
        [(6, 14), (8.6, 11.6), (11.6, 11)], [(0, -33), (-1.8, -20), (2, -12), (5, -4), (18, .6), (36, 0)], [(-36, 1), (-24, 0), (-9, 1), (-3, 14), (0, 30)],
      ];

  @override
  List<Placement> get spawnPoints => const [
        Placement(-28, -28), Placement(-35, -28), Placement(33, -22), Placement(23.4, -28.6), Placement(12, -22), Placement(-30, 26), //
        Placement(-30, 14), Placement(12, 33.5), Placement(34, 31), Placement(36.5, 0), Placement(-36.5, 1), Placement(0, -33), Placement(-6, -30), Placement(6, 36),
      ];

  /// Facing north (-Z) up the avenue.
  @override
  Placement get start => const Placement(0, 33, math.pi);

  /// The shelter gate, on the avenue side of its building.
  static const gate = Placement(-10, 16.5);

  @override
  Placement get exit => const Placement(-9.2, 16.5);

  @override
  Iterable<Collider> get ownColliders => [
        // Street ends, closed by quarantine walls.
        BoxCollider(-10, -41, 10, -38.4, 4), BoxCollider(-10, 38.4, 10, 41, 4), BoxCollider(-41, -9, -38.4, 9, 4), BoxCollider(38.4, -9, 41, 9, 4),
        BoxCollider.centered(bus.x, bus.z, 2.6, 10.4, 3),
        for (final p in pumps) BoxCollider.centered(p.x, p.z, .9, .6, 1.9),
        for (final p in canopyPillars) BoxCollider.centered(p.x, p.z, .5, .5, 5),
        BoxCollider(kiosk.x0, kiosk.z0, kiosk.x1, kiosk.z1, 3.6),
      ];

  /// Pavements and yards sit slightly above the road.
  @override
  double groundHeight(double x, double z) => x.abs() > 7.2 && z.abs() > 6.2 ? .08 : 0;
}
