import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

/// A solid obstacle standing on the ground.
sealed class Collider {
  Collider(this.height);

  /// Height in metres; bullets fly over anything lower than their path.
  final double height;

  /// Disabled colliders (a smashed crate, an open door) block nothing.
  bool enabled = true;

  /// Pushes a circle at ([x], [z]) out of the obstacle.
  /// Returns the corrected centre, or null when there is no contact.
  (double, double)? resolve(double x, double z, double radius);

  /// Distance along a ray to the obstacle, or null when it misses.
  double? raycast(Vector3 origin, Vector3 direction);

  bool contains(double x, double z, double margin);
}

class BoxCollider extends Collider {
  BoxCollider(this.minX, this.minZ, this.maxX, this.maxZ, super.height);

  factory BoxCollider.centered(double x, double z, double w, double d, double h) =>
      BoxCollider(x - w / 2, z - d / 2, x + w / 2, z + d / 2, h);

  final double minX, minZ, maxX, maxZ;

  @override
  (double, double)? resolve(double x, double z, double radius) {
    final nx = x.clamp(minX, maxX).toDouble(), nz = z.clamp(minZ, maxZ).toDouble();
    final dx = x - nx, dz = z - nz;
    final d2 = dx * dx + dz * dz;
    if (d2 >= radius * radius) return null;
    if (d2 > 1e-12) {
      final d = math.sqrt(d2);
      return (nx + dx / d * radius, nz + dz / d * radius);
    }
    // Centre is inside: leave through the nearest side.
    final left = x - minX, right = maxX - x, back = z - minZ, front = maxZ - z;
    final m = math.min(math.min(left, right), math.min(back, front));
    if (m == left) return (minX - radius, z);
    if (m == right) return (maxX + radius, z);
    if (m == back) return (x, minZ - radius);
    return (x, maxZ + radius);
  }

  @override
  double? raycast(Vector3 origin, Vector3 direction) {
    var near = 0.0, far = double.infinity;
    for (final (o, d, lo, hi) in [
      (origin.x, direction.x, minX, maxX),
      (origin.y, direction.y, 0.0, height),
      (origin.z, direction.z, minZ, maxZ),
    ]) {
      if (d.abs() < 1e-9) {
        if (o < lo || o > hi) return null;
        continue;
      }
      final a = (lo - o) / d, b = (hi - o) / d;
      near = math.max(near, math.min(a, b));
      far = math.min(far, math.max(a, b));
      if (near > far) return null;
    }
    return near;
  }

  @override
  bool contains(double x, double z, double margin) =>
      x > minX - margin && x < maxX + margin && z > minZ - margin && z < maxZ + margin;
}

class CircleCollider extends Collider {
  CircleCollider(this.x, this.z, this.radius, super.height);

  final double x, z, radius;

  @override
  (double, double)? resolve(double px, double pz, double r) {
    final dx = px - x, dz = pz - z, reach = r + radius;
    final d2 = dx * dx + dz * dz;
    if (d2 >= reach * reach) return null;
    final d = math.sqrt(d2);
    if (d < 1e-6) return (x + reach, z);
    return (x + dx / d * reach, z + dz / d * reach);
  }

  @override
  double? raycast(Vector3 origin, Vector3 direction) =>
      rayCylinder(origin, direction, x, z, radius, 0, height);

  @override
  bool contains(double px, double pz, double margin) {
    final dx = px - x, dz = pz - z, reach = radius + margin;
    return dx * dx + dz * dz < reach * reach;
  }
}

/// Distance to an upright cylinder, or null. Caps are ignored on purpose:
/// nothing in the game is shot from directly above.
double? rayCylinder(Vector3 o, Vector3 d, double cx, double cz, double r, double y0, double y1) {
  final ox = o.x - cx, oz = o.z - cz;
  final a = d.x * d.x + d.z * d.z;
  if (a < 1e-9) return null;
  final b = ox * d.x + oz * d.z, c = ox * ox + oz * oz - r * r;
  if (c < 0) return null; // already inside
  final disc = b * b - a * c;
  if (disc < 0) return null;
  final t = (-b - math.sqrt(disc)) / a;
  if (t < 0) return null;
  final y = o.y + d.y * t;
  return y >= y0 && y <= y1 ? t : null;
}

double? raySphere(Vector3 o, Vector3 d, Vector3 centre, double r) {
  final m = o - centre;
  final b = m.dot(d), c = m.length2 - r * r;
  if (c > 0 && b > 0) return null;
  final disc = b * b - c;
  if (disc < 0) return null;
  return math.max(0, -b - math.sqrt(disc));
}
