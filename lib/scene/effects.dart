import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../core/quality.dart';
import 'materials.dart';

GradientColor _fade(List<(double, Vector4)> stops) => GradientColor(ColorGradient([for (final (t, c) in stops) ColorStop(t, c)]));
CurveFloat _curve(List<(double, double)> k) => CurveFloat(ParticleCurve([for (final (t, v) in k) ParticleKeyframe(t, v)]));

/// A burst that can be fired again and again from a small pool.
class _Bursts {
  _Bursts(Scene scene, String name, int count, ParticleSystem Function(int seed) system, SpriteMaterial material, {double stretch = 0}) {
    for (var i = 0; i < count; i++) {
      final s = system(i * 13 + 1)..looping = false;
      final e = ParticleEmitterComponent(system: s, material: material);
      if (stretch > 0) {
        e
          ..facing = BillboardFacing.velocityStretched
          ..velocityStretch = stretch;
      }
      final n = Node(name: name)
        ..addComponent(e)
        ..shadowCastingMode = ShadowCastingMode.off;
      // Parked empty until needed.
      s.duration = 1e-6;
      s.step(.05);
      scene.add(n);
      _pool.add((n, s));
    }
  }

  final List<(Node, ParticleSystem)> _pool = [];
  int _next = 0;

  void fire(Vector3 at) {
    final (n, s) = _pool[_next++ % _pool.length];
    n.position = at;
    s
      ..reset()
      ..duration = .04;
  }
}

/// Fire, smoke, rain, ash, mist, impacts and tracers.
class Effects {
  Effects(this.scene, this._m);

  final Scene scene;
  final Materials _m;
  late final _Bursts _dust, _sparks, _splinters, _ash;
  late final Node _flash, _tracer;
  late final PointLight _flashLight;
  late final UnlitMaterial _tracerMaterial;
  late ParticleSystem _rain, _motes, _mist;
  late SpriteMaterial _mistMaterial, _rainMaterial;
  double _flashLife = 0, _tracerLife = 0;
  final Node _air = Node(name: 'air');

  SpriteMaterial _sprite(Texture2D t, {bool glow = false, double soft = 0}) => SpriteMaterial(colorTexture: t)
    ..blending = glow ? MaterialBlending.additive : MaterialBlending.normal
    ..softDepthFade = soft;

  void build(Quality q) {
    final smoke = _sprite(_m.smoke), hot = _sprite(_m.glow, glow: true);
    ParticleSystem puff(int seed, Vector4 c, {int n = 12, double size = .22, double speed = 1.3, double life = .9, double up = .4}) => ParticleSystem(
          maxParticles: n, seed: seed, shape: const SphereEmitterShape(radius: .05), spawner: Spawner(bursts: [ParticleBurst(time: 0, count: n)]), //
          lifetime: UniformFloat(life * .5, life), startSpeed: UniformFloat(speed * .2, speed), startSize: UniformFloat(size * .5, size), startRotation: const UniformFloat(0, 6.28), gravity: Vector3(0, up, 0),
          modules: [
            LinearDragModule(2.6),
            SizeOverLifeModule(_curve([(0, .6), (1, 2.2)])),
            ColorOverLifeModule(_fade([(0, c), (1, Vector4(c.x, c.y, c.z, 0))])),
          ],
        );
    _dust = _Bursts(scene, 'dust', 6, (s) => puff(s, Vector4(.30, .28, .25, .55)), smoke);
    // Infected burst into dark ash instead of blood.
    _ash = _Bursts(scene, 'ash', 6, (s) => puff(s, Vector4(.035, .045, .03, .8), n: 16, size: .20, speed: 1.6, up: -.6), smoke);
    _splinters = _Bursts(scene, 'splinters', 3, (s) => puff(s, Vector4(.32, .22, .13, .8), n: 26, size: .26, speed: 3.2, life: 1.1, up: -3), smoke);
    _sparks = _Bursts(scene, 'sparks', 5, (s) => ParticleSystem(
          maxParticles: 14, seed: s, shape: const SphereEmitterShape(radius: .02), spawner: Spawner(bursts: const [ParticleBurst(time: 0, count: 14)]), //
          lifetime: const UniformFloat(.12, .42), startSpeed: const UniformFloat(1.5, 5), startSize: const UniformFloat(.012, .03), gravity: Vector3(0, -7, 0),
          modules: [ColorOverLifeModule(_fade([(0, Vector4(9, 5, 2, 1)), (1, Vector4(3, .6, .1, 0))]))],
        ), hot, stretch: .03);

    _flashLight = PointLight(color: Vector3(1, .72, .38), range: 12);
    _flash = Node(name: 'flash')
      ..addComponent(PointLightComponent(_flashLight))
      ..add(Node(name: 'flare', mesh: Mesh(SphereGeometry(radius: .035, segments: 8, rings: 6), UnlitMaterial()..baseColorFactor = Vector4(14, 8, 3, 1)))..shadowCastingMode = ShadowCastingMode.off);
    scene.add(_flash);
    _tracerMaterial = UnlitMaterial()..alphaMode = AlphaMode.blend;
    _tracer = Node(name: 'tracer', mesh: Mesh(CuboidGeometry(Vector3(.012, .012, 1)), _tracerMaterial))..shadowCastingMode = ShadowCastingMode.off;
    scene.add(_tracer);
    _flash.visible = _tracer.visible = false;

    _buildAir(q);
    scene.add(_air);
  }

  void applyQuality(Quality q) {
    _air.removeAll();
    _buildAir(q);
  }

  void _buildAir(Quality q) {
    _rain = ParticleSystem(
      maxParticles: q.rainDrops, seed: 3, shape: BoxEmitterShape(halfExtents: Vector3(11, .5, 11), direction: Vector3(.10, -1, .04)), //
      spawner: Spawner(rate: 0), lifetime: const ConstantFloat(.62), startSpeed: const UniformFloat(15, 19), startSize: const UniformFloat(.020, .034),
      startColor: ConstantColor(Vector4(.60, .68, .78, .34)),
    );
    _rainMaterial = _sprite(_m.drop);
    final weather = Node(name: 'rain')
      ..position = Vector3(0, 7.5, 0)
      ..addComponent(ParticleEmitterComponent(system: _rain, material: _rainMaterial)
        ..facing = BillboardFacing.velocityStretched
        ..velocityStretch = .028)
      ..shadowCastingMode = ShadowCastingMode.off;
    // Falling ash: slow flakes adrift around the camera.
    _motes = ParticleSystem(
      maxParticles: q.motes, seed: 5, prewarm: 4, shape: BoxEmitterShape(halfExtents: Vector3(8, 3, 8), direction: Vector3(.4, -1, .2)), //
      spawner: Spawner(rate: q.motes / 6), lifetime: const UniformFloat(4, 6), startSpeed: const UniformFloat(.15, .5), startSize: const UniformFloat(.008, .022), startRotation: const UniformFloat(0, 6.28),
      modules: [TurbulenceModule(strength: .5), ColorOverLifeModule(_fade([(0, Vector4(.5, .5, .5, 0)), (.2, Vector4(.5, .5, .48, .7)), (.8, Vector4(.4, .4, .38, .6)), (1, Vector4(.4, .4, .4, 0))]))],
    );
    _mist = ParticleSystem(
      maxParticles: q.mist, seed: 8, prewarm: 12, shape: BoxEmitterShape(halfExtents: Vector3(17, .3, 17), direction: Vector3(1, .02, .35)), //
      spawner: Spawner(rate: q.mist / 11), lifetime: const UniformFloat(8, 12), startSpeed: const UniformFloat(.15, .4), startSize: const UniformFloat(4.5, 8), startRotation: const UniformFloat(0, 6.28), startAngularVelocity: const UniformFloat(-.05, .05),
      modules: [ColorOverLifeModule(_fade([(0, Vector4(1, 1, 1, 0)), (.3, Vector4(1, 1, 1, 1)), (.7, Vector4(1, 1, 1, 1)), (1, Vector4(1, 1, 1, 0))]))],
    );
    _mistMaterial = _sprite(_m.smoke, soft: 1.2)..cameraNearFade = 2.5;
    _air
      ..add(weather)
      ..add(Node(name: 'motes')
        ..position = Vector3(0, 1.5, 0)
        ..addComponent(ParticleEmitterComponent(system: _motes, material: _sprite(_m.glow)))
        ..shadowCastingMode = ShadowCastingMode.off)
      ..add(Node(name: 'mist')
        ..position = Vector3(0, .9, 0)
        ..addComponent(ParticleEmitterComponent(system: _mist, material: _mistMaterial))
        ..shadowCastingMode = ShadowCastingMode.off);
  }

  /// A soft light hanging in the air: round, or a cone below a street lamp.
  (Node, SpriteMaterial) halo(double size, {bool cone = false}) {
    final material = _sprite(cone ? _m.beam : _m.glow, glow: true, soft: .6)..cameraNearFade = 2.5;
    final system = ParticleSystem(
      maxParticles: 1, seed: 1, prewarm: .1, shape: const SphereEmitterShape(radius: .001), spawner: Spawner(bursts: const [ParticleBurst(time: 0, count: 1)]), //
      lifetime: const ConstantFloat(1e9), startSpeed: const ConstantFloat(0), startSize: ConstantFloat(size),
    )..looping = false;
    final node = Node(name: 'halo')
      ..addComponent(ParticleEmitterComponent(system: system, material: material)..facing = cone ? BillboardFacing.axisLocked : BillboardFacing.spherical)
      ..shadowCastingMode = ShadowCastingMode.off;
    return (node, material);
  }

  /// Flames and smoke for one oil barrel.
  Node fire({double size = 1}) => Node(name: 'fire')
    ..addComponent(ParticleEmitterComponent(
      system: ParticleSystem(
        maxParticles: 40, seed: 21, prewarm: 1, shape: ConeEmitterShape(angle: .12, radius: .20 * size), spawner: Spawner(rate: 34), //
        lifetime: const UniformFloat(.45, .95), startSpeed: UniformFloat(.7 * size, 1.5 * size), startSize: UniformFloat(.26 * size, .5 * size), startRotation: const UniformFloat(0, 6.28), startAngularVelocity: const UniformFloat(-2, 2),
        modules: [
          SizeOverLifeModule(_curve([(0, .7), (.3, 1), (1, .15)])),
          ColorOverLifeModule(_fade([(0, Vector4(3.6, 1.7, .5, .0)), (.12, Vector4(3.4, 1.4, .34, .55)), (.6, Vector4(2.0, .42, .06, .4)), (1, Vector4(.3, .04, .01, 0))])),
        ],
      ),
      material: _sprite(_m.smoke, glow: true),
    ))
    ..add(smokeColumn(rate: 5, size: .5, height: 2.6))
    ..shadowCastingMode = ShadowCastingMode.off;

  Node smokeColumn({double rate = 5, double size = 1, double height = 4, double dark = .05}) => Node(name: 'smoke')
    ..addComponent(ParticleEmitterComponent(
      system: ParticleSystem(
        maxParticles: (rate * 5).ceil() + 2, seed: 4, prewarm: 5, shape: ConeEmitterShape(angle: .15, radius: .1 * size), spawner: Spawner(rate: rate), //
        lifetime: const UniformFloat(3, 5), startSpeed: UniformFloat(height * .18, height * .30), startSize: UniformFloat(size * .6, size), startRotation: const UniformFloat(0, 6.28), startAngularVelocity: const UniformFloat(-.4, .4), gravity: Vector3(.10 * size, 0, .04 * size),
        modules: [
          SizeOverLifeModule(_curve([(0, .5), (1, 3.4)])),
          ColorOverLifeModule(_fade([(0, Vector4(dark, dark, dark, 0)), (.15, Vector4(dark, dark, dark, .42)), (1, Vector4(dark * 1.6, dark * 1.6, dark * 1.7, 0))])),
        ],
      ),
      material: _sprite(_m.smoke),
    ))
    ..shadowCastingMode = ShadowCastingMode.off;

  /// Tinted vapour: a flare, a leaking valve, a chimney.
  Node coloured(int hex, {double rate = 8, double size = 1, double height = 4, double spread = .2}) {
    final c = linear3(hex);
    return Node(name: 'vapour')
      ..addComponent(ParticleEmitterComponent(
        system: ParticleSystem(
          maxParticles: (rate * 4).ceil() + 2, seed: 6, prewarm: 4, shape: ConeEmitterShape(angle: spread, radius: .1 * size), spawner: Spawner(rate: rate), //
          lifetime: const UniformFloat(2.4, 4), startSpeed: UniformFloat(height * .22, height * .40), startSize: UniformFloat(size * .5, size), startRotation: const UniformFloat(0, 6.28), startAngularVelocity: const UniformFloat(-.5, .5), gravity: Vector3(.10 * size, 0, .05 * size),
          modules: [
            LinearDragModule(.5),
            SizeOverLifeModule(_curve([(0, .4), (1, 3.0)])),
            ColorOverLifeModule(_fade([(0, Vector4(c.x, c.y, c.z, 0)), (.12, Vector4(c.x, c.y, c.z, .34)), (1, Vector4(c.x * .5, c.y * .5, c.z * .5, 0))])),
          ],
        ),
        material: _sprite(_m.smoke, soft: .5),
      ))
      ..shadowCastingMode = ShadowCastingMode.off;
  }

  void shot(Vector3 muzzle, Vector3 end) {
    _flash
      ..position = muzzle
      ..visible = true;
    _flashLife = 1;
    final d = end - muzzle;
    final len = d.length;
    if (len > 1.2) {
      _tracer
        ..scale = Vector3.all(1)
        ..localTransform = (Node.lookAtTransform(muzzle + d * .5, end)..scaleByVector3(Vector3(1, 1, len)))
        ..visible = true;
      _tracerLife = 1;
    }
  }

  void impact(Vector3 at, Vector3 direction, {required bool metal, required bool wood}) {
    final p = at - direction * .06;
    if (metal) {
      _sparks.fire(p);
    } else {
      _dust.fire(p);
      if (!wood) _sparks.fire(p);
    }
  }

  void infectedHit(Vector3 at) => _ash.fire(at);
  void glassBroken(Vector3 at) {
    _sparks.fire(at + Vector3(0, .05, 0));
    _dust.fire(at);
  }

  void crateBroken(Vector3 at) => _splinters.fire(at);

  void update(double dt, {required Vector3 camera, required double rain, required double contamination, required double lightAmount, required Quality quality}) {
    _air.position = Vector3(camera.x, 0, camera.z);
    _rain.spawner.rate = rain * quality.rainDrops / .62;
    // Mist takes the colour of the infection.
    final g = .10 + lightAmount * .30, c = contamination * contamination;
    _mistMaterial.tint = Vector4(g * (.95 - c * .25), g * (1 + c * .55), g * (1.05 - c * .75), .10 + contamination * .16);

    _flashLife = math.max(0, _flashLife - dt * 16);
    _flash.visible = _flashLife > 0;
    _flashLight.intensity = 22 * _flashLife;
    _tracerLife = math.max(0, _tracerLife - dt * 14);
    _tracer.visible = _tracerLife > 0;
    _tracerMaterial.baseColorFactor = Vector4(3, 2, 1, _tracerLife * .35);
  }
}
