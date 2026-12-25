import 'dart:math' as math;

import '../colliders.dart';
import '../district.dart';

/// Level 4, the covered market: rows of stalls, narrow lanes, three people
/// hiding far from the evacuation truck.
class Market extends District {
  Market() {
    crates.addAll([
      Crate(-14.6, 26, .3, LootKind.ammo), Crate(17, 16.4, .5, LootKind.ammo), Crate(-15, -13, .2, LootKind.medkit), Crate(15, -14, .8, LootKind.ammo), Crate(1.4, -24, .1, LootKind.ammo), Crate(29, -1.6, .5, LootKind.medkit), //
      Crate(-29, 2, .4, LootKind.ammo), Crate(-2, 17, .6, null), Crate(28.8, 24, .2, LootKind.ammo),
    ]);
    loot.addAll([
      Loot(LootKind.ammo, 3, 28), Loot(LootKind.ammo, -7, 1.6), Loot(LootKind.medkit, 7, -4.6), Loot(LootKind.ammo, -20, -5), Loot(LootKind.ammo, 22, -26), Loot(LootKind.medkit, -23, 27), //
      Loot(LootKind.ammo, 29.6, 10, hidden: true), Loot(LootKind.medkit, -30, -14, hidden: true), Loot(LootKind.ammo, 12, -29, hidden: true),
    ]);
  }

  static final List<WallPlan> _walls = (FloorPlan(WallStyle.brick, 3.6)
        // The butcher's shop and the cold store, where two people hide.
        ..alongX(-29.5, -29.5, -17.5)
        ..alongX(-20.5, -29.5, -17.5, doors: const [-21.5])
        ..alongZ(-29.5, -29.5, -20.5)
        ..alongZ(-17.5, -29.5, -20.5, doors: const [-26.5])
        ..alongX(12.5, -30.5, -19.5)
        ..alongX(21.5, -30.5, -19.5, doors: const [-27.5])
        ..alongZ(-30.5, 12.5, 21.5)
        ..alongZ(-19.5, 12.5, 21.5, doors: const [15.5])
        // A walled yard in the north-east.
        ..alongX(-12.5, 20.5, 31.5, doors: const [28.5])
        ..alongZ(20.5, -22.5, -12.5, doors: const [-18.5]))
      .walls;

  @override
  LevelId get id => LevelId.market;

  @override
  LevelRules get rules => const LevelRules(base: 7, perContamination: 5, interval: 2.7, runners: .22, brutes: .12, screamers: .10, ammo: 40, medkits: 1, contamination: .3, contaminationRate: .0008, par: 300);

  @override
  Ambience get ambience => const Ambience(hour: 6.7, hourPace: 1 / 90, rain: 0, rainMax: .1, ambient: 1.6, fog: 1.6, haze: 0x9a8f80);

  @override
  List<BuildingPlan> get buildings => const [
        BuildingPlan(-41, -41, -12, -33, 4, WallStyle.brick, 21), BuildingPlan(-9, -41, 14, -33, 3, WallStyle.concrete, 22), BuildingPlan(17, -41, 41, -33, 5, WallStyle.brick, 23), //
        BuildingPlan(-41, -33, -34, -4, 3, WallStyle.concrete, 24), BuildingPlan(-41, 4, -34, 32, 4, WallStyle.brick, 25), BuildingPlan(34, -33, 41, -10, 4, WallStyle.concrete, 26),
        BuildingPlan(34, -7, 41, 20, 3, WallStyle.brick, 27), BuildingPlan(34, 23, 41, 41, 5, WallStyle.concrete, 28), BuildingPlan(-41, 35, -13, 41, 4, WallStyle.concrete, 29), BuildingPlan(15, 37, 34, 41, 3, WallStyle.brick, 30),
      ];

  @override
  List<WallPlan> get walls => _walls;

  @override
  List<Prop> get props => _props;

  static final _props = <Prop>[
        // Posts of the great roof.
        for (final x in [-13.0, -4.5, 4.5, 13.0])
          for (final z in [-13.0, 0.0, 12.0]) Prop(PropKind.post, x, z),
        // Stalls under the roof, in three rows with lanes between them.
        for (final x in [-9.6, -1.4, 7.4]) Prop(PropKind.stall, x, -9.4, 0, 0),
        for (final x in [-8.0, 1.6, 9.4]) Prop(PropKind.stall, x, -3.2, math.pi, 1),
        for (final x in [-10.0, -2.0, 6.6]) Prop(PropKind.stall, x, 4.0, 0, 2),
        for (final x in [-7.4, 1.0, 9.6]) Prop(PropKind.stall, x, 10.0, math.pi, 0),
        // Outer rows.
        for (final z in [-14.0, -8.0, -1.0, 6.0]) Prop(PropKind.stall, -22.4, z, math.pi / 2, 1),
        for (final z in [-6.0, 1.0, 8.0, 15.0]) Prop(PropKind.stall, 22.6, z, -math.pi / 2, 2),
        for (final x in [-10.0, 0.0, 8.0]) Prop(PropKind.stall, x, 21.6, 0, 1),
        for (final x in [-8.0, 4.0]) Prop(PropKind.stall, x, -20.4, math.pi, 2),
        Prop(PropKind.produce, -4.4, -6.2), Prop(PropKind.produce, 4.6, 7.0, .4, 1), Prop(PropKind.produce, -17.6, -10, .2), Prop(PropKind.produce, 17.4, 4, 1.2, 1), Prop(PropKind.produce, -5.2, 24.8, .3), Prop(PropKind.produce, 13.6, -24, .7),
        Prop(PropKind.shelf, -28.9, -25, math.pi / 2), Prop(PropKind.shelf, -20.8, 20.7, math.pi), Prop(PropKind.shelf, -29.9, 15, math.pi / 2), Prop(PropKind.drums, 30.4, -21),
        Prop(PropKind.van, 27, -27, .5), Prop(PropKind.van, -16, 31, 1.35, 1), Prop(PropKind.truck, 10.6, 32.4, math.pi / 2),
      ];

  @override
  List<Placement> get barriers => const [Placement(-31.8, -1.4, 1.57), Placement(-31.6, 1.4, 1.57), Placement(32, 21.4, 1.57), Placement(-3, 37), Placement(0, 37.2), Placement(3, 37)];

  @override
  List<Placement> get lamps => const [Placement(-15.6, 20, 1.57), Placement(17.6, -20, -1.57), Placement(16, 27, 3.14), Placement(-15.6, -17, 1.57)];

  @override
  List<Placement> get fires => const [Placement(17.4, 23), Placement(-16.6, 9.4), Placement(17.2, -9), Placement(-3.4, -28.6)];

  @override
  List<Placement> get trees => const [Placement(-31.6, 25.6, 1), Placement(31, 28.6, 3), Placement(9, -28.8, 2)];

  @override
  List<Placement> get civilians => const [Placement(-26.6, -27.2, .6, 0), Placement(28.4, -17.6, -1.2, 1), Placement(-28.4, 14.6, 1.2, 2)];

  @override
  List<List<(double, double)>> get trails => const [
        [(0, 26), (-5, 17), (-15, 15), (-24, 24), (-28, 23), (-28, 16)], [(3, 16), (14, 8), (18, -10), (28.5, -11), (28.4, -17)], [(-5, -12), (-15, -18), (-21, -18), (-22, -24), (-26, -27)], [(24, 20), (30, 14), (29.6, 10)], [(-20, -16), (-29, -16), (-30, -14)],
      ];

  @override
  List<Placement> get spawnPoints => const [
        Placement(-32, 8), Placement(-32, -16), Placement(-14, -30), Placement(8, -31), Placement(32, -28), Placement(31, 4), Placement(31, 32), Placement(0, -27), Placement(-26, 30), Placement(17, -30), //
        Placement(-32.6, 32), Placement(31, 16), Placement(-13, -26), Placement(24, -31),
      ];

  @override
  Placement get start => const Placement(0, 33, math.pi);

  /// Behind the evacuation truck.
  static const truck = Placement(10.6, 32.4, math.pi / 2);

  @override
  Placement get exit => const Placement(5.6, 32.4, math.pi / 2);

  @override
  Iterable<Collider> get ownColliders => [
        BoxCollider(-12, -41, -9, -34, 4), BoxCollider(14, -41, 17, -34, 4), BoxCollider(-41, -4, -33, 4, 4), BoxCollider(35, -10, 41, -7, 4), BoxCollider(35, 20, 41, 23, 4), BoxCollider(-41, 32, -34.4, 35, 4), BoxCollider(-13, 38.4, 15, 41, 4),
      ];
}
