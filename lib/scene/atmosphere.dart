import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../core/quality.dart';
import '../sim/district.dart' show Ambience;
import 'materials.dart';

/// Colours of the sky at one hour of the day, linear.
class _Sky {
  const _Sky(this.hour, this.zenith, this.horizon, this.light, this.power, this.ambient, this.exposure);
  final double hour;
  final int zenith, horizon, light;
  final double power, ambient, exposure;
}

/// Sky, sun and moon, fog, contamination tint, colour grading and quality.
class Atmosphere {
  Atmosphere(this.scene, this._m);

  static const _day = <_Sky>[
    _Sky(0, 0x0a1220, 0x1c2a3c, 0x8fb0dc, 1.6, .50, 1.35),
    _Sky(5, 0x0f1a2c, 0x33404f, 0x8fb0dc, 1.4, .55, 1.3),
    _Sky(6.6, 0x2f4a66, 0xb8967c, 0xffb88c, 2.6, .74, 1.12),
    _Sky(9, 0x5a7188, 0xa9b4bb, 0xfff0dc, 2.7, .95, .95),
    _Sky(15, 0x586e84, 0xa6b0b6, 0xfff0dc, 2.7, .95, .95),
    _Sky(18, 0x34506e, 0x9a8c86, 0xffb488, 3.8, .80, 1.12),
    _Sky(19.0, 0x283f5e, 0x80747a, 0xffa67a, 3.0, .72, 1.24),
    _Sky(19.4, 0x203250, 0x4e586c, 0xa9bbe0, 1.6, .62, 1.28),
    _Sky(21, 0x101b2d, 0x26364a, 0x8fb0dc, 1.7, .54, 1.35),
    _Sky(24, 0x0a1220, 0x1c2a3c, 0x8fb0dc, 1.6, .50, 1.35),
  ];

  final Scene scene;
  final Materials _m;
  final GradientSkySource _sky = GradientSkySource(sunSharpness: 900);
  late final SkyEnvironment _environment;
  final DirectionalLight _sun = DirectionalLight(shadowCascadeCount: 2, shadowMaxDistance: 42, shadowMapResolution: 1024, shadowNormalBias: .04, cacheStaticShadows: true, shadowAmbientStrength: .30);
  late final Node _clouds;
  late final UnlitMaterial _cloudMaterial;
  double _vision = 0, _clock = 0, _bakedHour = -99;
  Ambience? _baked;

  void build(Quality q) {
    _environment = SkyEnvironment(_sky, faceResolution: 64);
    scene
      ..skybox = Skybox(_sky)
      ..skyEnvironment = _environment
      ..directionalLight = _sun
      ..toneMapping = ToneMappingMode.aces;
    _cloudMaterial = UnlitMaterial(colorTexture: _m.clouds)
      ..name = 'clouds'
      ..alphaMode = AlphaMode.blend
      ..doubleSided = true
      ..baseColorTextureTransform = TextureTransform(scale: Vector2(4, 3));
    _clouds = Node(name: 'clouds', mesh: Mesh(SphereGeometry(radius: 320, segments: 32, rings: 16), _cloudMaterial))
      ..shadowCastingMode = ShadowCastingMode.off
      ..raycastable = false;
    scene.add(_clouds);
    scene.fog
      ..enabled = true
      ..mode = FogMode.exponential
      ..cutoffDistance = 250;
    scene.postProcess
      ..dither = true
      ..colorGrading.enabled = true
      ..vignette.enabled = true
      ..vignette.radius = .82
      ..filmGrain.enabled = true;
    applyQuality(q);
  }

  void applyQuality(Quality q) {
    scene
      ..renderScale = q.renderScale
      ..antiAliasingMode = AntiAliasingMode.auto;
    scene.renderQuality
      ..tier = switch (q) { Quality.low => RenderQualityTier.low, Quality.medium => RenderQualityTier.medium, Quality.high => RenderQualityTier.high }
      ..adaptive = true
      ..targetFrameRate = q.targetFps
      ..minRenderScale = .6;
    _sun.castsShadow = q.moonShadows;
    scene.ambientOcclusion
      ..enabled = q.ambientOcclusion
      ..radius = .5
      ..intensity = 1.2;
    scene.screenSpaceReflections
      ..enabled = q.reflections
      ..maxDistance = 18
      // Full resolution: in flutter_scene 0.25.1 the half-resolution trace
      // binds its vertices before its pipeline, which the web backend refuses.
      ..maxSteps = 32;
    scene.postProcess.bloom
      ..enabled = q.bloom
      ..threshold = 1.1
      ..intensity = .22;
  }

  static final Vector3 _coolShadows = Vector3(.40, .50, .62), _warmLights = Vector3(.60, .51, .40);

  Vector3 _mix(Vector3 a, Vector3 b, double t) => a * (1 - t) + b * t;

  void update(double dt, {required Ambience ambience, required double power, required double hour, required double rain, required double contamination, required double lightning, required double health, required double stamina, required double sinceHurt, required bool vision, required bool gentle, required Vector3 camera}) {
    _clock += dt;
    _vision += ((vision ? 1 : 0) - _vision) * (1 - math.exp(-dt * 6));
    var i = 0;
    while (i < _day.length - 2 && _day[i + 1].hour <= hour) {
      i++;
    }
    final indoor = ambience.indoor;
    final a = _day[i], b = _day[i + 1], t = ((hour - a.hour) / (b.hour - a.hour)).clamp(0.0, 1.0);
    double at(double Function(_Sky) f) => f(a) + (f(b) - f(a)) * t;
    Vector3 tone(int Function(_Sky) f) => _mix(linear3(f(a)), linear3(f(b)), t);

    // Contamination bleeds into the horizon: grey first, then toxic green.
    final sick = contamination * contamination;
    var horizon = _mix(_mix(tone((s) => s.horizon), linear3(0x5d6a72) * at((s) => s.ambient), rain * .45), linear3(0x748f45) * (.35 + at((s) => s.ambient) * .5), sick * .50);
    if (ambience.haze case final h?) horizon = _mix(horizon, _mix(linear3(h), linear3(0x748f45) * .5, sick * .4), indoor ? 1 : .55);
    final zenith = indoor ? horizon * .7 : _mix(tone((s) => s.zenith), horizon, .18 + rain * .25);
    final flash = lightning * lightning;
    _sky
      ..zenithColor = zenith + Vector3(.5, .55, .7) * flash
      ..horizonColor = horizon + Vector3(.35, .4, .5) * flash
      ..groundColor = horizon * .28;

    // The light crosses the sky by day; a high moon takes over at night.
    final day = hour > 6 && hour < 19.2;
    // It moves in small steps, so the shadows of the walls can be kept.
    final arc = day ? ((hour * 25).roundToDouble() / 25 - 6) / 13.2 * math.pi : 1.05;
    final sun = Vector3(math.cos(arc) * .9, math.max(.22, math.sin(arc)), day ? .45 : -.62)..normalize();
    _sky
      ..sunDirection = sun
      ..sunColor = tone((s) => s.light) * (indoor ? 0.0 : (day ? 5 : 2.2) * (1 - rain * .8) * (ambience.haze == null ? 1 : .1)); // mist hides the disc
    _sun
      ..direction = -sun
      ..color = _mix(tone((s) => s.light), Vector3(.75, .85, 1), flash)
      ..intensity = indoor ? 0.0 : at((s) => s.power) * (day && ambience.haze != null ? .06 : 1) * (1 - rain * .45) + flash * 7;
    _clouds.visible = !indoor;

    // Re-light the scene from the sky a few times per game hour.
    var gap = (hour - _bakedHour).abs();
    if (gap > .35 || ambience != _baked) {
      _baked = ambience;
      _bakedHour = hour;
      _environment.invalidate();
    }
    scene
      ..environmentIntensity = indoor
          ? ambience.ambient * (3.2 + power * 2.6) * (1 + _vision * 2.4)
          : (2.4 - at((s) => s.ambient) * 1.3 + flash * 1.6) * ambience.ambient * (1 + _vision * .5)
      ..exposure = at((s) => s.exposure);

    final fog = scene.fog;
    fog
      ..color = horizon * (.78 + flash * .6) * (1 - _vision * .5)
      ..density = (.0062 + rain * .005 + contamination * .015) * ambience.fog * (1 - _vision * .55);

    final wind = _clock * .0025;
    _clouds.position = Vector3(camera.x, -30, camera.z);
    final cover = .55 + rain * .4;
    final cloud = _mix(horizon * 1.15, zenith * 1.6, .35) + Vector3(.5, .55, .7) * flash;
    _cloudMaterial
      ..baseColorTextureTransform = TextureTransform(offset: Vector2(wind, 0), scale: Vector2(4, 3))
      ..baseColorFactor = Vector4(cloud.x, cloud.y, cloud.z, cover);

    // The picture reacts to the body: wounds drain colour, fatigue closes in.
    final hurt = gentle ? 0.0 : math.exp(-sinceHurt * 2.5), weak = (1 - health / 45).clamp(0.0, 1.0), tired = (1 - stamina / 35).clamp(0.0, 1.0);
    scene.postProcess.colorGrading
      ..contrast = 1.06 + _vision * .08
      ..saturation = (1.02 - weak * .62) * (1 - _vision * .75)
      ..splitToningShadows = _coolShadows
      ..splitToningHighlights = _warmLights
      ..splitToningStrength = .12 * (1 - _vision)
      ..tint = -sick * .06
      ..gain = Vector3(1 + hurt * .18 - _vision * .35, 1 - hurt * .22 + _vision * .12, 1 - hurt * .22 - _vision * .05);
    final beat = .5 + .5 * math.sin(_clock * (5 + weak * 3));
    scene.postProcess.vignette
      ..intensity = (.34 + hurt * .35 + weak * (.18 + .16 * beat) + tired * .18 + _vision * .25).clamp(0.0, 1.0)
      ..color = hurt > .05 || weak > .1 ? Vector3(.16 * math.max(hurt, weak), 0, 0) : Vector3.zero();
    scene.postProcess.chromaticAberration
      ..enabled = hurt > .05 || tired > .2 || _vision > .05
      ..intensity = hurt * .5 + tired * .22 + _vision * .25;
    scene.postProcess.filmGrain.intensity = _vision * .02;
  }
}
