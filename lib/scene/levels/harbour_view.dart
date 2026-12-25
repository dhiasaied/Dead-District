import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../../sim/game_sim.dart';
import '../../sim/levels/harbour.dart';
import '../district_view.dart';
import '../furniture.dart';
import '../materials.dart';
import '../mesh_kit.dart';
import '../rig.dart';

/// Level 6: a storm, a quay and a boat that is late.
class HarbourView extends DistrictView {
  HarbourView(super.scene, super.m, super.fx, super.district);

  static const _sea = -1.5, _berth = -24.4;
  double _leaving = 0;
  late final Node _boat, _gangway, _sweep;
  late final PointLight _boatLight;
  late final SpotLight _beam;
  late final PhysicallyBasedMaterial _waves;

  @override
  List<Shot> get shots => [
        (Vector3(3, 2.0, -6), Vector3(1, 2.4, -9), Vector3(-26, 5, -22)),
        (Vector3(-1, 1.6, 17), Vector3(1, 1.8, 12), Vector3(3, 1.6, -18)),
        (Vector3(-14, 2.4, -18), Vector3(-9, 2.2, -18.4), Vector3(10, 1.6, -16)),
      ];

  @override
  void scenery() {
    final kit = MeshKit()..tint = linear(0xb2b5b6);
    ground(kit, m.asphalt, -50, -10, 50, 50);
    ground(kit, m.concrete, -50, Harbour.quay, 50, -10, tile: 4);
    kit
      ..tint = linear(0x6f7476)
      ..quad(m.concrete, [Vector3(50, -3, Harbour.quay), Vector3(-50, -3, Harbour.quay), Vector3(-50, 0, Harbour.quay), Vector3(50, 0, Harbour.quay)], [Vector2(0, 1), Vector2(25, 1), Vector2(25, 0), Vector2(0, 0)])
      ..tint = white
      ..box(m.hazard, 0, 0, Harbour.quay + .16, 82, .16, .30, tile: .8);
    // Rails of the crane and old tyres as fenders.
    kit.tint = linear(0x6a5a4a);
    for (final z in const [-17.5, -9.5]) {
      kit.box(m.metal, 0, 0, z, 80, .035, .09);
    }
    for (var x = -34.0; x < 36; x += 5) {
      kit
        ..at(x, -.7, Harbour.quay - .12, math.pi / 2)
        ..tint = Vector4(1.6, 1.6, 1.6, 1)
        ..roller(m.rubber, 0, 0, 0, .5, .24, sides: 14);
    }
    kit
      ..reset()
      ..tint = linear(0xb8902e) * .7;
    for (var x = -30.0; x < 31; x += 3) {
      kit.floor(paint, x, .006, -11.4, 1.8, .14);
    }
    litter(kit, math.Random(61), 150, -35, -19, 35, 34);
    add(kit.build('ground', shadows: false));

    _waves = PhysicallyBasedMaterial(normalTexture: m.water.normalTexture)
      ..name = 'sea'
      ..metallicFactor = 0
      ..roughnessFactor = .14
      ..normalScale = .9
      ..baseColorFactor = linear(0x0e1a20);
    final sea = MeshKit();
    ground(sea, _waves, -160, -200, 160, Harbour.quay, y: _sea, tile: 9, step: 40);
    add(sea.build('sea', shadows: false));

    ruins();
    streetLamps(const {0, 1, 2, 3}, colour: 0xffc070, power: 48);
    fires();
    district.fires.forEach(fireLight);
    _crane();
    _edges();
    _buildBoat();

    // The turning signal lamp.
    final b = district.devices.first;
    _beam = SpotLight(color: Vector3(1, .82, .5), intensity: 0, range: 40, innerConeAngle: .07, outerConeAngle: .24, direction: Vector3(0, 0, -1));
    _sweep = Node(name: 'signal')
      ..position = Vector3(b.x, 1.55, b.z)
      ..addComponent(SpotLightComponent(_beam));
    add(_sweep);
  }

  void _crane() {
    final kit = MeshKit()..tint = linear(0xb06a24);
    // The legs are props; this is everything above them.
    kit
      ..box(m.metal, -28.5, 12, -13.5, 11.2, .9, .9, bottom: true)
      ..box(m.metal, -28.5, 12, -17.5, 11.2, .8, .7, bottom: true)
      ..box(m.metal, -28.5, 12, -9.5, 11.2, .8, .7, bottom: true)
      ..box(m.metal, -33.5, 12, -13.5, .8, .8, 9, bottom: true)
      ..box(m.metal, -23.5, 12, -13.5, .8, .8, 9, bottom: true);
    for (final x in const [-30.2, -26.8]) {
      kit.box(m.metal, x, 13.4, -24, .5, 1.1, 40, bottom: true);
      for (var z = -43.0; z < -5; z += 3) {
        kit.box(m.metal, x, 12.9, z, .14, .6, .14);
      }
    }
    kit
      ..box(m.metal, -28.5, 12.8, -10, 4.2, 3.0, 4.0)
      ..tint = linear(0x9db0b4)
      ..box(m.glass, -28.5, 11.2, -20, 1.6, 1.6, 1.8, bottom: true)
      ..tint = linear(0x24282a);
    for (final x in const [-29.2, -27.8]) {
      kit.box(m.plain, x, 6.6, -27, .04, 7, .04);
    }
    kit
      ..tint = linear(0x9c4a2c)
      ..box(m.rib, -28.5, 4.0, -27, 6.0, 2.6, 2.4, tile: 2.2, bottom: true)
      ..tint = white;
    add(kit.build('crane'));
  }

  void _edges() {
    final kit = MeshKit();
    for (final (x, z, w) in const [(-36.7, -3.5, 35.0), (36.7, -3.5, 35.0)]) {
      barricade(kit, x, z, x < 0 ? math.pi / 2 : -math.pi / 2, w);
    }
    kit
      ..at(0, 0, 35.98, math.pi)
      ..tint = white;
    buildSign(kit, m, Sign.customs, 0, 3.2, .1, 3.4);
    // The dock number on a mast.
    kit
      ..at(9.8, 0, -18.6, .0)
      ..tint = linear(0x4a5052)
      ..cylinder(m.metal, 0, 0, -.08, .07, .06, 4.4, sides: 8)
      ..tint = white;
    buildSign(kit, m, Sign.dock, 0, 3.3, .02, 1.9, lit: true);
    kit.at(-1.6, 0, -17.6);
    buildSign(kit, m, Sign.signalLamp, 0, 1.0, .02, 1.0);
    kit
      ..tint = linear(0x4a5052)
      ..box(m.metal, 0, 0, -.05, .06, 1.0, .06)
      ..reset()
      ..tint = white;
    // Lights of another shore.
    final rng = math.Random(8);
    for (var i = 0; i < 26; i++) {
      kit.box(m.lampGlass, rng.nextDouble() * 260 - 130, 2 + rng.nextDouble() * 9, -168 - rng.nextDouble() * 20, .5, .5, .5);
    }
    add(kit.build('edges', shadows: false));
  }

  void _buildBoat() {
    final kit = MeshKit();
    // Hull along X, bow towards -X. x, half width, height of the deck.
    const st = [(-10.0, .10, 2.6), (-8.4, 1.1, 2.3), (-6.0, 2.1, 1.95), (-2.0, 2.75, 1.7), (4.0, 2.85, 1.65), (8.0, 2.6, 1.75), (9.0, 2.3, 1.8)];
    for (var i = 0; i < st.length - 1; i++) {
      final (x0, w0, d0) = st[i];
      final (x1, w1, d1) = st[i + 1];
      for (final s in const [1.0, -1.0]) {
        for (final (a, b, hex) in const [(-.9, .25, 0x7a241b), (.25, 1.0, 0x24303a)]) {
          double y(double t, double deck) => t < 1 ? t : deck;
          double w(double t, double half) => half * (t < 0 ? .62 : (t < 1 ? .86 : 1));
          final p = [Vector3(x0, y(a, d0), s * w(a, w0)), Vector3(x1, y(a, d1), s * w(a, w1)), Vector3(x1, y(b, d1), s * w(b, w1)), Vector3(x0, y(b, d0), s * w(b, w0))];
          kit
            ..tint = linear(hex)
            ..quad(m.metal, s > 0 ? p : [p[1], p[0], p[3], p[2]], [Vector2(x0 / 3, 1), Vector2(x1 / 3, 1), Vector2(x1 / 3, 0), Vector2(x0 / 3, 0)]);
        }
        // Rail.
        kit
          ..tint = linear(0xd8d4c8)
          ..box(m.metal, (x0 + x1) / 2, (d0 + d1) / 2 + .75, s * (w0 + w1) / 2 * .97, x1 - x0, .05, .05)
          ..box(m.metal, x0, d0, s * w0 * .97, .05, .8, .05);
      }
      kit
        ..tint = linear(0x6b5a44)
        ..quad(m.plain, [Vector3(x0, d0 - .12, w0), Vector3(x1, d1 - .12, w1), Vector3(x1, d1 - .12, -w1), Vector3(x0, d0 - .12, -w0)], List.filled(4, Vector2.zero()));
    }
    kit
      ..tint = linear(0x24303a)
      ..quad(m.metal, [Vector3(9, -.9, 1.4), Vector3(9, -.9, -1.4), Vector3(9, 1.8, -2.3), Vector3(9, 1.8, 2.3)], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
      // Wheelhouse.
      ..tint = linear(0xd2cec0)
      ..box(m.metal, 3.6, 1.5, 0, 4.6, 2.1, 3.4)
      ..box(m.metal, 2.6, 3.6, 0, 2.6, 1.7, 2.6)
      ..tint = linear(0xb06a24)
      ..box(m.metal, 2.6, 5.3, 0, 3.0, .12, 3.0)
      ..cylinder(m.metal, 5.2, 3.6, 0, .55, .45, 1.9, sides: 14)
      ..tint = white
      ..box(m.lampGlass, 1.28, 4.35, 0, .03, .55, 2.2)
      ..box(m.lampGlass, 2.6, 4.35, 1.31, 1.9, .55, .03)
      ..box(m.lampGlass, 3.4, 2.35, 1.71, 2.6, .5, .03)
      ..tint = linear(0x4a5052)
      ..cylinder(m.metal, 2.6, 5.4, 0, .06, .04, 2.6, sides: 8)
      ..tint = white
      ..cylinder(m.lampGlass, 2.6, 7.9, 0, .12, .12, .2, sides: 8)
      ..at(-6.6, 0, 1.86, .10);
    buildSign(kit, m, Sign.albatros, 0, .95, .12, 1.4, lit: true);
    kit.reset();
    _boat = kit.build('boat', static: false)
      ..add(Node(name: 'boat light')
        ..position = Vector3(-1, 4.6, 1)
        ..addComponent(PointLightComponent(_boatLight = PointLight(color: Vector3(1, .85, .6), range: 17))));
    add(_boat);
    final plank = MeshKit()
      ..tint = linear(0x8a8f8c)
      ..box(m.metal, 0, 0, 0, 1.5, .08, 3.4, bottom: true)
      ..tint = linear(0xc8a22a);
    for (final x in const [-.72, .72]) {
      plank.box(m.plain, x, .08, 0, .04, .9, .04);
      plank.box(m.plain, x, .9, 0, .04, .05, 3.4, bottom: true);
    }
    _gangway = plank.build('gangway', static: false)
      ..position = Vector3(5, .16, -21.4)
      ..rotation = turnX(.06);
    add(_gangway);
  }

  @override
  void animate(double dt, GameSim sim) {
    m.water.normalScale = .3;
    _waves.normalTextureTransform = TextureTransform(offset: Vector2(clock * .012, clock * .03));
    // The boat comes from the open sea and slows down along the quay.
    final t = sim.siege, left = 1 - t;
    final away = sim.phase == GamePhase.won;
    _leaving = away ? _leaving + dt * (.15 + _leaving * .06).clamp(0, .9) : 0;
    final x = 5 + 95 * left * left * left - _leaving;
    _boat
      ..visible = t > .12
      ..position = Vector3(x, _sea + .25 + math.sin(clock * .9) * .12, _berth - left * 9 - _leaving * .5)
      ..rotation = turnX(math.sin(clock * .7) * .025) * turnZ(math.sin(clock * .55 + 1) * .02);
    _boatLight.intensity = t > .12 ? 16 : 0;
    _gangway.visible = sim.exitOpen && !away;
    final called = district.devices.first.active;
    _beam.intensity = called ? 160 : 0;
    _sweep.rotation = turnY(clock * 1.5) * turnX(.02);
  }
}
