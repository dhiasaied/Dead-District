import 'dart:math' as math;

import '../district.dart';

/// Level 3, Line 3: two stations joined by flooded tunnels. Only the
/// platforms and the workshops stay above the water.
class Metro extends District {
  Metro() {
    devices.addAll([Device(DeviceKind.winch, 16.6, 3.4, -math.pi / 2, seconds: 4, opens: 0), Device(DeviceKind.winch, 6.6, -10.4, math.pi / 2, seconds: 4.5, opens: 1)]);
    grilles.addAll([Grille(20.35, 11.65, 20.65, 20.35), Grille(20.65, -14.65, 29.35, -14.35)]);
    crates.addAll([Crate(-15, 33.6, .3, LootKind.battery), Crate(4.4, 9, .2, LootKind.ammo), Crate(37, 8, .4, LootKind.ammo), Crate(18.6, -3.2, .6, LootKind.medkit), Crate(-8, -36, .2, LootKind.ammo), Crate(12, -36, .5, LootKind.battery)]);
    loot.addAll([
      Loot(LootKind.ammo, -24, 33.8), Loot(LootKind.battery, 6, 3), Loot(LootKind.medkit, 36.6, 1), Loot(LootKind.battery, 33, 8), Loot(LootKind.ammo, 7, -3), Loot(LootKind.battery, 13, -12), //
      Loot(LootKind.ammo, -20, -36), Loot(LootKind.ammo, -35, 14, hidden: true), Loot(LootKind.medkit, 24, 19, hidden: true), Loot(LootKind.battery, 27.6, -27, hidden: true),
    ]);
  }

  static const roof = 4.2, platform = .9, workshop = .5, waterLevel = .36;

  static final List<WallPlan> _walls = (FloorPlan(WallStyle.tile, roof)
        // Station A.
        ..alongX(35.5, -36.5, -4.5)
        ..alongZ(-36.5, 11.5, 35.5)
        ..alongZ(-4.5, 20.5, 35.5)
        // First tunnel and its workshop.
        ..alongX(11.5, -36.5, 20.5, doors: const [10.5])
        ..alongX(20.5, -4.5, 29.5)
        ..alongZ(2.5, 1.5, 11.5)
        ..alongZ(18.5, 1.5, 11.5)
        ..alongX(1.5, 2.5, 18.5)
        // Second tunnel, the pump room and the second workshop.
        ..alongZ(29.5, -28.5, 20.5, doors: const [4.5])
        ..alongZ(20.5, -19.5, 11.5, doors: const [-6.5])
        ..alongX(-.5, 29.5, 38.5)
        ..alongX(9.5, 29.5, 38.5)
        ..alongZ(38.5, -.5, 9.5)
        ..alongX(-13.5, 4.5, 20.5)
        ..alongX(-1.5, 4.5, 20.5)
        ..alongZ(4.5, -13.5, -1.5)
        // Station B.
        ..alongX(-19.5, -36.5, 20.5)
        ..alongX(-28.5, 22.5, 29.5)
        ..alongZ(22.5, -37.5, -28.5)
        ..alongX(-37.5, -36.5, 22.5)
        ..alongZ(-36.5, -37.5, -19.5)
        // Platform edges, broken by one ramp in each station.
        ..alongX(20.5, -36.5, -8.5, height: platform)
        ..alongZ(-8.5, 20.5, 26.5, height: platform)
        ..alongX(-28.5, -36.5, 18.5, height: platform)
        ..alongZ(18.5, -34.5, -28.5, height: platform))
      .walls;

  @override
  LevelId get id => LevelId.metro;

  @override
  LevelRules get rules => const LevelRules(base: 6, perContamination: 5, interval: 2.7, runners: .24, blinds: .12, stalkers: .14, senses: .8, ammo: 30, contamination: .22, contaminationRate: .0009, batteryDrain: 1.5, par: 240);

  @override
  Ambience get ambience => const Ambience(hour: 1, hourPace: 0, rain: 0, rainMax: 0, indoor: true, ambient: 3.4, fog: 1.7, haze: 0x0c1416);

  @override
  double? get ceiling => roof;

  @override
  bool get stepped => true;

  @override
  List<WallPlan> get walls => _walls;

  @override
  List<Prop> get props => _props;

  static final _props = <Prop>[
        for (final x in [-31.0, -25.0, -19.0, -13.0]) Prop(PropKind.pillar, x + .5, 24.5),
        Prop(PropKind.platformBench, -28, 34.8, math.pi), Prop(PropKind.platformBench, -18, 34.8, math.pi), Prop(PropKind.vending, -10.6, 34.8, math.pi), Prop(PropKind.vending, -35.8, 25, math.pi / 2),
        Prop(PropKind.train, 6.5, 18.5), Prop(PropKind.shelf, 9, 2.1), Prop(PropKind.cabinet, 3.1, 6, math.pi / 2), Prop(PropKind.drums, 16.8, 9.6),
        Prop(PropKind.console, 34, .2), Prop(PropKind.drums, 37.4, 4.6), Prop(PropKind.shelf, 13, -2.1, math.pi), Prop(PropKind.cabinet, 10, -12.9), Prop(PropKind.drums, 15.6, -7.6),
        for (final x in [-29.0, -21.0, -13.0, -5.0, 3.0, 11.0]) Prop(PropKind.pillar, x + .5, -32.5),
        Prop(PropKind.train, -18.5, -21.6), Prop(PropKind.platformBench, -17, -36.8), Prop(PropKind.platformBench, -1, -36.8), Prop(PropKind.vending, 7, -36.8), Prop(PropKind.chairs, 15, -36.8),
        // Lockers of the staff, tall enough to hide in.
        Prop(PropKind.cabinet, -23, 34.9, math.pi), Prop(PropKind.cabinet, -5.1, 31, -math.pi / 2), Prop(PropKind.cabinet, 37.9, 7.6, -math.pi / 2), Prop(PropKind.cabinet, -9, -36.9), Prop(PropKind.cabinet, -25, -36.9),
      ];

  @override
  List<List<(double, double)>> get trails => const [
        [(-7, 24), (-7, 17), (-20, 15), (-35, 14)], [(2, 14), (10.5, 13), (10.5, 8), (15, 4)], [(25, 10), (25, 17), (24, 19)], [(25, -4), (19, -6.5), (9, -10)], [(24, -18), (26, -24), (27.6, -27)],
      ];

  @override
  List<Placement> get spawnPoints => const [
        Placement(-32, 16), Placement(-20, 15), Placement(-12, 30), Placement(0, 14), Placement(6, 8), Placement(25, 14), Placement(25, 4), Placement(35, 5), //
        Placement(25, -11), Placement(10, -6), Placement(24, -22), Placement(5, -24), Placement(-8, -25), Placement(-30, -25), Placement(-12, -34), Placement(14, -34), Placement(-26, -35),
      ];

  @override
  Placement get start => const Placement(-32, 29, math.pi / 2);

  /// The stairs at the west end of station B.
  @override
  Placement get exit => const Placement(-35, -33, -math.pi / 2);

  static double _ramp(double t) => t.clamp(0.0, 1.0);

  @override
  double groundHeight(double x, double z) {
    if (x < -4.5 && z > 20.5) return x > -8.5 ? platform * _ramp((z - 20.5) / 6) : platform;
    if (z < -28.5 && x < 22.5) return x > 18.5 ? platform * _ramp((-28.5 - z) / 6) : platform;
    if (x > 2.5 && x < 18.5 && z > 1.5 && z < 11.5) return workshop * _ramp((11.5 - z) / 2.5);
    if (x > 4.5 && x < 20.5 && z > -13.5 && z < -1.5) return workshop * _ramp((20.5 - x) / 2.5);
    if (x > 29.5 && z > -.5 && z < 9.5) return workshop * _ramp((x - 29.5) / 2.5);
    return 0;
  }

  @override
  bool inWater(double x, double z) => groundHeight(x, z) < waterLevel - .12;
}
