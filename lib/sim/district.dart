import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import 'colliders.dart';
import 'levels/harbour.dart';
import 'levels/hospital.dart';
import 'levels/market.dart';
import 'levels/metro.dart';
import 'levels/plant.dart';
import 'levels/quarter.dart';
import 'stealth.dart';

/// The six levels of the campaign, in playing order.
enum LevelId { quarter, hospital, metro, market, plant, harbour }

enum WallStyle { brick, concrete, tile, metal }

/// Footprint of one ruined building.
class BuildingPlan {
  const BuildingPlan(this.x0, this.z0, this.x1, this.z1, this.floors, this.style, this.seed);
  final double x0, z0, x1, z1;
  final int floors;
  final WallStyle style;
  final int seed;

  static const floorHeight = 3.4;
  double get height => floors * floorHeight;
}

/// One straight piece of wall. A [base] above zero hangs over a doorway and
/// blocks nobody.
class WallPlan {
  const WallPlan(this.x0, this.z0, this.x1, this.z1, this.height, this.style, {this.base = 0});
  final double x0, z0, x1, z1, height, base;
  final WallStyle style;
}

/// Draws floor plans out of straight walls with door openings.
///
/// Walls run on half metres: the path-finding grid has one-metre cells, and
/// only a wall through the middle of a cell closes it.
class FloorPlan {
  FloorPlan(this.style, this.height);
  final WallStyle style;
  final double height;
  final List<WallPlan> walls = [];

  static const thick = .3, door = 2.2, doorHeight = 2.4;

  void alongX(double z, double x0, double x1, {List<double> doors = const [], double? height}) => _run(x0, x1, doors, height, (a, b, h, base) => WallPlan(a, z - thick / 2, b, z + thick / 2, h, style, base: base));
  void alongZ(double x, double z0, double z1, {List<double> doors = const [], double? height}) => _run(z0, z1, doors, height, (a, b, h, base) => WallPlan(x - thick / 2, a, x + thick / 2, b, h, style, base: base));

  void _run(double from, double to, List<double> doors, double? h, WallPlan Function(double, double, double, double) wall) {
    final top = h ?? height;
    var at = from - thick / 2;
    for (final d in [...doors]..sort()) {
      walls.add(wall(at, d - door / 2, top, 0));
      if (top > doorHeight) walls.add(wall(d - door / 2, d + door / 2, top, doorHeight));
      at = d + door / 2;
    }
    walls.add(wall(at, to + thick / 2, top, 0));
  }
}

/// A wreck or a prop placed at a point with a heading in radians.
class Placement {
  const Placement(this.x, this.z, [this.yaw = 0, this.variant = 0]);
  final double x, z, yaw;
  final int variant;
}

/// Furniture and machinery. The size is width, depth and height in metres.
enum PropKind {
  bed(1.0, 2.1, .75), cabinet(1.0, .5, 2.0), desk(3.0, .9, 1.1), chairs(2.4, .7, .9), gurney(.8, 2.0, .9), shelf(2.4, .6, 2.1), //
  pillar(.8, .8, 4.2), platformBench(2.2, .7, .9), vending(1.1, .8, 2.0), train(16, 2.9, 3.3),
  stall(3.2, 1.7, 1.0), produce(1.5, 1.1, .8), post(.3, .3, 5.0), van(2.2, 5.0, 2.4), truck(2.6, 7.6, 3.2),
  tank(9.4, 9.4, 8), silo(4.4, 4.4, 9), vat(3.2, 3.2, 2.4), pipes(8, .8, .9), drums(1.3, 1.3, 1.0), console(2.6, .8, 1.2),
  container(6.1, 2.44, 2.6), stack(6.1, 2.44, 5.2), craneLeg(1.2, 1.2, 12), bollard(.5, .5, .6), forklift(1.3, 2.6, 2.1), sandbags(3, .7, .95);

  const PropKind(this.width, this.depth, this.height);
  final double width, depth, height;

  bool get round => this == tank || this == silo || this == vat || this == drums || this == bollard;
}

class Prop {
  const Prop(this.kind, this.x, this.z, [this.yaw = 0, this.variant = 0]);
  final PropKind kind;
  final double x, z, yaw;
  final int variant;

  /// Quarter turns keep their boxes; anything else is a row of circles.
  Iterable<Collider> get colliders sync* {
    final w = kind.width, d = kind.depth, s = math.sin(yaw), c = math.cos(yaw);
    if (kind.round) {
      yield CircleCollider(x, z, w / 2, kind.height);
    } else if (s.abs() < .02 || c.abs() < .02) {
      final turned = c.abs() < .02;
      yield BoxCollider.centered(x, z, turned ? d : w, turned ? w : d, kind.height);
    } else {
      final long = math.max(w, d), r = math.min(w, d) / 2, n = math.max(1, (long / r / 1.4).ceil());
      for (var i = 0; i < n; i++) {
        final t = n == 1 ? 0.0 : (i / (n - 1) - .5) * (long - 2 * r);
        yield w > d ? CircleCollider(x + c * t, z - s * t, r, kind.height) : CircleCollider(x + s * t, z + c * t, r, kind.height);
      }
    }
  }
}

enum LootKind {
  ammo, medkit, battery, bottle, radio, flare;

  ThrowKind? get thrown => switch (this) { bottle => ThrowKind.bottle, radio => ThrowKind.radio, flare => ThrowKind.flare, _ => null };
}

class Loot {
  Loot(this.kind, this.x, this.z, {this.hidden = false});
  final LootKind kind;
  final double x, z;

  /// Hidden caches can only be found with the infection vision.
  final bool hidden;
  bool discovered = false;
  bool taken = false;
}

class Crate {
  Crate(this.x, this.z, this.yaw, this.drop) : collider = CircleCollider(x, z, .52, .95);
  final double x, z, yaw;
  final LootKind? drop;
  final CircleCollider collider;
  int health = 2;
  bool get broken => health <= 0;
}

/// Things the player works on by holding a button.
enum DeviceKind {
  purifier(1.7, 1.3, 2.1), fuse(0, 0, 0), generator(2.6, 1.3, 1.7), winch(.7, .7, 1.3), valve(1.5, .7, 1.4), beacon(1.0, 1.0, 1.5);

  const DeviceKind(this.width, this.depth, this.height);
  final double width, depth, height;
}

class Device {
  Device(this.kind, this.x, this.z, this.yaw, {this.seconds = 3.5, this.opens});
  final DeviceKind kind;

  /// The front of the machine faces [yaw].
  final double x, z, yaw, seconds;

  /// Index of the grille this device raises, if any.
  final int? opens;
  double progress = 0;
  bool active = false;

  double get frontX => x + math.sin(yaw) * (kind.depth / 2 + .75);
  double get frontZ => z + math.cos(yaw) * (kind.depth / 2 + .75);
}

/// Bars across a passage until a device raises them.
class Grille {
  Grille(double x0, double z0, double x1, double z1) : collider = BoxCollider(x0, z0, x1, z1, 3.4);
  final BoxCollider collider;
  bool get open => !collider.enabled;
}

/// How hard a level is and what the player brings along.
class LevelRules {
  const LevelRules({
    this.base = 4, this.perContamination = 6, this.cap = 14, this.interval = 3.2, this.runners = 0, this.brutes = 0, this.screamers = 0, this.blinds = 0, this.stalkers = 0, this.senses = 1, //
    this.ammo = 24, this.medkits = 1, this.contamination = .32, this.contaminationRate = .0021, this.batteryDrain = 0, required this.par, this.accuracy = .5,
  });

  /// Infected on the map: a base, more with contamination, never above the cap.
  final int base, perContamination, cap;

  /// Seconds between two arrivals at zero contamination.
  final double interval;

  /// Share of each special infected among the arrivals, 0..1.
  final double runners, brutes, screamers, blinds, stalkers;

  /// Multiplies how far the infected see.
  final double senses;
  final int ammo, medkits;
  final double contamination, contaminationRate;

  /// Percent of the flashlight battery used per second.
  final double batteryDrain;

  /// Targets of the second and third stars.
  final double par, accuracy;
}

/// Light and weather at the start of a level.
class Ambience {
  const Ambience({required this.hour, this.hourPace = 1 / 30, this.rain = .25, this.rainMin = 0, this.rainMax = 1, this.indoor = false, this.ambient = 1, this.fog = 1, this.haze, this.storm = false});
  final double hour, hourPace, rain, rainMin, rainMax;

  /// No sky, no rain, no sun: only lamps and the flashlight.
  final bool indoor;

  /// Multiplies the light that comes from everywhere, and the fog.
  final double ambient, fog;

  /// Colour mixed into the fog.
  final int? haze;
  final bool storm;
}

/// One level: the only source of truth for its layout. The renderer draws it
/// and the simulation collides with it.
abstract class District {
  District();

  factory District.of(LevelId id) => switch (id) {
        LevelId.quarter => Quarter(),
        LevelId.hospital => Hospital(),
        LevelId.metro => Metro(),
        LevelId.market => Market(),
        LevelId.plant => Plant(),
        LevelId.harbour => Harbour(),
      };

  static const half = 40.0;

  LevelId get id;
  LevelRules get rules;
  Ambience get ambience;

  List<BuildingPlan> get buildings => const [];
  List<WallPlan> get walls => const [];
  List<Prop> get props => const [];
  List<Placement> get cars => const [];
  List<Placement> get barriers => const [];
  List<Placement> get lamps => const [];
  List<Placement> get fires => const [];
  List<Placement> get trees => const [];

  /// Paths of footprints that only the infection vision reveals.
  List<List<(double, double)>> get trails => const [];
  List<Placement> get spawnPoints;
  Placement get start;

  /// Where to stand to leave the level.
  Placement get exit;

  /// People to rescue: position, heading and look.
  List<Placement> get civilians => const [];

  final List<Device> devices = [];
  final List<Grille> grilles = [];
  final List<Crate> crates = [];
  final List<Loot> loot = [];

  /// Solid things only this level has.
  Iterable<Collider> get ownColliders => const [];

  late final List<Collider> colliders = [
    for (final b in buildings) BoxCollider(b.x0, b.z0, b.x1, b.z1, b.height),
    for (final w in walls)
      if (w.base == 0) BoxCollider(w.x0, w.z0, w.x1, w.z1, w.height),
    for (final p in barriers) BoxCollider.centered(p.x, p.z, p.yaw == 0 ? 2.4 : .6, p.yaw == 0 ? .6 : 2.4, .95),
    for (final c in cars) ..._carColliders(c),
    for (final p in lamps) CircleCollider(p.x, p.z, .16, 6),
    for (final p in fires) CircleCollider(p.x, p.z, .36, .95),
    for (final t in trees) CircleCollider(t.x, t.z, .3, 5),
    for (final p in props) ...p.colliders,
    for (final d in devices)
      if (d.kind.width > 0) BoxCollider.centered(d.x, d.z, math.cos(d.yaw).abs() > .5 ? d.kind.width : d.kind.depth, math.cos(d.yaw).abs() > .5 ? d.kind.depth : d.kind.width, d.kind.height),
    for (final c in crates) c.collider,
    for (final g in grilles) g.collider,
    ...ownColliders,
  ];

  /// Lockers, wrecks, vans, containers and stalls: wherever a person fits.
  late final List<HidingSpot> hidingSpots = [
    for (final p in props)
      if (switch (p.kind) { PropKind.cabinet => HidingKind.locker, PropKind.van => HidingKind.car, PropKind.container => HidingKind.container, PropKind.stall => HidingKind.stall, _ => null } case final kind?) HidingSpot(kind, p.x, p.z, p.colliders.toList()),
    for (final c in cars) HidingSpot(HidingKind.car, c.x, c.z, _carColliders(c)),
  ];

  static List<Collider> _carColliders(Placement c) {
    final s = math.sin(c.yaw), k = math.cos(c.yaw);
    return [for (final d in const [-1.35, 0.0, 1.35]) CircleCollider(c.x + s * d, c.z + k * d, .95, d == 0 ? 1.45 : 1.0)];
  }

  /// Height of the ceiling of an indoor level.
  double? get ceiling => null;

  /// Whether the floor has steps that stop bullets.
  bool get stepped => false;

  /// Height of the floor.
  double groundHeight(double x, double z) => 0;

  /// Whether feet are under water here.
  bool inWater(double x, double z) => false;

  /// Moves a circle, sliding along obstacles.
  (double, double) slide(double x, double z, double radius) {
    for (var pass = 0; pass < 3; pass++) {
      var moved = false;
      for (final c in colliders) {
        if (!c.enabled) continue;
        final r = c.resolve(x, z, radius);
        if (r != null) {
          (x, z) = r;
          moved = true;
        }
      }
      if (!moved) break;
    }
    final m = half - radius;
    return (x.clamp(-m, m).toDouble(), z.clamp(-m, m).toDouble());
  }

  /// First solid thing on a ray, with the ground at y = 0.
  ({double distance, Collider? collider}) raycast(Vector3 origin, Vector3 direction, {double maxDistance = 90}) {
    var best = maxDistance;
    Collider? hit;
    for (final c in colliders) {
      if (!c.enabled) continue;
      final t = c.raycast(origin, direction);
      if (t != null && t < best) {
        best = t;
        hit = c;
      }
    }
    if (direction.y < -1e-6) {
      final t = -origin.y / direction.y;
      if (t < best) {
        best = t;
        hit = null;
      }
      if (stepped) {
        for (var d = 0.0; d < best; d += .25) {
          if (origin.y + direction.y * d >= groundHeight(origin.x + direction.x * d, origin.z + direction.z * d)) continue;
          best = d;
          hit = null;
          break;
        }
      }
    }
    return (distance: best, collider: hit);
  }

  /// Whether two points at eye height see each other.
  bool lineOfSight(double ax, double az, double bx, double bz, {double y = 1.5}) {
    final d = Vector3(bx - ax, 0, bz - az);
    final len = d.length;
    if (len < 1e-3) return true;
    d.scale(1 / len);
    return raycast(Vector3(ax, y, az), d, maxDistance: len).distance >= len - 1e-3;
  }
}
