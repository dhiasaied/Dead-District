import 'package:flutter_scene/scene.dart';

import '../sim/stealth.dart';
import 'materials.dart';
import 'mesh_kit.dart';

/// Draws a bottle, a radio or a flare at the current place of [kit].
void addThrowable(MeshKit kit, Materials m, ThrowKind kind, {double scale = 1}) {
  final s = scale;
  switch (kind) {
    case ThrowKind.bottle:
      kit
        ..tint = linear(0x3f7a56)
        ..cylinder(m.glass, 0, 0, 0, .042 * s, .042 * s, .17 * s, sides: 14)
        ..cylinder(m.glass, 0, .17 * s, 0, .042 * s, .016 * s, .05 * s, sides: 14)
        ..cylinder(m.glass, 0, .22 * s, 0, .016 * s, .016 * s, .07 * s, sides: 10)
        ..tint = linear(0xe3ddcb)
        ..cylinder(m.plain, 0, .05 * s, 0, .0432 * s, .0432 * s, .08 * s, sides: 14, cap: false)
        ..tint = linear(0x8d2f27)
        ..cylinder(m.plain, 0, .285 * s, 0, .019 * s, .019 * s, .018 * s, sides: 10);
    case ThrowKind.radio:
      kit
        ..tint = linear(0x9c3b32)
        ..box(m.plain, 0, 0, 0, .28 * s, .17 * s, .09 * s, bottom: true)
        ..tint = linear(0x1c1d1e)
        ..box(m.plain, -.06 * s, .03 * s, .002, .12 * s, .11 * s, .09 * s)
        ..tint = linear(0xd8d2c0)
        ..box(m.plain, .07 * s, .09 * s, .002, .10 * s, .045 * s, .09 * s)
        ..tint = linear(0xb8b6ae)
        ..cylinder(m.metal, .045 * s, .03 * s, .030 * s, .016 * s, .016 * s, .03 * s, sides: 10)
        ..cylinder(m.metal, .10 * s, .17 * s, -.02 * s, .004 * s, .003 * s, .24 * s, sides: 6)
        ..box(m.metal, 0, .19 * s, 0, .20 * s, .014 * s, .018 * s, bottom: true)
        ..box(m.metal, -.094 * s, .165 * s, 0, .012 * s, .03 * s, .018 * s)
        ..box(m.metal, .076 * s, .165 * s, 0, .012 * s, .03 * s, .018 * s);
    case ThrowKind.flare:
      kit
        ..tint = linear(0xc23a2c)
        ..cylinder(m.plain, 0, 0, 0, .020 * s, .020 * s, .24 * s, sides: 12)
        ..tint = linear(0xe9e4d6)
        ..cylinder(m.plain, 0, .07 * s, 0, .0208 * s, .0208 * s, .05 * s, sides: 12, cap: false)
        ..cylinder(m.plain, 0, .24 * s, 0, .023 * s, .021 * s, .035 * s, sides: 12);
  }
  kit.tint = linear(0xffffff);
}

Node buildThrowable(Materials m, ThrowKind kind) {
  final kit = MeshKit();
  addThrowable(kit, m, kind);
  return kit.build('throwable', static: false);
}
