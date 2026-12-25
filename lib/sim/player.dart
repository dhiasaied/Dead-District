import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import 'stealth.dart';

/// What the person playing asks for during one step.
class PlayerInput {
  /// Stick: x to the right, y forward, both in -1..1.
  double moveX = 0, moveY = 0;
  bool sprint = false, aim = false, fire = false, interact = false, crouch = false;

  /// The body stays turned to the view, as seen through the survivor's eyes.
  bool faceView = false;

  // One-shot requests, cleared once handled.
  bool reload = false, heal = false, toggleLight = false, toggleVision = false;
  bool dodge = false, throwItem = false, nextItem = false, bark = false;

  void clearRequests() => reload = heal = toggleLight = toggleVision = dodge = throwItem = nextItem = bark = false;
}

/// Numbers of the prototype's only firearm, the fictional "Corbeau-9".
abstract final class Sidearm {
  static const magazine = 12, interval = .23, reloadTime = 1.35;
  static const bodyDamage = 36.0, headDamage = 110.0, range = 60.0;
}

class Player {
  Player(this.x, this.z, this.yaw);

  static const radius = .34, maxHealth = 100.0, maxStamina = 100.0;
  static const walk = 2.7, run = 5.1, aimWalk = 1.6, sneak = 1.45, healTime = 1.6, healAmount = 45.0;
  static const dodgeTime = .40, dodgePace = 7.6, dodgeCost = 22.0;

  double x, z;

  /// Height of the floor under the feet.
  double y = 0;
  bool inWater = false;

  /// Heading of the view; the body follows it.
  double yaw, pitch = 0;
  double bodyYaw = math.pi;

  /// Ground velocity in metres per second.
  double vx = 0, vz = 0;

  /// Seconds since the last step, and how fast the body is turning.
  double sinceMove = 99, turnRate = 0;
  double speed = 0, stride = 0;

  double health = maxHealth, stamina = maxStamina;
  bool exhausted = false;
  int rounds = Sidearm.magazine, reserve = 24, medkits = 1;
  double cooldown = 0, reloading = 0, healing = 0, recoil = 0;
  double sinceHurt = 99, sinceShot = 99;
  bool aiming = false, sprinting = false;

  /// Low, silent and hard to see.
  bool crouching = false;

  /// Where the player hides, if anywhere.
  HidingSpot? hiding;

  /// Seconds left in the current dodge, and before the next one.
  double dodging = 0, dodgeRest = 0;
  double dodgeX = 0, dodgeZ = 0;

  double sinceThrow = 99;
  ThrowKind item = ThrowKind.bottle;
  final Map<ThrowKind, int> items = {ThrowKind.bottle: 2, ThrowKind.radio: 0, ThrowKind.flare: 1};
  int get itemCount => items[item]!;
  bool lightOn = true;

  /// Charge of the flashlight, 0..100. Only some levels use it up.
  double battery = 100;

  /// Infection vision and the charge that feeds it, 0..100.
  bool vision = false;
  double visionCharge = 100;

  bool get alive => health > 0;
  bool get lit => lightOn && battery > 0 && hiding == null;
  Vector3 get forward => Vector3(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch));

  void look(double dYaw, double dPitch) {
    yaw = (yaw + dYaw) % (2 * math.pi);
    pitch = (pitch + dPitch).clamp(-1.05, .95).toDouble();
  }
}
