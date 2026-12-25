import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../core/quality.dart';
import '../sim/camera_rig.dart';
import '../sim/district.dart';
import '../sim/events.dart';
import '../sim/game_sim.dart';
import '../sim/stealth.dart';
import '../sim/zombie.dart';
import 'atmosphere.dart';
import 'characters.dart';
import 'district_view.dart';
import 'effects.dart';
import 'materials.dart';
import 'mesh_kit.dart';
import 'rig.dart';
import 'throwables.dart';

/// Loaded models and textures, kept between two games.
class WorldAssets {
  WorldAssets._(this.materials, this._models);

  final Materials materials;
  final Map<String, Node> _models;

  Node get survivor => _models['survivor']!;
  Node get pistol => _models['pistol']!;
  Node get dog => _models['dog']!;
  Node civilian(int look) => _models['civilian${look % 3 + 1}']!;
  Node infected(ZombieKind kind, {required bool low}) => _models['${kind == ZombieKind.walker ? 'zombie' : kind.name}${low ? '_low' : ''}']!;

  static const _names = ['survivor', 'pistol', 'zombie', 'zombie_low', 'runner', 'runner_low', 'brute', 'brute_low', 'screamer', 'screamer_low', 'blind', 'blind_low', 'stalker', 'stalker_low', 'dog', 'civilian1', 'civilian2', 'civilian3'];
  static Future<WorldAssets>? _pending;

  static Future<WorldAssets> load() => _pending ??= _load();

  static Future<WorldAssets> _load() async {
    await Scene.initializeStaticResources();
    final materials = await Materials.load();
    final nodes = await Future.wait([for (final n in _names) retry(() => Node.fromGlbAsset('assets/models/$n.glb'))]);
    return WorldAssets._(materials, Map.fromIterables(_names, nodes));
  }
}

/// Draws a [GameSim]. It reads the simulation and never changes it.
class WorldView {
  WorldView(this.assets, this.sim, this._quality) {
    effects = Effects(scene, assets.materials)..build(_quality);
    atmosphere = Atmosphere(scene, assets.materials)..build(_quality);
    district = DistrictView.of(scene, assets.materials, effects, sim.district)
      ..build()
      ..applyQuality(_quality);
    survivor = SurvivorView(assets.survivor.clone(), assets.pistol.clone(), torchShadows: _quality.flashlightShadows);
    echo = EchoView(assets.dog.clone());
    _ground(survivor.root, 1.35, 1.35);
    _ground(echo.root, .75, 1.35);
    scene
      ..add(echo.root)
      ..add(survivor.root)
      ..add(survivor.torchNode)
      ..add(survivor.bounceNode);
  }

  final WorldAssets assets;
  GameSim sim;
  final Scene scene = Scene();
  final CameraRig rig = CameraRig();
  late final Effects effects;
  late final Atmosphere atmosphere;
  late DistrictView district;
  late final SurvivorView survivor;
  late final EchoView echo;
  final Map<Thrown, Node> _thrown = {};
  Quality _quality;
  double _vision = 0;

  final Map<int, ZombieView> _infected = {};
  final List<ZombieView> _spare = [];
  final List<CivilianView> _people = [];

  Quality get quality => _quality;

  /// Models that join the scene later, prepared with the rest.
  List<Node> get latecomers => [for (final k in ZombieKind.values) assets.infected(k, low: _quality.lowPolyInfected), assets.civilian(0)];

  /// 1 while the camera is on its crane, 0 once it follows the player.
  double crane = 1;
  double _shotTime = 0;
  Vector3 _eye = Vector3(0, 3, 34), _look = Vector3(0, 0, -1);

  void restart(GameSim next) {
    final moved = next.district.id != sim.district.id;
    sim = next;
    if (moved) {
      district.dispose();
      district = DistrictView.of(scene, assets.materials, effects, next.district)
        ..build()
        ..applyQuality(_quality);
      _shotTime = 0;
    } else {
      district.restart(next.district);
    }
    for (final v in _people) {
      scene.remove(v.root);
    }
    _people.clear();
    for (final c in next.civilians) {
      final v = CivilianView(assets.civilian(c.look).clone());
      _ground(v.root, 1.3, 1.3);
      _people.add(v);
      scene.add(v.root);
    }
    for (final v in _infected.values) {
      v.reveal(0);
      scene.remove(v.root);
      _spare.add(v);
    }
    _infected.clear();
    _thrown.values.forEach(scene.remove);
    _thrown.clear();
    survivor.stand();
  }

  // Slow travelling shots behind the menus.
  static const _shotLength = 11.0;

  /// Darkness between two menu shots, 0..1.
  double get shotFade {
    final t = _shotTime % _shotLength;
    return (1 - t / .9).clamp(0.0, 1.0) + ((t - _shotLength + .7) / .7).clamp(0.0, 1.0);
  }

  void _moveCrane(double dt, {required bool menu}) {
    if (menu) {
      _shotTime += dt;
      final shots = district.shots;
      final (a, b, look) = shots[(_shotTime ~/ _shotLength) % shots.length];
      final t = (_shotTime % _shotLength) / _shotLength;
      _eye = a + (b - a) * t;
      _look = (look - _eye).normalized();
      crane = 1;
      return;
    }
    if (sim.phase == GamePhase.won && sim.district.id == LevelId.harbour) {
      // The last picture: the boat leaves the quay.
      _eye = Vector3(-9, 3.4, -11);
      _look = (Vector3(-4.5, 1.6, -26) - _eye).normalized();
      crane = 1;
      return;
    }
    if (crane <= 0) return;
    crane = math.max(0, crane - dt / 3.4);
    // Down from the rooftops to the survivor's shoulder.
    final e = crane * crane * (3 - 2 * crane);
    final (high, dir) = district.opening(Vector3(sim.player.x, sim.player.y + 1.5, sim.player.z));
    _eye = rig.position + (high - rig.position) * e;
    _look = (rig.direction + (dir - rig.direction) * e).normalized();
  }

  /// Leaves the crane at once, when the player touches the screen.
  void skipCrane() => crane = math.min(crane, .25);

  void applyQuality(Quality q) {
    if (q == _quality) return;
    final swap = q.lowPolyInfected != _quality.lowPolyInfected;
    _quality = q;
    atmosphere.applyQuality(q);
    effects.applyQuality(q);
    district.applyQuality(q);
    survivor.torch.castsShadow = q.flashlightShadows;
    if (swap) {
      for (final v in [..._infected.values, ..._spare]) {
        scene.remove(v.root);
      }
      _infected.clear();
      _spare.clear();
    }
  }

  /// Bodies darken the ground they stand on, whatever the light does.
  void _ground(Node body, double width, double length) =>
      body.add((MeshKit()..floor(assets.materials.contact, 0, .016, 0, width, length)).build('contact', static: false, shadows: false)..raycastable = false);

  ZombieView _bodyFor(Zombie z) {
    final i = _spare.lastIndexWhere((v) => v.kind == z.kind);
    final view = i >= 0 ? _spare.removeAt(i) : ZombieView(assets.infected(z.kind, low: _quality.lowPolyInfected).clone(), z.kind);
    if (i < 0) _ground(view.root, 1.3, 1.3);
    scene.add(view.root);
    return _infected[z.id] = view;
  }

  /// Turns what happened during the step into light, smoke and sparks.
  void _react(GameEvent e) {
    switch (e) {
      case ShotFired(:final end, :final surface, :final direction):
        final muzzle = survivor.muzzle.globalTransform.getTranslation();
        effects.shot(muzzle, end);
        rig.kick(.55);
        switch (surface) {
          case HitSurface.none:
            break;
          case HitSurface.body || HitSurface.head:
            effects.infectedHit(end);
          case HitSurface.metal || HitSurface.wall || HitSurface.ground || HitSurface.wood:
            effects.impact(end, direction, metal: surface == HitSurface.metal, wood: surface == HitSurface.wood);
        }
      case CrateBroken(:final position):
        effects.crateBroken(position);
      case Landed(:final kind, :final position):
        if (kind == ThrowKind.bottle) effects.glassBroken(position);
      case CueEvent(cue: Cue.perfectDodge):
        rig.kick(.5);
      case CueEvent(cue: Cue.hurt):
        rig.kick(1.4);
      case CueEvent() || ZombieEvent() || EchoEvent():
        break;
    }
  }

  /// Distance to whatever the flashlight falls on.
  double _torchDistance() {
    final p = sim.player, d = rig.direction;
    var best = sim.district.raycast(Vector3(p.x, p.y + 1.4, p.z), d, maxDistance: 12).distance;
    for (final z in sim.zombies) {
      final dx = z.x - p.x, dz = z.z - p.z, ahead = dx * d.x + dz * d.z, off = (dx * d.z - dz * d.x).abs();
      if (ahead > 0 && off < .5 + ahead * .35) best = math.min(best, ahead);
    }
    return best;
  }

  void update(double dt, {required bool gentle, bool menu = false}) {
    final p = sim.player;
    for (final e in sim.events) {
      _react(e);
    }
    rig.update(dt, p, sim.district);
    _moveCrane(dt, menu: menu);
    final firstPerson = rig.firstPerson && crane <= 0;
    final eye = crane > 0 ? _eye : rig.position;
    // Backed into a corner, the camera looks past the body instead of into it.
    final close = !firstPerson && (eye - Vector3(p.x, p.y + 1.5, p.z)).length < .85;
    survivor.root.visible = !menu && !close && p.hiding == null && !(sim.phase == GamePhase.won && sim.district.id == LevelId.harbour);
    survivor
      ..update(dt, p, firstPerson: firstPerson)
      ..aimTorch(dt, p, rig.position, rig.direction, off: menu || p.hiding != null, distance: _torchDistance());

    echo
      ..root.visible = !menu && !(sim.phase == GamePhase.won && sim.district.id == LevelId.harbour)
      ..update(dt, sim.echo);
    _showThrown(dt);

    _vision += ((p.vision ? 1 : 0) - _vision) * (1 - math.exp(-dt * 6));
    final seen = <int>{};
    for (final z in sim.zombies) {
      seen.add(z.id);
      (_infected[z.id] ?? _bodyFor(z))
        ..update(dt, z, gentle: gentle)
        // The dog's warning shows for a moment what he heard.
        ..reveal(z.alive ? math.max(_vision, math.min(1, z.marked)) : 0)
        // Never seen from the inside when it reaches the camera.
        ..root.visible = !z.alive || math.pow(z.x - eye.x, 2) + math.pow(z.z - eye.z, 2) > (z.kind == ZombieKind.brute ? .85 : .30);
    }
    for (final id in _infected.keys.where((id) => !seen.contains(id)).toList()) {
      final v = _infected.remove(id)!..reveal(0);
      scene.remove(v.root);
      _spare.add(v);
    }

    for (var i = 0; i < _people.length; i++) {
      final c = sim.civilians[i], exit = sim.district.exit;
      _people[i]
        ..update(dt, c, seat: (Vector3(exit.x + 2.4 + i * .8, 1.28, exit.z + (i.isEven ? .86 : -.86)), i.isEven ? math.pi : 0))
        ..reveal(c.needsPlayer ? _vision : 0);
    }

    district.update(dt, sim);
    final ambience = sim.district.ambience;
    // Water keeps dripping from the vault of the metro.
    effects.update(dt, camera: eye, rain: sim.district.id == LevelId.metro ? .06 : sim.rain, contamination: sim.contamination, lightAmount: daylight, quality: _quality);
    atmosphere.update(
      dt,
      ambience: ambience, power: sim.power, hour: sim.hour, rain: sim.rain, contamination: sim.contamination, lightning: sim.lightning, health: p.health, stamina: p.stamina, //
      sinceHurt: p.sinceHurt, vision: p.vision, gentle: gentle, camera: eye,
    );
  }

  void _showThrown(double dt) {
    for (final t in sim.thrown) {
      final node = _thrown[t] ??= () {
        final n = Node(name: 'thrown')..add(buildThrowable(assets.materials, t.kind));
        if (t.kind == ThrowKind.flare) {
          n
            ..add(Node(name: 'flare light')
              ..position = Vector3(0, .4, 0)
              ..addComponent(PointLightComponent(PointLight(color: Vector3(1, .16, .10), intensity: 26, range: 13))))
            ..add(effects.coloured(0xff3a28, rate: 10, size: .5, height: 2.6));
        }
        scene.add(n);
        return n;
      }();
      node
        ..position = t.position
        ..rotation = t.landed ? turnZ(t.kind == ThrowKind.radio ? 0 : math.pi / 2) : turnX(t.spin);
    }
    for (final t in _thrown.keys.where((t) => !sim.thrown.contains(t)).toList()) {
      scene.remove(_thrown.remove(t)!);
    }
  }

  /// 0 at night, 1 in full day.
  double get daylight => sim.district.ambience.indoor ? .06 + sim.power * .3 : ((math.sin((sim.hour - 6) / 12 * math.pi) + .25) / 1.0).clamp(0.0, 1.0);

  Camera camera() {
    final onCrane = crane > 0, eye = onCrane ? _eye : rig.position;
    return PerspectiveCamera(
      fovRadiansY: onCrane ? .85 : rig.fieldOfView,
      position: eye,
      target: eye + (onCrane ? _look : rig.direction),
      fovNear: rig.firstPerson && !onCrane ? .06 : .12,
      fovFar: 420,
    );
  }
}
