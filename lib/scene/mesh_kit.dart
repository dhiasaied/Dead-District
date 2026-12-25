import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

/// Collects boxes, quads and cylinders and merges them into one mesh per
/// material, so a whole street costs a handful of draw calls.
class MeshKit {
  final Map<Material, _Batch> _batches = {};

  /// Applied to everything added until changed.
  Matrix4 transform = Matrix4.identity();

  /// Linear colour multiplied with the material.
  Vector4 tint = Vector4(1, 1, 1, 1);

  void at(double x, double y, double z, [double yaw = 0]) => transform = Matrix4.translationValues(x, y, z)..rotateY(yaw);
  void reset() => transform = Matrix4.identity();

  /// Corners run counter-clockwise seen from outside. [uv] matches them.
  void quad(Material m, List<Vector3> p, List<Vector2> uv, {List<double>? shade}) {
    final b = _batches.putIfAbsent(m, _Batch.new);
    final w = [for (final v in p) transform.transformed3(v)];
    final n = (w[1] - w[0]).cross(w[2] - w[0]);
    if (n.length2 < 1e-12) n.setFrom((w[2] - w[0]).cross(w[3] - w[0]));
    n.normalize();
    final base = b.positions.length ~/ 3;
    for (var i = 0; i < 4; i++) {
      b.positions.addAll([w[i].x, w[i].y, w[i].z]);
      b.normals.addAll([n.x, n.y, n.z]);
      b.uvs.addAll([uv[i].x, uv[i].y]);
      final s = shade?[i] ?? 1.0;
      b.colors.addAll([tint.x * s, tint.y * s, tint.z * s, tint.w]);
    }
    b.indices.addAll([base, base + 1, base + 2, base, base + 2, base + 3]);
  }

  /// A box centred on ([x], [z]) whose base is at [y].
  /// [tile] is the size in metres covered by one texture repeat.
  void box(Material m, double x, double y, double z, double w, double h, double d, {double tile = 3, bool bottom = false, double ground = 1}) {
    final x0 = x - w / 2, x1 = x + w / 2, y1 = y + h, z0 = z - d / 2, z1 = z + d / 2;
    Vector3 v(double a, double b, double c) => Vector3(a, b, c);
    List<Vector2> t(double a, double b) => [Vector2(0, b / tile), Vector2(a / tile, b / tile), Vector2(a / tile, 0), Vector2(0, 0)];
    final s = [ground, ground, 1.0, 1.0];
    quad(m, [v(x0, y, z1), v(x1, y, z1), v(x1, y1, z1), v(x0, y1, z1)], t(w, h), shade: s);
    quad(m, [v(x1, y, z0), v(x0, y, z0), v(x0, y1, z0), v(x1, y1, z0)], t(w, h), shade: s);
    quad(m, [v(x1, y, z1), v(x1, y, z0), v(x1, y1, z0), v(x1, y1, z1)], t(d, h), shade: s);
    quad(m, [v(x0, y, z0), v(x0, y, z1), v(x0, y1, z1), v(x0, y1, z0)], t(d, h), shade: s);
    quad(m, [v(x0, y1, z1), v(x1, y1, z1), v(x1, y1, z0), v(x0, y1, z0)], t(w, d));
    if (bottom) quad(m, [v(x0, y, z0), v(x1, y, z0), v(x1, y, z1), v(x0, y, z1)], t(w, d));
  }

  /// Upright cylinder or cone standing at height [y].
  void cylinder(Material m, double x, double y, double z, double r0, double r1, double h, {int sides = 12, double tile = 2, bool cap = true}) {
    for (var i = 0; i < sides; i++) {
      final a = i / sides * 2 * math.pi, b = (i + 1) / sides * 2 * math.pi;
      Vector3 v(double t, double r, double yy) => Vector3(x + math.sin(t) * r, yy, z + math.cos(t) * r);
      final u0 = i / sides * 2 * math.pi * r0 / tile, u1 = (i + 1) / sides * 2 * math.pi * r0 / tile;
      quad(m, [v(a, r0, y), v(b, r0, y), v(b, r1, y + h), v(a, r1, y + h)], [Vector2(u0, h / tile), Vector2(u1, h / tile), Vector2(u1, 0), Vector2(u0, 0)]);
      if (cap && r1 > 0) {
        final c = Vector3(x, y + h, z);
        quad(m, [v(a, r1, y + h), v(b, r1, y + h), c, c], [Vector2.zero(), Vector2(.2, 0), Vector2(.1, .1), Vector2(.1, .1)]);
      }
    }
  }

  /// A cylinder lying along the local X axis (wheels, pipes).
  void roller(Material m, double x, double y, double z, double r, double length, {int sides = 14}) {
    final keep = transform.clone();
    transform = keep * (Matrix4.translationValues(x + length / 2, y, z)..rotateZ(math.pi / 2)) as Matrix4;
    cylinder(m, 0, 0, 0, r, r, length, sides: sides);
    transform = keep * (Matrix4.translationValues(x + length / 2 - .001, y, z)..rotateZ(-math.pi / 2)) as Matrix4;
    cylinder(m, 0, 0, 0, r * .999, r * .999, .001, sides: sides);
    transform = keep;
  }

  /// A single upright or lying picture, facing local +Z.
  void panel(Material m, double x, double y, double z, double w, double h, {Rect2? uv, double z2 = 0}) {
    final r = uv ?? const Rect2(0, 0, 1, 1);
    quad(m, [Vector3(x - w / 2, y, z), Vector3(x + w / 2, y, z), Vector3(x + w / 2, y + h, z + z2), Vector3(x - w / 2, y + h, z + z2)],
        [Vector2(r.u0, r.v1), Vector2(r.u1, r.v1), Vector2(r.u1, r.v0), Vector2(r.u0, r.v0)]);
  }

  /// A decal lying on the ground.
  void floor(Material m, double x, double y, double z, double w, double d, {double tileU = 1, double tileV = 1}) {
    quad(m, [Vector3(x - w / 2, y, z + d / 2), Vector3(x + w / 2, y, z + d / 2), Vector3(x + w / 2, y, z - d / 2), Vector3(x - w / 2, y, z - d / 2)],
        [Vector2(0, tileV), Vector2(tileU, tileV), Vector2(tileU, 0), Vector2(0, 0)]);
  }

  /// Uploads everything collected so far as one node.
  Node build(String name, {bool static = true, bool shadows = true}) {
    final node = Node(name: name);
    for (final MapEntry(key: material, value: b) in _batches.entries) {
      if (b.indices.isEmpty) continue;
      node.add(Node(
        name: '$name/${material.name}',
        mesh: Mesh(
          MeshGeometry.fromArrays(
            positions: Float32List.fromList(b.positions),
            normals: Float32List.fromList(b.normals),
            texCoords: Float32List.fromList(b.uvs),
            colors: Float32List.fromList(b.colors),
            indices: b.indices,
          ),
          material,
        ),
      )
        ..shadowStatic = static
        ..shadowCastingMode = shadows ? ShadowCastingMode.on : ShadowCastingMode.off);
    }
    _batches.clear();
    return node;
  }
}

class Rect2 {
  const Rect2(this.u0, this.v0, this.u1, this.v1);
  final double u0, v0, u1, v1;
}

class _Batch {
  final List<double> positions = [], normals = [], uvs = [], colors = [];
  final List<int> indices = [];
}
