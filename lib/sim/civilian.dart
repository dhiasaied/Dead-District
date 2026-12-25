import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

/// [hiding] until found, [following] the player, [down] when hurt and in need
/// of a hand, [safe] once aboard the truck.
enum CivilianState { hiding, following, down, safe }

/// Someone to bring back alive.
class Civilian {
  Civilian(this.x, this.z, this.yaw, this.look);

  static const radius = .32, maxHealth = 60.0, pace = 4.4;

  /// Seconds before somebody left on the ground is lost.
  static const patience = 45.0;

  double x, z, yaw;
  double y = 0;

  /// Which of the three models to draw.
  final int look;
  CivilianState state = CivilianState.hiding;
  double health = maxHealth, speed = 0, stride = 0, timer = 0;

  /// 0..1 while the player holds the button next to them.
  double progress = 0;

  bool get needsPlayer => state == CivilianState.hiding || state == CivilianState.down;
  Vector3 get position => Vector3(x, y + 1.3, z);

  void turnTowards(double dx, double dz, double maxStep) {
    if (dx * dx + dz * dz < 1e-8) return;
    var d = (math.atan2(dx, dz) - yaw) % (2 * math.pi);
    if (d > math.pi) d -= 2 * math.pi;
    yaw += d.clamp(-maxStep, maxStep);
  }
}
