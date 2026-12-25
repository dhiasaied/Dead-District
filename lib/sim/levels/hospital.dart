import 'dart:math' as math;

import '../district.dart';

/// Level 2, the North Hospital: two crossing corridors, eight wards, no power.
class Hospital extends District {
  Hospital() {
    devices.addAll([
      Device(DeviceKind.fuse, -28.4, 29.9, math.pi, seconds: .9), Device(DeviceKind.fuse, 27.5, -23.9, 0, seconds: .9), Device(DeviceKind.fuse, 29.9, 21, -math.pi / 2, seconds: .9), //
      Device(DeviceKind.generator, -25, -22.9, 0, seconds: 4),
    ]);
    crates.addAll([Crate(-1.6, 17.5, .3, LootKind.ammo), Crate(-27.5, 4.6, .4, LootKind.medkit), Crate(27.6, 5, 1, LootKind.ammo), Crate(1.5, -22.6, .2, LootKind.ammo), Crate(-14.6, -22.6, .7, LootKind.ammo), Crate(18.6, -22.8, .1, LootKind.medkit)]);
    loot.addAll([
      Loot(LootKind.ammo, -7, 19), Loot(LootKind.medkit, 13.5, 27.8), Loot(LootKind.ammo, -14.6, 5), Loot(LootKind.ammo, 26, -5), Loot(LootKind.ammo, -18.4, -5), Loot(LootKind.ammo, -21.6, -21), Loot(LootKind.ammo, -21.6, 24), Loot(LootKind.ammo, 21, 21), Loot(LootKind.medkit, 0, 0), //
      Loot(LootKind.medkit, -4.6, -22.6, hidden: true), Loot(LootKind.ammo, 14.6, 4.6, hidden: true), Loot(LootKind.ammo, -18.6, 28.6, hidden: true),
    ]);
  }

  static const roof = 3.4, west = -30.5, east = 30.5, north = -24.5, south = 30.5;

  static final List<WallPlan> _walls = (FloorPlan(WallStyle.tile, roof)
        ..alongX(south, west, east)
        ..alongX(north, west, east)
        ..alongZ(west, north, south)
        ..alongZ(east, north, south)
        // The two corridors, five metres wide.
        ..alongZ(-2.5, 2.5, south, doors: const [8.5, 22.5])
        ..alongZ(2.5, 2.5, south, doors: const [10.5, 24.5])
        ..alongZ(-2.5, north, -2.5, doors: const [-14.5])
        ..alongZ(2.5, north, -2.5, doors: const [-8.5, -20.5])
        ..alongX(2.5, west, -2.5, doors: const [-9.5, -24.5])
        ..alongX(2.5, 2.5, east, doors: const [9.5, 22.5])
        ..alongX(-2.5, west, -2.5, doors: const [-10.5, -23.5])
        ..alongX(-2.5, 2.5, east, doors: const [10.5, 24.5])
        // Wards, each with a second way out.
        ..alongZ(-16.5, 2.5, south, doors: const [12.5, 24.5])
        ..alongX(16.5, west, -2.5, doors: const [-9.5, -24.5])
        ..alongZ(16.5, 2.5, south, doors: const [7.5, 22.5])
        ..alongX(16.5, 2.5, east, doors: const [9.5, 24.5])
        ..alongZ(-16.5, north, -2.5, doors: const [-18.5])
        ..alongZ(16.5, north, -2.5, doors: const [-6.5]))
      .walls;

  @override
  LevelId get id => LevelId.hospital;

  @override
  LevelRules get rules => const LevelRules(base: 4, perContamination: 4, interval: 3.8, runners: .22, ammo: 36, contamination: .14, contaminationRate: .0008, par: 270);

  @override
  Ambience get ambience => const Ambience(hour: 1, hourPace: 0, rain: 0, rainMax: 0, indoor: true, ambient: 2.1, fog: 1.1, haze: 0x1c262b);

  @override
  double? get ceiling => roof;

  @override
  List<WallPlan> get walls => _walls;

  @override
  List<Prop> get props => const [
        // Entrance hall and reception.
        Prop(PropKind.desk, -11, 25.6), Prop(PropKind.chairs, -5, 29.6, math.pi), Prop(PropKind.chairs, -13.6, 18, 0), Prop(PropKind.vending, -15.6, 29, math.pi / 2),
        // South-west wards.
        Prop(PropKind.bed, -21, 28.6, math.pi), Prop(PropKind.bed, -24.6, 28.6, math.pi), Prop(PropKind.bed, -29, 21, math.pi / 2), Prop(PropKind.cabinet, -29.6, 18, math.pi / 2),
        Prop(PropKind.bed, -29, 9, math.pi / 2), Prop(PropKind.bed, -29, 12.6, math.pi / 2), Prop(PropKind.bed, -19, 14.6, math.pi), Prop(PropKind.shelf, -12.6, 15.8, math.pi), Prop(PropKind.gurney, -6.6, 12.6, .5), Prop(PropKind.desk, -10.6, 9.6, math.pi / 2),
        // South-east wards.
        Prop(PropKind.bed, 7, 28.6, math.pi), Prop(PropKind.bed, 10.4, 28.6, math.pi), Prop(PropKind.cabinet, 5, 18, 0), Prop(PropKind.bed, 21, 28.6, math.pi), Prop(PropKind.bed, 24.6, 28.6, math.pi), Prop(PropKind.shelf, 20, 17.3), Prop(PropKind.gurney, 22.4, 23.4, 1.1),
        Prop(PropKind.cabinet, 6, 15.8, math.pi), Prop(PropKind.desk, 11.6, 9, math.pi / 2), Prop(PropKind.bed, 29, 10.4, -math.pi / 2), Prop(PropKind.bed, 29, 14, -math.pi / 2), Prop(PropKind.bed, 21, 14.6, math.pi),
        // North side: operating rooms and the plant room.
        Prop(PropKind.gurney, -9.6, -12.4, .2), Prop(PropKind.cabinet, -4, -8, -math.pi / 2), Prop(PropKind.shelf, -11, -23.7), Prop(PropKind.bed, -7.4, -19.6, math.pi / 2),
        Prop(PropKind.shelf, -29.7, -8, math.pi / 2), Prop(PropKind.drums, -19, -22.6), Prop(PropKind.drums, -29.2, -13.6),
        Prop(PropKind.gurney, 9.6, -14, 1.4), Prop(PropKind.cabinet, 14.6, -23.6), Prop(PropKind.shelf, 8, -23.7), Prop(PropKind.bed, 5, -4.4), Prop(PropKind.bed, 23, -14, math.pi / 2), Prop(PropKind.bed, 29, -10, -math.pi / 2), Prop(PropKind.bed, 29, -14, -math.pi / 2), Prop(PropKind.cabinet, 21.6, -23.8),
        // Left in the corridors.
        Prop(PropKind.gurney, 1.4, 14.6, .25), Prop(PropKind.gurney, -1.5, 5.6, -.2), Prop(PropKind.gurney, 15, 1.4, 1.5), Prop(PropKind.gurney, -17, -1.4, 1.7), Prop(PropKind.chairs, -6.4, 1.9, math.pi), Prop(PropKind.gurney, 1.3, -11, .1),
      ];

  @override
  List<List<(double, double)>> get trails => const [
        [(0, 28), (0, 20), (-3, 22.5), (-12, 22), (-18.6, 24.6), (-18.6, 28.6)], [(0, 6), (0, 0), (9.5, 2), (13, 4), (14.6, 4.6)], [(0, -3), (0, -14.5), (-4, -15), (-4.6, -22.6)], [(-3, 0), (-23.5, -1), (-24, -8), (-25, -20)],
      ];

  @override
  List<Placement> get spawnPoints => const [
        Placement(-22, 20), Placement(-23, 8), Placement(-9, 6), Placement(-28, 0), Placement(8, 21), Placement(27, 25), Placement(23, 9), Placement(8, 6), //
        Placement(-8, -6), Placement(-22, -12), Placement(9, -19), Placement(22, -19), Placement(27, 0), Placement(0, -20), Placement(22, -6),
      ];

  @override
  Placement get start => const Placement(0, 28, math.pi);

  /// The ambulance bay, at the east end of the cross corridor.
  @override
  Placement get exit => const Placement(29.4, 0, math.pi / 2);
}
