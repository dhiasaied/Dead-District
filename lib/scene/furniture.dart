import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import '../sim/district.dart';
import 'materials.dart';
import 'mesh_kit.dart';

/// Pictures of the sign board, 4 columns by 8 rows.
enum Sign {
  hospital, emergency, exit, wardA, wardB, generator, surgery, exitLeft, canal, arsenal, line3, doNotCross, market, fruit, fish, bread, //
  evacuation, toxic, valve1, valve2, valve3, valve4, northGate, tank, dock, signalLamp, customs, albatros, pumpRoom, tickets, spices, quarantine;

  Rect2 get uv {
    final x = index % 4 / 4, y = index ~/ 4 / 8;
    return Rect2(x + .002, y + .002, x + .248, y + .123);
  }
}

final Vector4 _white = Vector4(1, 1, 1, 1);

/// A sign with a dark back plate, twice as wide as high.
void buildSign(MeshKit kit, Materials m, Sign sign, double x, double y, double z, double width, {bool lit = false}) {
  kit
    ..tint = linear(0x1c1f21)
    ..box(m.plain, x, y - .03, z - .035, width + .06, width / 2 + .06, .05, bottom: true)
    ..tint = _white
    ..panel(lit ? m.boardLit : m.board, x, y, z, width, width / 2, uv: sign.uv);
}

/// Cloth stretched between four corners, sagging in the middle.
void buildCloth(MeshKit kit, Materials m, List<Vector3> corners, int colour, {double sag = .25, int stripe = 0}) {
  const n = 6;
  Vector3 at(int i, int j) {
    final u = i / n, v = j / n;
    final p = (corners[0] * (1 - u) + corners[1] * u) * (1 - v) + (corners[3] * (1 - u) + corners[2] * u) * v;
    return p..y -= sag * math.sin(u * math.pi) * math.sin(v * math.pi) + sag * .25 * math.sin(u * math.pi * 6);
  }

  for (var i = 0; i < n; i++) {
    for (var j = 0; j < n; j++) {
      kit
        ..tint = linear(stripe != 0 && i.isOdd ? stripe : colour) * (.85 + .15 * math.sin(i * 2.1 + j))
        ..quad(m.cloth, [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)], List.filled(4, Vector2.zero()));
    }
  }
  kit.tint = _white;
}

/// Builds one prop at the current transform. Local +Z is its front.
void buildProp(MeshKit kit, Materials m, Prop p) {
  final rng = math.Random((p.x * 37 + p.z * 91).round());
  void c(int hex) => kit.tint = linear(hex);
  void legs(double w, double d, double h, [double t = .04]) {
    for (final x in [-w / 2 + t, w / 2 - t]) {
      for (final z in [-d / 2 + t, d / 2 - t]) {
        kit.box(m.metal, x, 0, z, t, h, t);
      }
    }
  }

  switch (p.kind) {
    case PropKind.bed:
      c(0x9aa3a6);
      legs(.92, 2.0, .42);
      kit
        ..box(m.metal, 0, .40, 0, .92, .06, 2.0, bottom: true)
        ..box(m.metal, 0, .46, -1.0, .92, .52, .04, bottom: true)
        ..box(m.metal, 0, .46, 1.0, .92, .30, .04, bottom: true);
      c(rng.nextBool() ? 0xb9bcae : 0x9fb0b2);
      kit.box(m.concrete, 0, .46, .02, .86, .16, 1.88, tile: 2);
      c(0xd6d5ca);
      kit.box(m.plain, 0, .62, -.72, .60, .09, .34);
      c(const [0x4d6b70, 0x6a6f5a, 0x74584a][rng.nextInt(3)]);
      kit.box(m.cloth, .04 * rng.nextInt(3), .615, .35, .90, .035, 1.1);
    case PropKind.gurney:
      c(0x8a9396);
      legs(.62, 1.7, .72, .03);
      kit
        ..box(m.metal, 0, .70, 0, .66, .05, 1.9, bottom: true)
        ..roller(m.metal, 0, .92, -.98, .015, .6, sides: 6);
      c(0x2f3c42);
      kit.box(m.plain, 0, .75, 0, .60, .10, 1.8);
      c(0xc9cabd);
      kit
        ..box(m.cloth, .02, .85, .2, .64, .03, 1.2)
        ..box(m.cloth, .33, .45, .3, .02, .40, .9);
    case PropKind.cabinet:
      c(const [0x8d9a94, 0x7d8a92, 0x9b978a][rng.nextInt(3)]);
      kit.box(m.metal, 0, .06, 0, .98, 1.92, .46);
      c(0x14181a);
      kit
        ..box(m.plain, 0, .12, .232, .012, 1.80, .01)
        ..box(m.plain, -.10, .95, .24, .02, .22, .03)
        ..box(m.plain, .10, .95, .24, .02, .22, .03)
        ..box(m.plain, 0, 0, 0, .90, .06, .40);
    case PropKind.shelf:
      c(0x5d666a);
      legs(2.36, .56, 2.05);
      for (var i = 0; i < 4; i++) {
        c(0x6b7478);
        kit.box(m.metal, 0, .25 + i * .55, 0, 2.36, .04, .56, bottom: true);
        for (var x = -1.0; x < 1; x += .28 + rng.nextDouble() * .3) {
          if (rng.nextDouble() < .35) continue;
          c(const [0xa38d63, 0x7f8f8c, 0x8c4436, 0x4d5f45, 0xb8b4a4][rng.nextInt(5)]);
          kit.box(m.plain, x + .1, .29 + i * .55, rng.nextDouble() * .1 - .05, .18 + rng.nextDouble() * .14, .12 + rng.nextDouble() * .26, .30);
        }
      }
    case PropKind.desk:
      c(0xa9a596);
      kit.box(m.concrete, 0, 0, .36, 3.0, 1.0, .12, tile: 2);
      c(0x4d3f33);
      kit
        ..box(m.plain, 0, 1.0, .10, 3.1, .06, .74, bottom: true)
        ..box(m.plain, -1.42, 0, -.02, .08, 1.0, .7)
        ..box(m.plain, 1.42, 0, -.02, .08, 1.0, .7);
      c(0x1a1d1f);
      kit
        ..box(m.plain, -.7, 1.06, .0, .52, .36, .05)
        ..box(m.plain, -.7, 1.06, .0, .16, .05, .16);
      c(0xc9c6b6);
      kit
        ..box(m.plain, .4, 1.06, .1, .30, .03, .21)
        ..box(m.plain, .85, 1.06, .02, .28, .06, .22);
    case PropKind.chairs:
      c(0x4a5254);
      kit.box(m.metal, 0, .34, 0, 2.3, .05, .08);
      for (final x in const [-1.05, 1.05]) {
        kit.box(m.metal, x, 0, 0, .06, .36, .5);
      }
      for (var i = 0; i < 4; i++) {
        if (rng.nextDouble() < .12) continue;
        c(0x3d6b78);
        kit
          ..box(m.plain, -.86 + i * .575, .40, .04, .5, .05, .46, bottom: true)
          ..box(m.plain, -.86 + i * .575, .45, -.20, .5, .45, .05);
      }
    case PropKind.pillar:
      c(0xd4d6cf);
      kit.box(m.tile, 0, 0, 0, .78, 4.2, .78, tile: 1.6, ground: .5);
      c(0x27406b);
      kit
        ..box(m.plain, 0, 1.9, 0, .80, .34, .80, bottom: true)
        ..tint = _white
        ..panel(m.board, 0, 1.92, .405, .60, .30, uv: (p.z > 0 ? Sign.canal : Sign.arsenal).uv);
    case PropKind.platformBench:
      c(0x50585a);
      for (final x in const [-.9, .9]) {
        kit.box(m.metal, x, 0, 0, .08, .44, .5);
      }
      c(0x7a5638);
      for (var i = 0; i < 4; i++) {
        kit.box(m.plain, 0, .44, -.18 + i * .14, 2.2, .05, .11, bottom: true);
      }
      for (var i = 0; i < 3; i++) {
        kit.box(m.plain, 0, .60 + i * .15, -.28, 2.2, .11, .05, bottom: true);
      }
    case PropKind.vending:
      c(0x7c2f24);
      kit.box(m.metal, 0, 0, 0, 1.05, 2.0, .75, ground: .5);
      c(0x0b1114);
      kit.box(m.glass, -.12, .62, .378, .70, 1.15, .02);
      for (var i = 0; i < 12; i++) {
        if (rng.nextDouble() < .55) continue;
        c(const [0xb8902e, 0x3e7a4c, 0xb0b0a8, 0x9c3a2c][rng.nextInt(4)]);
        kit.box(m.plain, -.36 + i % 4 * .16, .72 + i ~/ 4 * .34, .392, .09, .20, .01);
      }
      c(0x222526);
      kit
        ..box(m.plain, .40, 1.0, .38, .14, .5, .02)
        ..box(m.plain, -.12, .18, .38, .60, .24, .02);
    case PropKind.train:
      _train(kit, m, rng);
    case PropKind.stall:
      _stall(kit, m, rng, p.variant);
    case PropKind.produce:
      for (var i = 0; i < 4; i++) {
        kit
          ..tint = linear(0x9a7448)
          ..box(m.plain, -.42 + i % 2 * .74, i ~/ 2 * .30, i ~/ 2 * .12 - .05, .66, .28, .84);
        for (var k = 0; k < 6; k++) {
          c((p.variant == 0 ? const [0xb0532a, 0x8a3a24, 0xc0892e] : const [0x5d7a34, 0x7f8f3c, 0x44602c])[rng.nextInt(3)]);
          final r = .09 + rng.nextDouble() * .03;
          kit.cylinder(m.plain, -.62 + i % 2 * .74 + k % 3 * .20, i ~/ 2 * .30 + .24, i ~/ 2 * .12 - .26 + k ~/ 3 * .36, r, r * .5, r * 1.1, sides: 7);
        }
      }
    case PropKind.post:
      c(0x3f4a45);
      kit
        ..box(m.metal, 0, 0, 0, .46, .22, .46)
        ..cylinder(m.metal, 0, .2, 0, .11, .09, 4.7, sides: 10)
        ..box(m.metal, 0, 4.75, 0, .34, .16, .34, bottom: true);
      for (var i = 0; i < 4; i++) {
        final a = i * math.pi / 2;
        kit.quad(m.metal, [for (final (r, y) in const [(.1, 4.0), (.1, 4.1), (.9, 4.86), (.9, 4.76)]) Vector3(math.sin(a) * r, y, math.cos(a) * r)], List.filled(4, Vector2.zero()));
      }
    case PropKind.van:
      _box(kit, m, rng, const [0xb5b2a6, 0x5c7080][p.variant % 2], 2.0, 4.8, 2.2, cab: 1.25);
    case PropKind.truck:
      _truck(kit, m, p.variant);
    case PropKind.tank:
      c(p.variant == 0 ? 0xb9bab0 : 0x8f9c94);
      kit.cylinder(m.rib, 0, 0, 0, 4.7, 4.7, 8, sides: 32, tile: 3);
      c(0x6f3a26);
      for (final y in const [.0, 2.6, 5.2, 7.7]) {
        kit.cylinder(m.metal, 0, y, 0, 4.78, 4.78, .22, sides: 32, cap: false);
      }
      c(0x8d6f28);
      // A stair winding up the side.
      for (var i = 0; i < 26; i++) {
        final a = i * .075;
        final keep = kit.transform.clone();
        kit
          ..transform = keep * (Matrix4.rotationY(a)) as Matrix4
          ..box(m.metal, 0, .3 + i * .29, 5.05, .40, .05, .7, bottom: true)
          ..box(m.metal, 0, .3 + i * .29, 5.38, .04, .95, .04)
          ..transform = keep;
      }
      kit
        ..tint = _white
        ..panel(m.board, 0, 3.4, 4.80, 2.4, 1.2, uv: (p.variant == 0 ? Sign.tank : Sign.toxic).uv);
    case PropKind.silo:
      c(p.variant == 0 ? 0xa9aca8 : 0xb59a5c);
      kit
        ..cylinder(m.rib, 0, 1.2, 0, 2.15, 2.15, 6.2, sides: 22, tile: 2.4)
        ..cylinder(m.metal, 0, 7.4, 0, 2.15, .4, 1.5, sides: 22)
        ..cylinder(m.metal, 0, .3, 0, .9, 2.15, .9, sides: 22, cap: false);
      c(0x4a5052);
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        kit.box(m.metal, math.sin(a) * 1.95, 0, math.cos(a) * 1.95, .20, 1.5, .20);
      }
      for (var i = 0; i < 18; i++) {
        kit.box(m.metal, 0, .5 + i * .4, 2.26, .46, .04, .04);
      }
      kit
        ..box(m.metal, -.24, .3, 2.26, .04, 7.4, .04)
        ..box(m.metal, .24, .3, 2.26, .04, 7.4, .04);
    case PropKind.vat:
      c(0x7d8b8a);
      kit.cylinder(m.metal, 0, .35, 0, 1.55, 1.55, 1.7, sides: 22, tile: 2);
      c(0x5a6360);
      kit
        ..cylinder(m.metal, 0, 2.05, 0, 1.6, 1.0, .35, sides: 22)
        ..cylinder(m.metal, 0, .30, 0, 1.62, 1.62, .12, sides: 22);
      for (var i = 0; i < 4; i++) {
        final a = i * math.pi / 2 + .6;
        kit.box(m.metal, math.sin(a) * 1.35, 0, math.cos(a) * 1.35, .18, .4, .18);
      }
      c(0xc8a22a);
      kit.roller(m.plain, 0, 1.2, 1.62, .07, 1.4, sides: 8);
    case PropKind.pipes:
      for (final (y, z, r, hex) in const [(.32, -.18, .20, 0x8c9a94), (.32, .24, .15, 0xb8902e), (.70, .02, .14, 0x6f3a26)]) {
        c(hex);
        kit.roller(m.metal, 0, y, z, r, 8, sides: 12);
        for (var x = -3.0; x <= 3; x += 3) {
          kit.roller(m.metal, x, y, z, r + .05, .10, sides: 12);
        }
      }
      c(0x4a5052);
      for (var x = -3.6; x <= 3.6; x += 2.4) {
        kit.box(m.metal, x, 0, 0, .12, .56, .74);
      }
    case PropKind.drums:
      for (final (x, z, k) in const [(-.33, -.26, 0), (.33, -.30, 1), (.02, .34, 2)]) {
        c((const [0x3f6a86, 0xa3392a, 0xc2a02c, 0x4c6a3a])[(k + p.x.round().abs()) % 4]);
        kit
          ..cylinder(m.metal, x, 0, z, .29, .29, .88, sides: 14)
          ..cylinder(m.metal, x, .28, z, .305, .305, .03, sides: 14)
          ..cylinder(m.metal, x, .58, z, .305, .305, .03, sides: 14);
      }
    case PropKind.console:
      c(0x566064);
      kit.box(m.metal, 0, 0, -.05, 2.6, .82, .66);
      kit.quad(m.metal, [Vector3(-1.3, .82, .28), Vector3(1.3, .82, .28), Vector3(1.3, 1.2, -.38), Vector3(-1.3, 1.2, -.38)], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]);
      for (var i = 0; i < 14; i++) {
        c(const [0x9c2a20, 0xb8902e, 0x3e7a4c, 0x20262a][rng.nextInt(4)]);
        kit.box(m.plain, -1.1 + i % 7 * .36, .93 + i ~/ 7 * .10, .08 - i ~/ 7 * .19, .10, .045, .08);
      }
    case PropKind.container:
      _container(kit, m, p.variant, 0, false);
    case PropKind.stack:
      _container(kit, m, p.variant, 0, false);
      _container(kit, m, p.variant + 2, 2.6, true);
    case PropKind.craneLeg:
      c(0xb06a24);
      kit
        ..box(m.metal, 0, .7, 0, .85, 11.6, .85)
        ..box(m.hazard, 0, .7, 0, .88, 1.1, .88, tile: .8);
      c(0x2a2d2f);
      kit
        ..box(m.metal, 0, 0, 0, 1.2, .72, 1.2)
        ..tint = _white;
    case PropKind.bollard:
      c(0x2d3133);
      kit
        ..cylinder(m.metal, 0, 0, 0, .24, .16, .42, sides: 14)
        ..cylinder(m.metal, 0, .40, 0, .25, .25, .14, sides: 14);
    case PropKind.forklift:
      c(0xc2892a);
      kit
        ..box(m.metal, 0, .25, -.35, 1.1, .75, 1.5)
        ..box(m.metal, 0, 1.0, -.85, 1.1, .35, .5);
      c(0x1c1f20);
      for (final x in const [-.48, .48]) {
        kit
          ..box(m.metal, x, .9, -.95, .06, 1.15, .06)
          ..box(m.metal, x, .9, .28, .06, 1.15, .06)
          ..box(m.metal, x * .8, 0, .48, .09, 2.1, .08)
          ..box(m.metal, x * .6, .08, 1.0, .12, .05, 1.0)
          ..roller(m.rubber, x, .28, -.85, .27, .2)
          ..roller(m.rubber, x, .28, .22, .30, .2);
      }
      kit
        ..box(m.metal, 0, 2.03, -.34, 1.06, .05, 1.3, bottom: true)
        ..box(m.plain, 0, .98, -.40, .5, .10, .45);
    case PropKind.sandbags:
      for (var row = 0; row < 4; row++) {
        for (var i = 0; i < 5 - row % 2; i++) {
          kit
            ..tint = linear(0x7a705a) * (.8 + rng.nextDouble() * .35)
            ..roller(m.concrete, -1.2 + i * .6 + row % 2 * .3, .13 + row * .22, rng.nextDouble() * .08, .15, .56, sides: 8);
        }
      }
  }
  kit.tint = _white;
}

void _container(MeshKit kit, Materials m, int variant, double y, bool top) {
  final paint = linear(const [0x9c4a2c, 0x3d5f74, 0x7b8468, 0xb58a34, 0x6b6f73][variant % 5]);
  final dx = top ? (variant.isEven ? .12 : -.10) : 0.0;
  kit
    ..tint = paint
    ..box(m.rib, dx, y + .10, 0, 5.94, 2.36, 2.28, tile: 2.2, ground: .55)
    ..tint = paint * .62;
  for (final sx in const [-1.0, 1.0]) {
    for (final sz in const [-1.0, 1.0]) {
      kit.box(m.metal, dx + sx * 2.98, y, sz * 1.15, .14, 2.58, .14);
    }
    kit
      ..box(m.metal, dx, y + 2.46, sx * 1.15, 6.0, .13, .13, bottom: true)
      ..box(m.metal, dx, y, sx * 1.15, 6.0, .14, .13)
      ..box(m.metal, dx + sx * 2.98, y + 2.46, 0, .13, .13, 2.3, bottom: true)
      ..box(m.metal, dx + sx * 2.98, y, 0, .13, .14, 2.3);
  }
  // Door bars on one end.
  kit.tint = linear(0x9a9c98);
  for (final z in const [-.72, -.30, .30, .72]) {
    kit
      ..box(m.metal, dx + 3.02, y + .14, z, .04, 2.3, .04)
      ..box(m.metal, dx + 3.05, y + 1.05, z + .10, .03, .04, .22);
  }
  kit.tint = _white;
}

void _stall(MeshKit kit, Materials m, math.Random rng, int variant) {
  final (sign, cloth, stripe) = const [(Sign.fruit, 0x8c3a2c, 0xc9bea2), (Sign.fish, 0x2f5a6c, 0xc4c6bd), (Sign.spices, 0xa9702a, 0xd2c39c)][variant % 3];
  kit
    ..tint = linear(0x6e5238)
    ..box(m.plain, 0, .12, 0, 3.0, .66, 1.3)
    ..tint = linear(0x86694a)
    ..box(m.plain, 0, .78, .05, 3.2, .06, 1.6, bottom: true);
  for (var i = 0; i < 7; i++) {
    kit.box(m.plain, -1.35 + i * .45, .12, .662, .40, .64, .03);
  }
  kit.tint = linear(0x4b3a2a);
  for (final x in const [-1.52, 1.52]) {
    kit
      ..box(m.plain, x, 0, -.74, .08, 2.75, .08)
      ..box(m.plain, x, 0, .78, .08, 2.35, .08);
  }
  // Goods left behind.
  for (var i = 0; i < 5; i++) {
    if (rng.nextDouble() < .3) continue;
    final x = -1.25 + i * .62;
    kit
      ..tint = linear(0x9a7448)
      ..box(m.plain, x, .84, .30, .52, .16, .70);
    for (var k = 0; k < 6; k++) {
      kit.tint = linear(switch (variant % 3) { 0 => const [0xb0532a, 0x5d7a34, 0xc0892e, 0x8a3a24][i % 4], 1 => const [0x8fa0a6, 0x6d7f88][k % 2], _ => const [0xc07a22, 0x8a2f1c, 0xb8a03a, 0x5b4a2c][i % 4] });
      if (variant % 3 == 1) {
        kit.box(m.glass, x - .16 + k % 3 * .16, .99, .18 + k ~/ 3 * .28, .08, .05, .26);
      } else {
        kit.cylinder(m.plain, x - .16 + k % 3 * .16, .98, .16 + k ~/ 3 * .26, .085, .03, .09, sides: 7);
      }
    }
  }
  buildCloth(kit, m, [Vector3(-1.75, 2.80, -.86), Vector3(1.75, 2.80, -.86), Vector3(1.75, 2.28, 1.10), Vector3(-1.75, 2.28, 1.10)], cloth, sag: .16, stripe: stripe);
  if (rng.nextDouble() < .55) buildSign(kit, m, sign, 0, 1.78, 1.13, .95);
  kit.tint = _white;
}

/// A delivery van or any boxy vehicle, nose towards +Z.
void _box(MeshKit kit, Materials m, math.Random rng, int paint, double w, double l, double h, {required double cab}) {
  final front = l / 2, body = front - cab;
  kit
    ..tint = linear(paint)
    ..box(m.metal, 0, .45, (body - l / 2) / 2, w, h - .45, body + l / 2, ground: .6, bottom: true)
    ..box(m.metal, 0, .45, body + cab / 2, w, .72, cab, ground: .6, bottom: true)
    ..tint = linear(0x0d1417)
    ..quad(m.glass, [Vector3(-w * .46, 1.17, front - .25), Vector3(w * .46, 1.17, front - .25), Vector3(w * .42, h - .12, body), Vector3(-w * .42, h - .12, body)], List.filled(4, Vector2.zero()));
  for (final s in const [1.0, -1.0]) {
    final side = [Vector3(s * w * .46, 1.17, body), Vector3(s * w * .46, 1.17, front - .25), Vector3(s * w * .42, h - .12, body), Vector3(s * w * .42, h - .12, body)];
    kit.quad(m.glass, s > 0 ? [side[1], side[0], side[3], side[2]] : side, List.filled(4, Vector2.zero()));
    for (final z in [-l * .32, l * .33]) {
      kit
        ..tint = linear(0x050505)
        ..roller(m.plain, s * (w / 2 - .10), .42, z, .46, .24, sides: 16)
        ..tint = Vector4(2.2, 2.2, 2.2, 1)
        ..roller(m.rubber, s * (w / 2 - .06), .36, z, .36, .24, sides: 16)
        ..tint = linear(0x4c4e4f)
        ..roller(m.plain, s * (w / 2 - .05), .36, z, .18, .24, sides: 10);
    }
    kit
      ..tint = linear(0xb8b4a4)
      ..box(m.glass, s * w * .36, .72, front + .01, .26, .16, .04)
      ..tint = linear(0x5a1410)
      ..box(m.glass, s * w * .42, .85, -l / 2 - .01, .14, .30, .04)
      ..tint = linear(0x0d1417);
  }
  kit
    ..tint = linear(0x202223)
    ..box(m.plain, 0, .34, front + .04, w * .96, .22, .14)
    ..box(m.plain, 0, .34, -l / 2 - .04, w * .96, .2, .12)
    ..tint = linear(paint) * .6
    ..box(m.metal, 0, .8, -l / 2 - .012, .03, h - 1.0, .02)
    ..tint = _white;
}

/// Covered lorry. Variant 0 is the evacuation truck: tarpaulin and an open
/// back at -Z; variant 1 is a tanker.
void _truck(MeshKit kit, Materials m, int variant) {
  kit
    ..tint = linear(variant == 0 ? 0x4c5a3c : 0x8a3a28)
    ..box(m.metal, 0, .75, 2.75, 2.4, 1.0, 1.9, ground: .6, bottom: true)
    ..box(m.metal, 0, 1.75, 2.45, 2.3, 1.15, 1.3)
    ..tint = linear(0x0d1417)
    ..box(m.glass, 0, 1.92, 3.105, 2.05, .75, .02)
    ..box(m.glass, 1.155, 1.92, 2.55, .02, .7, .8)
    ..box(m.glass, -1.155, 1.92, 2.55, .02, .7, .8)
    ..tint = linear(0x24282a)
    ..box(m.metal, 0, .72, -1.0, 2.3, .22, 5.6, bottom: true)
    ..box(m.plain, 0, .5, 3.74, 2.4, .34, .14)
    ..tint = linear(0xd8d2b8)
    ..box(m.glass, -.85, 1.02, 3.70, .32, .22, .04)
    ..box(m.glass, .85, 1.02, 3.70, .32, .22, .04);
  if (variant == 0) {
    kit
      ..tint = linear(0x3f4a33)
      ..box(m.metal, 1.16, .94, -1.05, .06, .62, 5.4)
      ..box(m.metal, -1.16, .94, -1.05, .06, .62, 5.4)
      ..box(m.metal, 0, .94, 1.62, 2.3, 2.0, .06);
    // Canvas over hoops.
    const n = 8;
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi, b = (i + 1) / n * math.pi;
      Vector3 v(double t, double z) => Vector3(-math.cos(t) * 1.18, 1.55 + math.pow(math.sin(t), .6) * 1.45, z);
      for (var j = 0; j < 4; j++) {
        kit
          ..tint = linear(0x5d6648) * (.8 + .2 * ((i + j) % 2))
          ..quad(m.cloth, [v(b, -3.75 + j * 1.35), v(a, -3.75 + j * 1.35), v(a, -2.4 + j * 1.35), v(b, -2.4 + j * 1.35)], List.filled(4, Vector2.zero()));
      }
    }
    kit.tint = linear(0x86694a);
    for (final x in const [-.9, .9]) {
      kit.box(m.plain, x, 1.22, -1.05, .34, .06, 5.2, bottom: true);
    }
    buildSign(kit, m, Sign.evacuation, 0, 0, 0, .001);
  } else {
    kit.tint = linear(0xa7aaa4);
    final keep = kit.transform.clone();
    kit
      ..transform = keep * (Matrix4.rotationY(math.pi / 2)) as Matrix4
      ..roller(m.metal, 1.05, 1.95, 0, 1.05, 5.2, sides: 20)
      ..transform = keep;
  }
  for (final z in const [2.7, -1.6, -2.8]) {
    for (final x in const [-1.02, 1.02]) {
      kit
        ..tint = Vector4(2.2, 2.2, 2.2, 1)
        ..roller(m.rubber, x, .50, z, .50, .34, sides: 18)
        ..tint = linear(0x4c4e4f)
        ..roller(m.plain, x + x.sign * .012, .50, z, .24, .34, sides: 10);
    }
  }
  kit.tint = _white;
}

/// One underground carriage along local X, dead on its rails.
void _train(MeshKit kit, Materials m, math.Random rng) {
  kit
    ..tint = linear(0xb9beb8)
    ..box(m.metal, 0, .55, 0, 16, .95, 2.7, ground: .55, bottom: true)
    ..box(m.metal, 0, 2.55, 0, 16, .45, 2.7, bottom: true)
    ..tint = linear(0x27507a)
    ..box(m.metal, 0, 1.18, 0, 16.02, .16, 2.73)
    ..tint = linear(0x8f948f)
    ..box(m.metal, 0, 3.0, 0, 15.6, .16, 2.1)
    ..tint = linear(0x16191b)
    ..box(m.plain, 0, 1.46, 0, 15.6, .05, 2.5)
    ..box(m.plain, 0, .2, 0, 13, .4, 2.0);
  for (var i = 0; i <= 12; i++) {
    final x = -7.95 + i * 1.325, door = i % 4 == 1;
    for (final z in const [-1.32, 1.32]) {
      kit
        ..tint = linear(0xaab0aa)
        ..box(m.metal, x, 1.5, z, .16, 1.06, .08);
      if (i == 12) continue;
      if (door) {
        kit
          ..tint = linear(0xc48a2a)
          ..box(m.metal, x + .66, .58, z * 1.01, 1.12, 1.96, .05)
          ..tint = linear(0x0d1417)
          ..box(m.glass, x + .40, 1.6, z * 1.035, .34, .7, .02)
          ..box(m.glass, x + .92, 1.6, z * 1.035, .34, .7, .02);
      } else if (rng.nextDouble() < .8) {
        kit
          ..tint = linear(0x10181c)
          ..box(m.glass, x + .66, 1.52, z, 1.16, 1.0, .03);
      }
    }
  }
  for (final x in const [-8.0, 8.0]) {
    kit
      ..tint = linear(0x9fa59f)
      ..box(m.metal, x, .55, 0, .10, 2.4, 2.6)
      ..tint = linear(0x0d1417)
      ..box(m.glass, x + x.sign * .055, 1.6, 0, .02, .85, 2.2)
      ..tint = linear(0xd8d2b8)
      ..box(m.glass, x + x.sign * .06, .8, -.9, .02, .2, .3)
      ..box(m.glass, x + x.sign * .06, .8, .9, .02, .2, .3);
  }
  kit.tint = _white;
}

/// Machines and controls the player works on, apart from the purifier.
void buildDevice(MeshKit kit, Materials m, DeviceKind kind) {
  void c(int hex) => kit.tint = linear(hex);
  switch (kind) {
    case DeviceKind.purifier || DeviceKind.fuse:
      break;
    case DeviceKind.generator:
      c(0x9c7a24);
      kit.box(m.metal, 0, .22, 0, 2.5, 1.0, 1.1);
      c(0x24282a);
      kit
        ..box(m.plain, 0, 0, 0, 2.6, .22, 1.2)
        ..box(m.metal, -.75, 1.22, 0, .8, .32, .9)
        ..cylinder(m.metal, .85, 1.22, -.2, .09, .09, 1.3, sides: 10);
      for (var i = 0; i < 6; i++) {
        kit.box(m.plain, -.72, .40 + i * .12, .555, .85, .05, .02);
      }
      c(0x4f585b);
      kit.box(m.metal, .55, .40, .56, .95, .72, .06);
    case DeviceKind.winch:
      c(0x4f585b);
      kit
        ..box(m.metal, 0, 0, 0, .62, .85, .5)
        ..tint = linear(0xb06a24)
        ..roller(m.metal, 0, 1.0, 0, .22, .5, sides: 14)
        ..tint = linear(0x24282a)
        ..roller(m.metal, 0, 1.0, 0, .30, .05, sides: 14);
    case DeviceKind.valve:
      c(0x8c9a94);
      kit
        ..cylinder(m.metal, -.45, 0, -.05, .20, .20, 1.15, sides: 14)
        ..cylinder(m.metal, .45, 0, -.05, .20, .20, 1.15, sides: 14)
        ..roller(m.metal, 0, .95, -.05, .20, 1.5, sides: 14)
        ..cylinder(m.metal, -.45, 1.0, -.05, .27, .27, .10, sides: 14)
        ..cylinder(m.metal, .45, 1.0, -.05, .27, .27, .10, sides: 14);
    case DeviceKind.beacon:
      c(0x4f585b);
      kit
        ..box(m.metal, 0, 0, 0, .95, .16, .95)
        ..cylinder(m.metal, 0, .16, 0, .10, .08, 1.0, sides: 10)
        ..tint = linear(0xb06a24)
        ..box(m.metal, .28, .16, .28, .30, .55, .24);
  }
  kit.tint = _white;
}

/// The wheel of a valve, facing local +Z, built around its own axis.
void buildWheel(MeshKit kit, Materials m) {
  const n = 18, r = .30;
  kit.tint = linear(0xb0301f);
  for (var i = 0; i < n; i++) {
    final a = i / n * 2 * math.pi, keep = kit.transform.clone();
    kit
      ..transform = keep * (Matrix4.rotationZ(a)) as Matrix4
      ..box(m.metal, 0, r - .03, 0, 2 * math.pi * r / n + .02, .06, .06, bottom: true);
    if (i % 6 == 0) kit.box(m.metal, 0, 0, 0, .05, r, .04);
    kit.transform = keep;
  }
  kit
    ..tint = linear(0x24282a)
    ..box(m.metal, 0, -.05, 0, .10, .10, .12, bottom: true)
    ..tint = _white;
}
