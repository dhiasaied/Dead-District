import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import 'materials.dart';
import 'mesh_kit.dart';

const _paints = [0x6b3a2e, 0x4d5c66, 0x8a8468, 0x3d4f42];

/// An abandoned saloon, 4.3 m long, facing local +Z. Built from a side
/// profile so bonnet, screens and boot have real slopes.
void buildCar(MeshKit kit, Materials m, int variant) {
  final rng = math.Random(variant * 31 + 5);
  final paint = linear(_paints[variant % _paints.length]);
  // z, belt height, roof height, half width at the belt, half width at the roof.
  const st = [
    (-2.15, .72, .72, .74, .70), (-2.05, .95, .95, .82, .78), (-1.45, 1.0, 1.0, .86, .80), (-.98, 1.0, 1.42, .87, .62), //
    (-.90, 1.0, 1.44, .87, .63), (.02, .98, 1.46, .88, .64), (.10, .98, 1.46, .88, .64), (.42, .97, 1.42, .88, .62), (1.02, .95, .97, .87, .80), (1.95, .82, .82, .82, .76), (2.15, .60, .60, .74, .70),
  ];
  const sill = .30;
  for (var i = 0; i < st.length - 1; i++) {
    final (z0, b0, r0, w0, t0) = st[i];
    final (z1, b1, r1, w1, t1) = st[i + 1];
    final cabin = i >= 2 && i <= 7;
    final screen = i == 2 || i == 7;
    final post = i == 3 || i == 5;
    for (final s in const [1.0, -1.0]) {
      List<Vector3> side(double ya, double yb, double wa, double wb, double yc, double yd, double wc, double wd) {
        final p = [Vector3(s * wa, ya, z0), Vector3(s * wb, yb, z1), Vector3(s * wc, yc, z1), Vector3(s * wd, yd, z0)];
        return s > 0 ? [p[1], p[0], p[3], p[2]] : p;
      }

      final uv = [Vector2(z0 / 2, .5), Vector2(z1 / 2, .5), Vector2(z1 / 2, 0), Vector2(z0 / 2, 0)];
      kit
        ..tint = paint
        ..quad(m.metal, side(sill, sill, w0 * .96, w1 * .96, b1, b0, w1, w0), uv, shade: const [.35, .35, 1, 1]);
      if (cabin) {
        final glass = !post && !screen;
        kit.tint = glass ? linear(rng.nextBool() ? 0x0c1013 : 0x1b2830) : paint * .8;
        kit.quad(glass ? m.glass : m.metal, side(b0, b1, w0, w1, r1, r0, t1, t0), uv);
      }
    }
    kit.tint = screen ? linear(0x1a242b) : paint * (cabin ? .92 : 1);
    kit.quad(screen ? m.glass : m.metal, [Vector3(-t0, r0, z0), Vector3(-t1, r1, z1), Vector3(t1, r1, z1), Vector3(t0, r0, z0)],
        [Vector2(0, z0 / 2), Vector2(0, z1 / 2), Vector2(.8, z1 / 2), Vector2(.8, z0 / 2)]);
  }
  // Close the nose and the tail.
  for (final (z, belt, w, s) in const [(2.15, .60, .74, 1.0), (-2.15, .72, .74, -1.0)]) {
    kit
      ..tint = paint * .8
      ..quad(m.metal, [Vector3(-w * s, sill, z), Vector3(w * s, sill, z), Vector3(w * s, belt, z), Vector3(-w * s, belt, z)], [Vector2(0, .5), Vector2(.8, .5), Vector2(.8, 0), Vector2(0, 0)], shade: const [.4, .4, 1, 1]);
  }
  kit.tint = Vector4(1, 1, 1, 1);
  for (final z in const [-1.32, 1.36]) {
    for (final x in const [-.80, .80]) {
      // One flat tyre per wreck.
      final flat = z > 0 && x > 0 ? .06 : 0.0;
      kit
        ..tint = linear(0x050505)
        ..roller(m.plain, x - x.sign * .035, .36, z, .41, .25, sides: 18)
        ..tint = Vector4(2.2, 2.2, 2.2, 1)
        ..roller(m.rubber, x, .33 - flat, z, .33, .26, sides: 18)
        ..tint = linear(0x4c4e4f)
        ..roller(m.plain, x + x.sign * .012, .33 - flat, z, .18, .26, sides: 10)
        ..tint = Vector4(1, 1, 1, 1);
    }
  }
  kit
    ..tint = linear(0x202223)
    ..box(m.plain, 0, .30, 2.12, 1.5, .24, .16)
    ..box(m.plain, 0, .32, -2.14, 1.5, .26, .14)
    ..box(m.plain, 0, .2, 0, 1.5, .14, 3.6, bottom: true)
    ..tint = linear(0xb8b4a4)
    ..box(m.glass, -.56, .60, 2.03, .30, .13, .14)
    ..box(m.glass, .56, .60, 2.03, .30, .13, .14)
    ..tint = linear(0x5a1410)
    ..box(m.glass, -.60, .72, -2.12, .26, .13, .08)
    ..box(m.glass, .60, .72, -2.12, .26, .13, .08)
    ..tint = Vector4(1, 1, 1, 1);
}

void buildBus(MeshKit kit, Materials m) {
  final paint = linear(0xb5822a);
  kit
    ..tint = paint
    ..box(m.metal, 0, .45, 0, 2.5, 1.05, 10.2, ground: .5, bottom: true)
    ..box(m.metal, 0, 2.45, 0, 2.5, .42, 10.2, bottom: true)
    ..tint = paint * .7
    ..box(m.metal, 0, 2.87, 0, 2.1, .1, 9.4);
  for (var i = 0; i <= 8; i++) {
    final z = -5.0 + i * 1.25;
    for (final x in const [-1.2, 1.2]) {
      kit
        ..tint = linear(0x26282a)
        ..box(m.plain, x, 1.5, z, .10, .95, .12);
      if (i < 8 && (i * 7 + (x > 0 ? 3 : 0)) % 5 != 0) {
        kit
          ..tint = linear(0x10181c)
          ..box(m.glass, x, 1.5, z + .625, .04, .95, 1.13);
      }
    }
  }
  kit
    ..tint = linear(0x0e1417)
    ..box(m.glass, 0, 1.5, 5.04, 2.3, .95, .05)
    ..box(m.glass, 0, 1.5, -5.04, 2.3, .95, .05)
    ..tint = linear(0x1c1c1c)
    ..box(m.plain, 0, 1.42, 0, 2.2, .06, 9.9) // floor of the cabin
    ..box(m.plain, 0, .5, 5.15, 2.4, .3, .1)
    ..tint = Vector4(1, 1, 1, 1);
  for (final z in const [-3.3, 3.2]) {
    for (final x in const [-1.12, 1.12]) {
      kit
        ..tint = linear(0x050505)
        ..roller(m.plain, x - x.sign * .03, .52, z, .60, .34, sides: 20)
        ..tint = Vector4(2.2, 2.2, 2.2, 1)
        ..roller(m.rubber, x, .48, z, .48, .34, sides: 20)
        ..tint = linear(0x4a4a48)
        ..roller(m.plain, x + x.sign * .012, .48, z, .24, .34, sides: 10)
        ..tint = Vector4(1, 1, 1, 1);
    }
  }
}

void buildBarrier(MeshKit kit, Materials m) {
  kit.tint = linear(0xd8d4c8);
  const p = [(.30, 0.0), (.30, .16), (.13, .42), (.10, .92)];
  for (var i = 0; i < 3; i++) {
    final (d0, y0) = p[i];
    final (d1, y1) = p[i + 1];
    final top = i == 2;
    for (final s in const [1.0, -1.0]) {
      kit.quad(top ? m.hazard : m.concrete, [Vector3(-1.2 * s, y0, d0 * s), Vector3(1.2 * s, y0, d0 * s), Vector3(1.2 * s, y1, d1 * s), Vector3(-1.2 * s, y1, d1 * s)],
          [Vector2(0, y0 * -.8), Vector2(2.4, y0 * -.8), Vector2(2.4, y1 * -.8), Vector2(0, y1 * -.8)], shade: i == 0 ? const [.4, .4, .9, .9] : null);
      kit.quad(m.concrete, [Vector3(1.2 * s, y0, d0 * s), Vector3(1.2 * s, y0, -d0 * s), Vector3(1.2 * s, y1, -d1 * s), Vector3(1.2 * s, y1, d1 * s)],
          [Vector2(0, y0), Vector2(.2, y0), Vector2(.2, y1), Vector2(0, y1)]);
    }
  }
  kit
    ..box(m.concrete, 0, .919, 0, 2.4, .002, .2)
    ..tint = Vector4(1, 1, 1, 1);
}

/// Street lamp leaning over local +Z.
void buildLamp(MeshKit kit, Materials m, {required bool lit}) {
  kit
    ..tint = linear(0x4a5052)
    ..cylinder(m.metal, 0, 0, 0, .13, .10, .7, sides: 8)
    ..cylinder(m.metal, 0, .7, 0, .075, .055, 5.1, sides: 8)
    ..box(m.metal, 0, 5.72, .62, .07, .07, 1.35, bottom: true)
    ..box(m.metal, 0, 5.62, 1.32, .26, .12, .52)
    ..tint = Vector4(1, 1, 1, 1);
  if (lit) kit.box(m.lampGlass, 0, 5.585, 1.32, .20, .034, .42, bottom: true);
}

void buildFireBarrel(MeshKit kit, Materials m) {
  kit
    ..tint = linear(0x7a4630)
    ..cylinder(m.metal, 0, 0, 0, .31, .31, .9, sides: 16, cap: false)
    ..cylinder(m.metal, 0, .28, 0, .325, .325, .03, sides: 16)
    ..cylinder(m.metal, 0, .58, 0, .325, .325, .03, sides: 16)
    ..tint = linear(0x1a0d06)
    ..cylinder(m.plain, 0, .74, 0, .30, .30, .02, sides: 16)
    ..tint = Vector4(1, 1, 1, 1);
}

void buildPump(MeshKit kit, Materials m) {
  kit
    ..tint = linear(0x9c9a92)
    ..box(m.concrete, 0, 0, 0, 1.3, .16, .95)
    ..tint = linear(0x9a2a20)
    ..box(m.metal, 0, .16, 0, .82, 1.25, .5)
    ..tint = linear(0xc9c4b6)
    ..box(m.metal, 0, 1.41, 0, .86, .42, .54)
    ..tint = linear(0x0b1210)
    ..box(m.glass, 0, 1.0, .255, .5, .28, .02)
    ..box(m.glass, 0, 1.0, -.255, .5, .28, .02)
    ..tint = linear(0x161616)
    ..box(m.plain, .44, .9, 0, .08, .34, .14)
    ..tint = Vector4(1, 1, 1, 1);
}

/// Air purifier: the machine the player has to restart. Screen faces +Z.
void buildPurifier(MeshKit kit, Materials m) {
  kit
    ..tint = linear(0x3f5248)
    ..box(m.metal, 0, .12, 0, 1.6, 1.15, 1.1)
    ..tint = linear(0x24282a)
    ..box(m.plain, 0, 0, 0, 1.72, .12, 1.24)
    ..box(m.plain, 0, 1.27, 0, 1.66, .08, 1.16)
    ..tint = linear(0x8c948c)
    ..cylinder(m.metal, -.42, 1.35, 0, .34, .34, .72, sides: 16)
    ..cylinder(m.metal, .42, 1.35, 0, .34, .34, .72, sides: 16)
    ..tint = linear(0x1b1d1e)
    ..cylinder(m.plain, -.42, 2.071, 0, .29, .29, .01, sides: 16)
    ..cylinder(m.plain, .42, 2.071, 0, .29, .29, .01, sides: 16);
  for (var i = 0; i < 5; i++) {
    kit.box(m.plain, -.38, .32 + i * .14, .555, .62, .05, .02);
  }
  kit
    ..tint = linear(0xc8a22a)
    ..roller(m.plain, 0, .62, -.62, .05, 1.5, sides: 8)
    ..tint = Vector4(1, 1, 1, 1);
}

void buildCrate(MeshKit kit, Materials m) {
  const s = .84, t = .07;
  kit
    ..tint = linear(0x7c5c3a)
    ..box(m.plain, 0, .03, 0, s - .06, s - .06, s - .06)
    ..tint = linear(0xa07a4e);
  for (final a in const [-1.0, 1.0]) {
    for (final b in const [-1.0, 1.0]) {
      kit
        ..box(m.plain, a * (s - t) / 2, 0, b * (s - t) / 2, t, s, t)
        ..box(m.plain, 0, a < 0 ? 0 : s - t, b * (s - t) / 2, s - 2 * t, t, t, bottom: true)
        ..box(m.plain, b * (s - t) / 2, a < 0 ? 0 : s - t, 0, t, t, s - 2 * t, bottom: true);
    }
  }
  kit.tint = linear(0x2f3a2c);
  kit.box(m.plain, 0, .33, 0, s - .04, .18, s - .04);
  kit.tint = Vector4(1, 1, 1, 1);
}

/// Bare, storm-broken tree.
void buildTree(MeshKit kit, Materials m, int seed) {
  final rng = math.Random(seed + 70);
  final base = kit.transform.clone();
  kit.tint = linear(0x4b3d31);
  void branch(Matrix4 at, double r, double len, int depth) {
    kit
      ..transform = at
      ..cylinder(m.concrete, 0, 0, 0, r, r * .68, len, sides: depth > 1 ? 7 : 5, cap: false);
    if (depth == 0) return;
    final n = depth > 2 ? 3 : 2;
    for (var i = 0; i < n; i++) {
      final next = at.clone()
        ..translateByVector3(Vector3(0, len * (i == 0 ? .97 : .6 + rng.nextDouble() * .3), 0))
        ..rotateY(i * 2.2 + rng.nextDouble() * 1.4)
        ..rotateX(.32 + rng.nextDouble() * .5);
      branch(next, r * (i == 0 ? .68 : .5), len * (.62 + rng.nextDouble() * .2), depth - 1);
    }
  }

  branch(base, .24, 2.3, 4);
  kit
    ..transform = base
    ..tint = Vector4(1, 1, 1, 1);
}
