import 'dart:math' as math;

import '../colliders.dart';
import '../district.dart';

/// Level 6, the harbour: container lanes behind, the sea in front, and a
/// signal lamp that brings the boat and everything else.
class Harbour extends District {
  Harbour() {
    devices.add(Device(DeviceKind.beacon, 0, -16.6, 0, seconds: 3));
    crates.addAll([
      Crate(-9, 27, .3, LootKind.ammo), Crate(9, 22, .6, LootKind.ammo), Crate(-7, -9, .2, LootKind.ammo), Crate(8, -10, .4, LootKind.ammo), Crate(-20, -15, .8, LootKind.medkit), Crate(20, -15.4, .5, LootKind.medkit), //
      Crate(-30, 8, .1, LootKind.ammo), Crate(30.6, 6, .7, LootKind.ammo), Crate(-14, -4, .4, LootKind.ammo), Crate(14.4, -3.4, .4, LootKind.ammo),
    ]);
    loot.addAll([
      Loot(LootKind.ammo, 0, 20), Loot(LootKind.medkit, -26, 27), Loot(LootKind.ammo, 26, 20), Loot(LootKind.ammo, -4.6, -13), Loot(LootKind.ammo, 4.8, -13), Loot(LootKind.medkit, 0, -8.6), Loot(LootKind.ammo, -30, -12), Loot(LootKind.ammo, 30, -12), //
      Loot(LootKind.ammo, -33, 32, hidden: true), Loot(LootKind.medkit, 33, 31, hidden: true), Loot(LootKind.ammo, 12, 4.6, hidden: true),
    ]);
  }

  /// The edge of the quay.
  static const quay = -20.5;

  @override
  LevelId get id => LevelId.harbour;

  @override
  LevelRules get rules => const LevelRules(base: 5, perContamination: 3, interval: 2.2, runners: .28, brutes: .18, screamers: .06, blinds: .06, stalkers: .08, senses: 1.2, ammo: 48, medkits: 2, contamination: .25, contaminationRate: .0004, par: 200);

  @override
  Ambience get ambience => const Ambience(hour: 22.4, hourPace: 1 / 120, rain: .8, rainMin: .55, rainMax: 1, ambient: 3.4, fog: 1.0, haze: 0x26323c, storm: true);

  @override
  List<BuildingPlan> get buildings => const [
        BuildingPlan(-41, 36, 41, 41, 3, WallStyle.brick, 51), BuildingPlan(-41, 14, -36, 36, 3, WallStyle.concrete, 52), BuildingPlan(36, 14, 41, 36, 2, WallStyle.concrete, 53),
      ];

  @override
  List<Prop> get props => _props;

  static final _props = <Prop>[
        // Container lanes.
        Prop(PropKind.stack, -10.5, 30.5, 0, 0), Prop(PropKind.container, 10.5, 30.5, 0, 1), Prop(PropKind.stack, 18.5, 30.5, 0, 2), Prop(PropKind.container, -18.6, 30.5, 0, 3), //
        Prop(PropKind.container, -5.5, 22.5, math.pi / 2, 2), Prop(PropKind.stack, 5.5, 25.5, math.pi / 2, 3), Prop(PropKind.stack, -14.5, 22.5, 0, 1), Prop(PropKind.container, -24.5, 22.5, 0, 0), Prop(PropKind.stack, 14.5, 20.5, 0, 0), Prop(PropKind.stack, 23.5, 24.5, 0, 1),
        Prop(PropKind.stack, -20.5, 13.5, math.pi / 2, 2), Prop(PropKind.container, -10.5, 14.5, 0, 3), Prop(PropKind.stack, 9.5, 12.5, 0, 2), Prop(PropKind.container, 20.5, 12.5, math.pi / 2, 3), Prop(PropKind.stack, 28.5, 14.5, 0, 0), Prop(PropKind.container, -29.5, 14.5, 0, 1),
        Prop(PropKind.container, -14.5, 5.5, 0, 0), Prop(PropKind.stack, -25.5, 4.5, math.pi / 2, 3), Prop(PropKind.container, 16.5, 4.5, 0, 1), Prop(PropKind.stack, 26.5, 3.5, math.pi / 2, 2),
        // The open quay with some cover.
        Prop(PropKind.sandbags, -4, -7, 0), Prop(PropKind.sandbags, 4, -7, 0), Prop(PropKind.sandbags, -8.6, -13, math.pi / 2), Prop(PropKind.sandbags, 8.6, -13, math.pi / 2),
        Prop(PropKind.container, -20.5, -7.5, 0, 2), Prop(PropKind.container, 20.5, -7.5, 0, 3), Prop(PropKind.forklift, 12.6, -.4, 2.4), Prop(PropKind.drums, -9, 1), Prop(PropKind.drums, 6.6, 3.4), Prop(PropKind.truck, -29, -5, .1, 1),
        Prop(PropKind.craneLeg, -33.5, -17.5), Prop(PropKind.craneLeg, -23.5, -17.5), Prop(PropKind.craneLeg, -33.5, -9.5), Prop(PropKind.craneLeg, -23.5, -9.5),
        for (final x in [-15.0, -8.0, 14.0, 21.0, 28.0]) Prop(PropKind.bollard, x, -19.6),
      ];

  @override
  List<Placement> get lamps => const [Placement(-12.4, -17.6, 0), Placement(12.4, -17.6, 0), Placement(0, 14, math.pi), Placement(-33, 0, 1.57), Placement(33, 0, -1.57), Placement(0, 34.6, math.pi)];

  @override
  List<Placement> get fires => const [Placement(-6, 5.4), Placement(17.6, -13.4)];

  @override
  List<List<(double, double)>> get trails => const [
        [(0, 30), (-14, 27), (-28, 28), (-33, 32)], [(1, 17), (14, 16.4), (24, 28), (33, 31)], [(0, 8), (5, 6.4), (12, 4.6)], [(-32, 8), (-18, 0), (0, -12)],
      ];

  @override
  List<Placement> get spawnPoints => const [
        Placement(-33, 28), Placement(-32, 10), Placement(-15, 10), Placement(-18, 18.4), Placement(0, 9), Placement(0, 31), Placement(15, 9), Placement(14.6, 26), Placement(33, 26), Placement(32, 9), Placement(33, -14), Placement(-34.4, -13), Placement(-12, 26.6), Placement(24, 19), //
      ];

  @override
  Placement get start => const Placement(0, 33, math.pi);

  /// Top of the gangway.
  @override
  Placement get exit => const Placement(5, -18.8, math.pi);

  @override
  Iterable<Collider> get ownColliders => [BoxCollider(-41, -41, 41, quay, .5), BoxCollider(-41, -21, -36.4, 14, 3), BoxCollider(36.4, -21, 41, 14, 3)];
}
