/// The three graphics presets. Each effect that costs a full-screen pass or a
/// shadow map is decided here, in one place.
enum Quality {
  low(
    renderScale: .7, maxZombies: 7, rainDrops: 220, motes: 40, mist: 8, lowPolyInfected: true, //
    flashlightShadows: false, moonShadows: false, ambientOcclusion: false, reflections: false, bloom: false, flickerLights: 3, targetFps: 30,
  ),
  medium(
    renderScale: 1, maxZombies: 10, rainDrops: 480, motes: 90, mist: 14, lowPolyInfected: false, //
    flashlightShadows: true, moonShadows: true, ambientOcclusion: false, reflections: false, bloom: true, flickerLights: 6, targetFps: 30,
  ),
  high(
    renderScale: 1, maxZombies: 14, rainDrops: 900, motes: 160, mist: 22, lowPolyInfected: false, //
    flashlightShadows: true, moonShadows: true, ambientOcclusion: true, reflections: true, bloom: true, flickerLights: 12, targetFps: 45,
  );

  const Quality({
    required this.renderScale,
    required this.maxZombies,
    required this.rainDrops,
    required this.motes,
    required this.mist,
    required this.lowPolyInfected,
    required this.flashlightShadows,
    required this.moonShadows,
    required this.ambientOcclusion,
    required this.reflections,
    required this.bloom,
    required this.flickerLights,
    required this.targetFps,
  });

  final double renderScale;
  final int maxZombies, rainDrops, motes, mist, flickerLights;
  final bool lowPolyInfected, flashlightShadows, moonShadows, ambientOcclusion, reflections, bloom;

  /// Below this rate the engine lowers the resolution by itself.
  final double targetFps;
}
