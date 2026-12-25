import 'package:vector_math/vector_math.dart';

import 'colliders.dart';
import 'flow_field.dart';

enum HidingKind { locker, car, container, stall }

/// Somewhere to disappear. The body stays beside it; the infected see nothing.
class HidingSpot {
  HidingSpot(this.kind, this.x, this.z, this._shape);
  final HidingKind kind;
  final double x, z;
  final List<Collider> _shape;

  /// Within arm's length of the door.
  bool within(double px, double pz) => _shape.any((c) => c.contains(px, pz, .8));
}

/// Things thrown to send the horde somewhere else.
enum ThrowKind {
  /// Breaks once: a short noise.
  bottle(22, 0),

  /// Plays for a while: a long noise.
  radio(26, 14),

  /// Burns red: draws every eye, and the Stalker runs from it.
  flare(19, 16);

  const ThrowKind(this.reach, this.lasting);

  /// How far it is noticed, in metres, and for how many seconds.
  final double reach, lasting;
}

class Thrown {
  Thrown(this.kind, this.position, this.velocity) : life = kind.lasting;
  final ThrowKind kind;
  final Vector3 position, velocity;
  bool landed = false;
  double life, spin = 0, pulse = 0;
  FlowField? field;

  bool get active => !landed || life > 0;
}
