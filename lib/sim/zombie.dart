import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import 'flow_field.dart';

/// [scream] belongs to the Screamer, [flee] to the Stalker.
enum ZombieState { wander, investigate, chase, attack, stagger, scream, flee, dead }

/// The bodies the infection makes. Shape, walk and voice differ enough
/// to tell them apart in the dark.
enum ZombieKind {
  /// Slow, stubborn, everywhere.
  walker(health: 100, radius: .34, reach: 1.25, windUp: .55, rest: 1.25, damage: 12, pace: 1.35, paceSpread: .95, height: .95),

  /// Thin and bent forward: very fast, down after one or two bullets.
  runner(health: 45, radius: .30, reach: 1.2, windUp: .32, rest: .95, damage: 8, pace: 3.5, paceSpread: .7, height: .93),

  /// Broad and slow: takes most of a magazine, hits very hard.
  brute(health: 320, radius: .55, reach: 1.75, windUp: .95, rest: 2.0, damage: 28, pace: .95, paceSpread: .2, height: 1.24),

  /// Weak alone, but calls every infected around. Stop it before it screams.
  screamer(health: 70, radius: .32, reach: 1.2, windUp: .6, rest: 1.4, damage: 8, pace: 1.55, paceSpread: .3, height: 1.0),

  /// Sees nothing and hears everything. Walk slowly past it.
  blind(health: 130, radius: .34, reach: 1.35, windUp: .45, rest: 1.1, damage: 20, pace: 3.1, paceSpread: .3, height: 1.02),

  /// Waits in the dark, quick and quiet. Runs from any light.
  stalker(health: 80, radius: .30, reach: 1.3, windUp: .36, rest: 1.0, damage: 13, pace: 3.7, paceSpread: .3, height: 1.04);

  const ZombieKind({required this.health, required this.radius, required this.reach, required this.windUp, required this.rest, required this.damage, required this.pace, required this.paceSpread, required this.height});

  final double health, radius, reach, windUp, rest, damage, pace, paceSpread, height;

  /// Runs bent forward.
  bool get bent => this == runner || this == stalker;
}

/// One infected, led by sight and sound.
class Zombie {
  Zombie(this.id, this.x, this.z, math.Random rng, [this.kind = ZombieKind.walker])
      : yaw = rng.nextDouble() * math.pi * 2,
        gait = rng.nextDouble(),
        pace = kind.pace + rng.nextDouble() * kind.paceSpread,
        height = kind.height + rng.nextDouble() * .1,
        health = kind.health;

  final int id;
  final ZombieKind kind;
  double x, z, yaw;

  /// Height of the floor under the feet.
  double y = 0;

  /// Per-individual variation: animation phase, chase speed, body size.
  final double gait, pace, height;

  double health;
  ZombieState state = ZombieState.wander;

  /// Seconds spent in the current state.
  double timer = 0;
  double speed = 0;
  double targetX = 0, targetZ = 0;
  double memory = 0;
  double nextVoice = 2;
  bool struck = false;

  /// Way to the noise being checked, when it is not the player's own.
  FlowField? trail;

  /// Seconds during which only a player very close matters.
  double distracted = 0;

  /// Saw where the player hid, or means to look there.
  bool sawHide = false;

  /// Seconds before the next scream, or of flight left.
  double call = 0, fear = 0;

  /// Seconds left on the map after the dog's warning.
  double marked = 0;

  /// Direction of the last bullet, for the fall animation.
  double hitX = 0, hitZ = 0;
  bool lastHitHead = false;

  bool get alive => state != ZombieState.dead;
  Vector3 get position => Vector3(x, y + 1.4, z);
  double get headRadius => kind == ZombieKind.brute ? .19 : .15;

  /// Runners carry the head low and far ahead of the feet.
  Vector3 get headCentre {
    final (ahead, up) = switch (kind) { ZombieKind.walker => (.16, 1.60), ZombieKind.runner || ZombieKind.stalker => (.36, 1.42), ZombieKind.brute => (.20, 1.58), ZombieKind.screamer || ZombieKind.blind => (.10, 1.63) };
    return Vector3(x + math.sin(yaw) * ahead, y + up * height, z + math.cos(yaw) * ahead);
  }

  void enter(ZombieState next) {
    if (state == next) return;
    state = next;
    timer = 0;
    struck = false;
  }

  void turnTowards(double dx, double dz, double maxStep) {
    if (dx * dx + dz * dz < 1e-8) return;
    var d = (math.atan2(dx, dz) - yaw) % (2 * math.pi);
    if (d > math.pi) d -= 2 * math.pi;
    yaw += d.clamp(-maxStep, maxStep);
  }
}
