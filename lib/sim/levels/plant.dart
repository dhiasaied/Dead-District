import 'dart:math' as math;

import '../colliders.dart';
import '../district.dart';

/// Level 5, the chemical plant: tanks and pipes around a control house, four
/// leaking valves and air that gets worse by the second.
class Plant extends District {
  Plant() {
    devices.addAll([
      Device(DeviceKind.valve, -31, -27, math.pi / 2, seconds: 4), Device(DeviceKind.valve, 30.6, -25, -math.pi / 2, seconds: 4), Device(DeviceKind.valve, 31, 14, -math.pi / 2, seconds: 4), Device(DeviceKind.valve, -31, 11, math.pi / 2, seconds: 4), //
    ]);
    crates.addAll([
      Crate(-9, 27, .3, LootKind.ammo), Crate(10.4, 26, .6, LootKind.ammo), Crate(-31, 22.5, .2, LootKind.medkit), Crate(29.6, 24, .4, LootKind.ammo), Crate(12.4, 8.6, .8, LootKind.ammo), Crate(-12.6, -6, .5, LootKind.ammo), //
      Crate(12.6, -30, .1, LootKind.medkit), Crate(-13, -31, .7, LootKind.ammo), Crate(32.6, -6, .2, LootKind.ammo),
    ]);
    loot.addAll([
      Loot(LootKind.ammo, 0, 21), Loot(LootKind.medkit, -8.6, 9), Loot(LootKind.ammo, -32, 1), Loot(LootKind.ammo, 20, 24.4), Loot(LootKind.ammo, 8.8, -14), Loot(LootKind.medkit, 32.6, -14), Loot(LootKind.ammo, -20, -31), //
      Loot(LootKind.ammo, 0, -10.6, hidden: true), Loot(LootKind.medkit, -33, 30, hidden: true), Loot(LootKind.ammo, 33, 32, hidden: true),
    ]);
  }

  @override
  LevelId get id => LevelId.plant;

  @override
  LevelRules get rules => const LevelRules(base: 8, perContamination: 6, interval: 2.0, runners: .28, brutes: .18, screamers: .07, blinds: .10, senses: 1.1, ammo: 42, medkits: 2, contamination: .30, contaminationRate: .0066, par: 200);

  @override
  Ambience get ambience => const Ambience(hour: 20.2, hourPace: 1 / 90, rain: 0, rainMax: .25, fog: 1.25, haze: 0x5a7436);

  @override
  List<BuildingPlan> get buildings => const [
        BuildingPlan(-6, -6, 6, 5, 2, WallStyle.concrete, 41), // control house
        BuildingPlan(-41, 34, -8, 41, 3, WallStyle.brick, 42), BuildingPlan(8, 34, 41, 41, 4, WallStyle.concrete, 43), BuildingPlan(-41, -41, -8, -34, 4, WallStyle.concrete, 44), BuildingPlan(8, -41, 41, -34, 3, WallStyle.brick, 45),
      ];

  @override
  List<Prop> get props => const [
        // Storage tanks.
        Prop(PropKind.tank, -21, -18), Prop(PropKind.tank, -21, 1, 0, 1), Prop(PropKind.tank, 21, -14, 0, 1), Prop(PropKind.tank, 21, 6), //
        Prop(PropKind.silo, -23, 19), Prop(PropKind.silo, -17, 19, 0, 1), Prop(PropKind.silo, 20, 19, 0, 1), Prop(PropKind.silo, 21, -27), Prop(PropKind.silo, -9, -24, 0, 1),
        Prop(PropKind.vat, 10.6, -4), Prop(PropKind.vat, 10.6, 1.4), Prop(PropKind.vat, -11, 1.6), Prop(PropKind.vat, 4.6, -24),
        // Pipe runs close to the ground, with gaps to pass.
        Prop(PropKind.pipes, -9.6, 13), Prop(PropKind.pipes, 9.4, 13.4), Prop(PropKind.pipes, -8, -13), Prop(PropKind.pipes, 7, -17.6), Prop(PropKind.pipes, -31, -8, math.pi / 2), Prop(PropKind.pipes, 29.6, -4.6, math.pi / 2),
        Prop(PropKind.drums, -28, -13.6), Prop(PropKind.drums, 27, 21), Prop(PropKind.drums, 13, 19.6), Prop(PropKind.drums, -4.4, 24), Prop(PropKind.drums, 15, -21), Prop(PropKind.drums, -14.6, 26), Prop(PropKind.drums, 27, -31),
        Prop(PropKind.forklift, 4.8, 17.6, .7), Prop(PropKind.forklift, -14.4, -27, 2.2), Prop(PropKind.console, 0, 5.6), Prop(PropKind.sandbags, -3.4, 29), Prop(PropKind.sandbags, 3.6, -30.4),
        Prop(PropKind.truck, 16, 29.6, math.pi / 2 - .12, 1),
        // Lockers of the workers and one container: places to hide.
        Prop(PropKind.cabinet, -3.4, 5.6), Prop(PropKind.cabinet, 6.5, -1.4, math.pi / 2), Prop(PropKind.cabinet, -35.9, 13, math.pi / 2), Prop(PropKind.cabinet, 35.9, 17, -math.pi / 2), Prop(PropKind.container, -28, -22.4, 0, 1),
      ];

  @override
  List<Placement> get cars => const [Placement(-20, 29.6, 1.4, 2)];

  @override
  List<Placement> get barriers => const [Placement(-5, 34.6), Placement(5, 34.6), Placement(-5.4, -34.4), Placement(5.4, -34.4)];

  @override
  List<Placement> get lamps => const [Placement(-7.4, 20, 1.57), Placement(8, 9, -1.57), Placement(-27, -22, 3.14), Placement(27.4, -20, 3.14), Placement(-27, 24, 3.14), Placement(33, 9, -1.57), Placement(0, -29, 0)];

  @override
  List<Placement> get fires => const [Placement(12.8, 24.2), Placement(-12.4, -19)];

  @override
  List<List<(double, double)>> get trails => const [
        [(0, 30), (-12, 23), (-28, 26), (-33, 30)], [(0, 9), (8, 9), (8, -8), (0, -10.6)], [(12, 24), (24, 25), (33, 32)], [(-14, 9), (-28, 8), (-30, 0), (-28, -10), (-28, -26)],
      ];

  @override
  List<Placement> get spawnPoints => const [
        Placement(-33, 27), Placement(-34, 5), Placement(-34, -16), Placement(-26, -31), Placement(0, -31.6), Placement(16, -32), Placement(33.4, -31), Placement(34, -10), Placement(34, 4), Placement(33, 28), //
        Placement(13, -9), Placement(-14, -12), Placement(-12, 8.6), Placement(27, 30),
      ];

  @override
  Placement get start => const Placement(0, 32, math.pi);

  /// The north gate of the plant.
  @override
  Placement get exit => const Placement(0, -36.4, math.pi);

  @override
  Iterable<Collider> get ownColliders => [BoxCollider(-8, 38, 8, 41, 4), BoxCollider(-8, -41, 8, -38.4, 4), BoxCollider(-41, -34, -36.4, 34, 4), BoxCollider(36.4, -34, 41, 34, 4)];
}
