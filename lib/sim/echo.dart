import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import 'district.dart';

enum EchoState { follow, sniff, dig, run, bark }

/// The dog. He warns, finds hidden supplies and barks on command. The
/// infected are after people: they never harm him.
class Echo {
  Echo(this.x, this.z, this.yaw);

  static const radius = .24, pace = 6.4, rest = 16.0, barks = 5;

  double x, z, yaw;
  double y = 0, speed = 0, stride = 0;
  EchoState state = EchoState.follow;

  /// Seconds in the current state, and since the last bark and growl.
  double timer = 0, sinceBark = 9, sinceGrowl = 9;

  /// Seconds before he can be sent out again, and before the next warning.
  double tired = 0, calm = 2;
  double targetX = 0, targetZ = 0, stuck = 0;

  /// Metres covered in the last step.
  double moved = 0;
  int left = 0;
  Loot? scent;

  /// Supplies he could not get to.
  final Set<Loot> lost = {};

  Vector3 get position => Vector3(x, y + .5, z);

  void enter(EchoState next) {
    state = next;
    timer = 0;
  }

  void turnTowards(double dx, double dz, double maxStep) {
    if (dx * dx + dz * dz < 1e-8) return;
    var d = (math.atan2(dx, dz) - yaw) % (2 * math.pi);
    if (d > math.pi) d -= 2 * math.pi;
    yaw += d.clamp(-maxStep, maxStep);
  }
}
