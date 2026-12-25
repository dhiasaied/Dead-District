import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

/// Linear colour from an sRGB hex value.
Vector4 linear(int hex, [double alpha = 1]) {
  final c = Color(0xFF000000 | hex).toLinearRgba();
  return Vector4(c.x, c.y, c.z, alpha);
}

Vector3 linear3(int hex) => linear(hex).xyz;

/// A file that fails to arrive, on a poor connection, is asked for again.
Future<T> retry<T>(Future<T> Function() load) async {
  for (var wait = 300;; wait *= 3) {
    try {
      return await load();
    } catch (_) {
      if (wait > 3000) rethrow;
      await Future<void>.delayed(Duration(milliseconds: wait));
    }
  }
}

/// Every shared surface of the district, loaded once.
class Materials {
  Materials._();

  late final PhysicallyBasedMaterial asphalt, concrete, brick, metal, windows, hazard, plain, glass, rubber, ivy, spores;
  late final PhysicallyBasedMaterial tile, floorTile, rib, board, boardLit, water, cloth;
  late final PhysicallyBasedMaterial hotelSign, pharmacySign, shelterSign, quarantineSign, exitSign, lampGlass;
  late final Texture2D smoke, glow, drop, clouds, beam;

  /// Soft darkness under bodies and wrecks.
  late final UnlitMaterial contact;

  static Future<Materials> load() async {
    final m = Materials._();
    Future<Texture2D> tex(String n, [TextureContent c = TextureContent.color]) => retry(() => Texture2D.fromAsset('assets/textures/$n.png', content: c));

    Future<PhysicallyBasedMaterial> surface(String n, {double normal = 1}) async {
      final [color, bump, orm] = await Future.wait([tex('${n}_color'), tex('${n}_normal', TextureContent.normal), tex('${n}_orm', TextureContent.data)]);
      return PhysicallyBasedMaterial(baseColorTexture: color, normalTexture: bump, metallicRoughnessTexture: orm)
        ..name = n
        ..normalScale = normal;
    }

    Future<PhysicallyBasedMaterial> sign(String n, {Vector3? glow, double strength = 0}) async {
      final t = await tex(n);
      final s = PhysicallyBasedMaterial(baseColorTexture: t, emissiveTexture: glow == null ? null : t)
        ..name = n
        ..metallicFactor = 0
        ..roughnessFactor = .6
        ..depthLayer = 1;
      if (glow != null) {
        s
          ..baseColorFactor = Vector4(.1, .1, .1, 1)
          ..emissiveFactor = Vector4(glow.x, glow.y, glow.z, 1)
          ..emissiveStrength = strength;
      }
      return s;
    }

    PhysicallyBasedMaterial flat(String n, double rough, double metal) => PhysicallyBasedMaterial()
      ..name = n
      ..roughnessFactor = rough
      ..metallicFactor = metal;

    final surfaces = await Future.wait([surface('asphalt'), surface('concrete'), surface('brick'), surface('metal', normal: .6), surface('tile', normal: .7), surface('rib')]);
    m
      ..asphalt = surfaces[0]
      ..concrete = surfaces[1]
      ..brick = surfaces[2]
      ..metal = surfaces[3];
    m
      ..tile = surfaces[4]
      ..rib = surfaces[5]
      ..floorTile = (PhysicallyBasedMaterial(baseColorTexture: surfaces[4].baseColorTexture, normalTexture: surfaces[4].normalTexture, metallicRoughnessTexture: surfaces[4].metallicRoughnessTexture)
        ..name = 'floorTile'
        ..normalScale = .5
        ..baseColorFactor = Vector4(.42, .45, .46, 1));
    final signs2 = await tex('board');
    m
      ..board = (PhysicallyBasedMaterial(baseColorTexture: signs2)
        ..name = 'board'
        ..metallicFactor = 0
        ..roughnessFactor = .6
        ..depthLayer = 1)
      ..boardLit = (PhysicallyBasedMaterial(baseColorTexture: signs2, emissiveTexture: signs2)
        ..name = 'boardLit'
        ..metallicFactor = 0
        ..roughnessFactor = .6
        ..emissiveFactor = Vector4(1, 1, 1, 1)
        ..emissiveStrength = 1.4
        ..depthLayer = 1)
      ..water = (PhysicallyBasedMaterial(normalTexture: await tex('water_normal', TextureContent.normal))
        ..name = 'water'
        ..metallicFactor = 0
        ..roughnessFactor = .06
        ..normalScale = .35
        ..baseColorFactor = linear(0x0c1614, .82)
        ..alphaMode = AlphaMode.blend)
      ..cloth = (flat('cloth', .95, 0)..doubleSided = true);
    // The maps are baked dark; the night needs surfaces that answer light.
    m.concrete.baseColorFactor = Vector4(1.6, 1.6, 1.62, 1);
    m.brick.baseColorFactor = Vector4(1.55, 1.5, 1.45, 1);
    final signs = await Future.wait([
      sign('sign_hotel', glow: Vector3(1, .10, .06), strength: 5), sign('sign_pharmacy', glow: Vector3(.10, 1, .35), strength: 3), //
      sign('sign_shelter', glow: Vector3(.4, .5, .4), strength: .25), sign('sign_quarantine'), sign('sign_exit'),
    ]);
    m
      ..hotelSign = signs[0]
      ..pharmacySign = signs[1]
      ..shelterSign = signs[2]
      ..quarantineSign = signs[3]
      ..exitSign = signs[4];
    final sprites = await Future.wait([tex('smoke'), tex('glow'), tex('drop'), tex('clouds'), tex('beam')]);
    m
      ..smoke = sprites[0]
      ..glow = sprites[1]
      ..drop = sprites[2]
      ..clouds = sprites[3]
      ..beam = sprites[4]
      ..contact = (UnlitMaterial(colorTexture: sprites[1])
        ..name = 'contact'
        ..alphaMode = AlphaMode.blend
        ..baseColorFactor = Vector4(0, 0, 0, .85)
        ..depthLayer = 1);

    m.windows = PhysicallyBasedMaterial(
      baseColorTexture: await tex('windows_color'),
      emissiveTexture: await tex('windows_emissive'),
      metallicRoughnessTexture: await tex('windows_orm', TextureContent.data),
    )
      ..name = 'windows'
      ..emissiveFactor = Vector4(1, 1, 1, 1)
      ..emissiveStrength = 1.6
      ..depthLayer = 1;
    m.hazard = PhysicallyBasedMaterial(baseColorTexture: await tex('hazard'))
      ..name = 'hazard'
      ..metallicFactor = 0
      ..roughnessFactor = .8;
    m.ivy = PhysicallyBasedMaterial(baseColorTexture: await tex('ivy'))
      ..name = 'ivy'
      ..metallicFactor = 0
      ..roughnessFactor = .75
      ..alphaMode = AlphaMode.mask
      ..alphaCutoff = .4
      ..doubleSided = true;
    m.spores = flat('spores', .35, 0)
      ..baseColorFactor = linear(0x3f5a22)
      ..emissiveFactor = linear(0x8dff2a);
    m.plain = flat('plain', .85, 0);
    m.glass = flat('glass', .08, .2);
    m.rubber = flat('rubber', .95, 0)..baseColorFactor = linear(0x141414);
    m.lampGlass = flat('lamp', .4, 0)
      ..baseColorFactor = linear(0x4a453a)
      ..emissiveFactor = linear(0xffcf94)
      ..emissiveStrength = 5;
    return m;
  }
}
