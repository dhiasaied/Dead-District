import 'package:vector_math/vector_math.dart';

import 'stealth.dart';
import 'zombie.dart';

/// Things that happened during a step, consumed by sound, effects and HUD.
sealed class GameEvent {
  const GameEvent();
}

enum HitSurface { none, wall, ground, metal, wood, body, head }

class ShotFired extends GameEvent {
  const ShotFired(this.end, this.surface, this.direction);
  final Vector3 end, direction;
  final HitSurface surface;
}

enum Cue {
  dryFire, reload, step, splash, hurt, heal, pickup, battery, vision, visionOff, light, thunder, win, lose, //
  deviceStart, purifierOn, fuse, powerOn, grille, valve, beacon, boat, exitOpen, found, rescued, civilianDown, //
  dodge, perfectDodge, hide, unhide, draggedOut, throwItem, echoTired,
}

class CueEvent extends GameEvent {
  const CueEvent(this.cue, [this.position]);
  final Cue cue;
  final Vector3? position;
}

enum ZombieCue { groan, snarl, hit, fall, scream }

class ZombieEvent extends GameEvent {
  const ZombieEvent(this.cue, this.position, [this.kind = ZombieKind.walker]);
  final ZombieCue cue;
  final ZombieKind kind;
  final Vector3 position;
}

/// A thrown object reached the ground.
class Landed extends GameEvent {
  const Landed(this.kind, this.position);
  final ThrowKind kind;
  final Vector3 position;
}

enum EchoCue { growl, bark, scent }

/// What the dog has to say. [angle] is where the danger is, seen from the
/// player: 0 ahead, positive to the left.
class EchoEvent extends GameEvent {
  const EchoEvent(this.cue, this.position, [this.angle = 0]);
  final EchoCue cue;
  final Vector3 position;
  final double angle;
}

class CrateBroken extends GameEvent {
  const CrateBroken(this.index, this.position);
  final int index;
  final Vector3 position;
}
