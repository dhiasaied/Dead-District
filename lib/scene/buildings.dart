import 'dart:math' as math;

import 'package:flutter_scene/scene.dart' show Material;
import 'package:vector_math/vector_math.dart';

import '../sim/district.dart';
import 'materials.dart';
import 'mesh_kit.dart';

/// Raises a ruined block from its footprint: jagged walls, broken windows,
/// sills, shutters and bent reinforcing bars.
void buildRuin(MeshKit kit, Materials m, BuildingPlan b) {
  final rng = math.Random(b.seed * 7919);
  final wall = b.style == WallStyle.brick ? m.brick : m.concrete;
  final tones = b.style == WallStyle.brick ? const [0xf0dcd0, 0xc9b8ad, 0xffe9d9] : const [0xcfd3d8, 0xa9afb8, 0xe0dcd2];
  final tone = linear(tones[b.seed % 3]);
  const fh = BuildingPlan.floorHeight;
  final top = b.height;
  var lowest = top;

  for (final (origin, dir, normal, length) in [
    (Vector3(b.x0, 0, b.z1), Vector3(1, 0, 0), Vector3(0, 0, 1), b.x1 - b.x0),
    (Vector3(b.x1, 0, b.z0), Vector3(-1, 0, 0), Vector3(0, 0, -1), b.x1 - b.x0),
    (Vector3(b.x1, 0, b.z1), Vector3(0, 0, -1), Vector3(1, 0, 0), b.z1 - b.z0),
    (Vector3(b.x0, 0, b.z0), Vector3(0, 0, 1), Vector3(-1, 0, 0), b.z1 - b.z0),
  ]) {
    final bays = math.max(1, (length / 3.3).round()), w = length / bays;
    // Jagged skyline: two heights per bay, eaten away from one corner.
    final bite = rng.nextDouble() * bays * 2, depth = b.floors > 1 ? 2 + rng.nextDouble() * 5 : .4;
    final h = List.generate(bays * 2 + 1, (i) {
      final hole = math.max(0, 1 - (i - bite).abs() / 3.2) * depth;
      return math.max(top * .55, top - hole - (rng.nextDouble() < .5 ? rng.nextDouble() * .9 : 0));
    });
    h[0] = h[bays * 2] = top - .5; // corners meet their neighbours
    for (final v in h) {
      lowest = math.min(lowest, v);
    }

    Vector3 at(double s, double y, [double out = 0]) => origin + dir * s + normal * out + Vector3(0, y, 0);
    kit.tint = tone;
    for (var i = 0; i < bays * 2; i++) {
      final s0 = i * w / 2, s1 = s0 + w / 2;
      const tile = 3.0, low = 1.6;
      List<Vector2> uv(double a, double b0, double c, double d) => [Vector2(s0 / tile, -a / tile), Vector2(s1 / tile, -b0 / tile), Vector2(s1 / tile, -c / tile), Vector2(s0 / tile, -d / tile)];
      kit.quad(wall, [at(s0, 0), at(s1, 0), at(s1, low), at(s0, low)], uv(0, 0, low, low), shade: const [.38, .38, 1, 1]);
      kit.quad(wall, [at(s0, low), at(s1, low), at(s1, h[i + 1]), at(s0, h[i])], uv(low, low, h[i + 1], h[i]));
      // Inner face and broken edge, only where they can be seen.
      final y = math.min(h[i], h[i + 1]) - 5;
      kit.quad(wall, [at(s1, y, -.4), at(s0, y, -.4), at(s0, h[i], -.4), at(s1, h[i + 1], -.4)], uv(y, y, h[i], h[i + 1]), shade: const [.4, .4, .7, .7]);
      kit.quad(m.concrete, [at(s0, h[i]), at(s1, h[i + 1]), at(s1, h[i + 1], -.4), at(s0, h[i], -.4)], uv(0, 0, .4, .4));
      if (rng.nextDouble() < .34 && b.floors > 1) {
        final p = at(s0 + w * .25, (h[i] + h[i + 1]) / 2 - .1, -.2);
        kit.box(m.rubber, p.x, p.y, p.z, .035, .5 + rng.nextDouble() * 1.1, .035);
      }
    }

    for (var bay = 0; bay < bays; bay++) {
      final s = (bay + .5) * w;
      final cap = math.min(h[bay * 2], math.min(h[bay * 2 + 1], h[bay * 2 + 2]));
      for (var f = 0; f < b.floors; f++) {
        final y = f * fh + (f == 0 ? .25 : .95), hh = f == 0 ? 2.45 : 1.75, ww = f == 0 ? w * .72 : 1.45;
        if (y + hh + .3 > cap) continue;
        if (f == 0 && rng.nextDouble() < .42) {
          kit.tint = linear(const [0x5c6a70, 0x6b5a4a, 0x4a5a50][rng.nextInt(3)]);
          _wallQuad(kit, m.metal, at, s, y - .15, ww, hh, .03, const Rect2(0, 0, 1.2, 1));
          continue;
        }
        // One cell of the 4 x 4 window sheet; the lit one stays rare.
        var cell = rng.nextInt(16);
        if (cell == 10 && rng.nextDouble() < .8) cell = 0;
        final u = (cell % 4) / 4, v = (cell ~/ 4) / 4;
        kit.tint = Vector4(1, 1, 1, 1);
        _wallQuad(kit, m.windows, at, s, y, ww, hh, .03, Rect2(u + .004, v + .004, u + .246, v + .246));
        if (f > 0) {
          kit.tint = tone * .8;
          final p = at(s, y - .14, .09);
          final along = dir.x != 0;
          kit.box(m.concrete, p.x, p.y, p.z, along ? ww + .3 : .18, .13, along ? .18 : ww + .3, bottom: true);
        }
      }
    }
    if (b.floors > 1) {
      // String course above the shopfronts; X runs own the corners.
      final along = dir.x != 0;
      final p = at(length / 2, fh - .25, .1);
      kit.tint = tone * .72;
      kit.box(m.concrete, p.x, p.y, p.z, along ? length + .4 : .2, .28, along ? .2 : length, bottom: true);
    }
  }
  // A closed slab below the broken edge hides the hollow inside.
  kit.tint = tone * .6;
  final slab = lowest - .35;
  kit.box(m.concrete, (b.x0 + b.x1) / 2, slab - .3, (b.z0 + b.z1) / 2, b.x1 - b.x0 - .82, .3, b.z1 - b.z0 - .82);
  kit.tint = Vector4(1, 1, 1, 1);
}

void _wallQuad(MeshKit kit, Material material, Vector3 Function(double, double, [double]) at, double s, double y, double w, double h, double out, Rect2 r) {
  kit.quad(material, [at(s - w / 2, y, out), at(s + w / 2, y, out), at(s + w / 2, y + h, out), at(s - w / 2, y + h, out)],
      [Vector2(r.u0, r.v1), Vector2(r.u1, r.v1), Vector2(r.u1, r.v0), Vector2(r.u0, r.v0)]);
}

/// Dead towers beyond the quarantine walls.
void buildSkyline(MeshKit kit, Materials m) {
  final rng = math.Random(99);
  for (var i = 0; i < 64; i++) {
    final a = i / 64 * 2 * math.pi + rng.nextDouble() * .06, r = 66 + rng.nextDouble() * 80;
    final w = 9 + rng.nextDouble() * 11, d = 9 + rng.nextDouble() * 9, h = 14 + rng.nextDouble() * rng.nextDouble() * 62;
    final g = .35 + rng.nextDouble() * .3;
    kit
      ..tint = Vector4(g, g, g * 1.05, 1)
      ..at(math.sin(a) * r, 0, math.cos(a) * r, a + rng.nextDouble() * .5)
      ..box(m.windows, 0, 0, 0, w, h, d, tile: 13)
      ..box(m.windows, w * .16, h, d * .1, w * .5, h * .12 + 2, d * .6, tile: 13);
    if (rng.nextDouble() < .3) kit.box(m.rubber, 0, h, 0, .4, 9, .4);
  }
  kit
    ..reset()
    ..tint = Vector4(1, 1, 1, 1);
}
