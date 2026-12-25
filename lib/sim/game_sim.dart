import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import 'civilian.dart';
import 'colliders.dart';
import 'district.dart';
import 'echo.dart';
import 'events.dart';
import 'flow_field.dart';
import 'player.dart';
import 'stealth.dart';
import 'zombie.dart';

/// [attract] is the living backdrop of the menus: no threat, no loss.
enum GamePhase { attract, playing, won, lost }

enum InteractionKind { device, talk, help, exit, hide, leave }

/// What the mission asks for right now.
enum Goal { purifiers, shelter, fuses, generator, ambulance, winches, stairs, find, escort, truck, valves, plantGate, beacon, hold, boat }

/// Result of a finished level: one star for the success, one for the time and
/// one for the accuracy.
class Score {
  const Score({required this.time, required this.accuracy, required this.success, required this.quick, required this.precise});
  final double time;

  /// 0..1, or null when no shot was fired.
  final double? accuracy;
  final bool success, quick, precise;
  int get stars => success ? 1 + (quick ? 1 : 0) + (precise ? 1 : 0) : 0;
}

/// The whole game without any rendering: rules, artificial intelligence,
/// weather and contamination. Runs in plain Dart so tests can play it.
class GameSim {
  GameSim({int seed = 7, LevelId level = LevelId.quarter, this.maxZombies = 12, this.aimAssist = true, this.phase = GamePhase.playing})
      : _rng = math.Random(seed),
        district = District.of(level) {
    final a = district.ambience, start = district.start;
    contamination = rules.contamination;
    hour = a.hour;
    rain = a.rain;
    _rainTarget = a.rainMax;
    player = Player(start.x, start.z, start.yaw)
      ..reserve = rules.ammo
      ..medkits = rules.medkits
      ..y = district.groundHeight(start.x, start.z);
    for (final c in district.civilians) {
      civilians.add(Civilian(c.x, c.z, c.yaw, c.variant)..y = district.groundHeight(c.x, c.z));
    }
    flow = FlowField(district)..update(start.x, start.z);
    _scatter(level);
    final (ex, ez) = district.slide(start.x + math.cos(start.yaw) * 1.1, start.z - math.sin(start.yaw) * 1.1, Echo.radius);
    echo = Echo(ex, ez, start.yaw)..y = district.groundHeight(ex, ez);
    for (var i = 0; i < 4; i++) {
      _spawn();
    }
  }

  final math.Random _rng;
  int maxZombies;
  bool aimAssist;

  final District district;
  LevelRules get rules => district.rules;
  late final FlowField flow;
  late final Player player;
  final List<Zombie> zombies = [];
  final List<Civilian> civilians = [];
  final List<Thrown> thrown = [];
  late final Echo echo;
  final List<GameEvent> events = [];

  /// Seconds of slow motion left after a dodge at the last moment.
  double slow = 0;

  /// How often the player hid. The horde learns: past the second time it
  /// starts to look inside.
  int hides = 0;
  double get searchChance => math.min(.75, math.max(0, hides - 2) * .18 + math.max(0, _hidden - 20) / 50);

  /// Seconds in the current hiding place, and before someone comes to look.
  double _hidden = 0, _search = 0;
  /// Someone is hunting the player right now.
  bool get spotted => zombies.any((z) => z.alive && (player.hiding == null ? z.state == ZombieState.chase || z.state == ZombieState.attack : z.sawHide));
  bool _interactHeld = false;

  /// Seconds since the player was last loud, and of thunder left.
  double _sinceLoud = 0, _thunder = 0;

  GamePhase phase;
  double time = 0;
  int kills = 0, shots = 0, hits = 0;

  /// How far the infection has taken the level, 0..1. It tints the fog,
  /// feeds the vegetation, speeds up the horde and finally hurts the player.
  double contamination = 0;

  /// Hour of the day, 0..24.
  double hour = 0;

  /// 0 dry, 1 downpour.
  double rain = 0;
  double _rainTarget = 0, _weatherTimer = 26, _nextLightning = 9;

  /// 1 at the moment of a lightning strike, fading to 0.
  double lightning = 0;

  /// Seconds left before the boat docks, once called.
  static const holdTime = 120.0;
  double holdLeft = holdTime;
  bool _boatSeen = false;

  /// 0..1, how much of the hospital has its light back.
  double power = 0;

  int _nextId = 0;
  double _flowTimer = 0, _spawnTimer = 6, _stepDistance = 0;

  int get devicesOnline => district.devices.where((d) => d.active).length;
  int get rescued => civilians.where((c) => c.state == CivilianState.safe).length;
  bool get _allDevices => devicesOnline == district.devices.length;
  bool get toxic => contamination > .85;
  int get aliveZombies => zombies.where((z) => z.alive).length;

  /// True once the way out can be used.
  bool get exitOpen => switch (district.id) {
        LevelId.market => rescued == civilians.length,
        LevelId.harbour => _allDevices && holdLeft <= 0,
        _ => _allDevices,
      };

  /// What the display announces, with a count when there are several.
  ({Goal goal, int done, int total}) get goal {
    ({Goal goal, int done, int total}) g(Goal goal, [int done = 0, int total = 0]) => (goal: goal, done: done, total: total);
    final n = devicesOnline, all = district.devices.length;
    return switch (district.id) {
      LevelId.quarter => exitOpen ? g(Goal.shelter) : g(Goal.purifiers, n, all),
      LevelId.hospital => exitOpen ? g(Goal.ambulance) : (_fuses < 3 ? g(Goal.fuses, _fuses, 3) : g(Goal.generator)),
      LevelId.metro => exitOpen ? g(Goal.stairs) : g(Goal.winches, n, all),
      LevelId.market when exitOpen => g(Goal.truck),
      LevelId.market when civilians.any((c) => c.state == CivilianState.following) => g(Goal.escort, rescued, civilians.length),
      LevelId.market => g(Goal.find, rescued, civilians.length),
      LevelId.plant => exitOpen ? g(Goal.plantGate) : g(Goal.valves, n, all),
      LevelId.harbour => !_allDevices ? g(Goal.beacon) : (exitOpen ? g(Goal.boat) : g(Goal.hold)),
    };
  }

  int get _fuses => district.devices.where((d) => d.kind == DeviceKind.fuse && d.active).length;

  /// The generator needs every fuse, the second winch the first gate.
  bool usable(Device d) {
    if (d.active) return false;
    if (d.kind == DeviceKind.generator) return _fuses == 3;
    return true;
  }

  Score get score {
    final accuracy = shots == 0 ? null : hits / shots;
    final won = phase == GamePhase.won;
    return Score(time: time, accuracy: accuracy, success: won, quick: won && time <= rules.par, precise: won && (accuracy ?? 1) >= rules.accuracy);
  }

  /// What the interact button would do here, if anything.
  ({InteractionKind kind, Device? device, Civilian? civilian, HidingSpot? spot})? get interaction {
    if (player.hiding case final s?) return (kind: InteractionKind.leave, device: null, civilian: null, spot: s);
    for (final d in district.devices) {
      if (usable(d) && _near(d.x, d.z, d.kind == DeviceKind.fuse ? 1.6 : 2.3) && (player.y - district.groundHeight(d.x, d.z)).abs() < .6) return (kind: InteractionKind.device, device: d, civilian: null, spot: null);
    }
    for (final c in civilians) {
      if (c.needsPlayer && _near(c.x, c.z, 2.0)) return (kind: c.state == CivilianState.down ? InteractionKind.help : InteractionKind.talk, device: null, civilian: c, spot: null);
    }
    if (exitOpen && _near(district.exit.x, district.exit.z, 2.4)) return (kind: InteractionKind.exit, device: null, civilian: null, spot: null);
    for (final s in district.hidingSpots) {
      if (s.within(player.x, player.z)) return (kind: InteractionKind.hide, device: null, civilian: null, spot: s);
    }
    return null;
  }

  /// The nearest thing the objective points at.
  (double, double) get objective {
    final exit = (district.exit.x, district.exit.z);
    if (exitOpen) return exit;
    final places = <(double, double)>[
      for (final d in district.devices)
        if (usable(d)) (d.x, d.z),
      for (final c in civilians)
        if (c.needsPlayer) (c.x, c.z),
    ];
    // Somebody follows: the truck counts as a goal too, unless others are near.
    final escorting = civilians.any((c) => c.state == CivilianState.following);
    if (places.isEmpty) return district.id == LevelId.harbour ? (district.devices.first.x, district.devices.first.z) : exit;
    if (escorting && !civilians.any((c) => c.state == CivilianState.down)) places.add(exit);
    places.sort((a, b) => _distance2(a.$1, a.$2).compareTo(_distance2(b.$1, b.$2)));
    return places.first;
  }

  double _distance2(double x, double z) => (x - player.x) * (x - player.x) + (z - player.z) * (z - player.z);
  bool _near(double x, double z, double d) => _distance2(x, z) < d * d;

  /// Advances the game. [aimOrigin] and [aimDirection] describe the camera
  /// ray through the crosshair.
  void step(double dt, PlayerInput input, {required Vector3 aimOrigin, required Vector3 aimDirection}) {
    if (phase != GamePhase.playing) {
      if (phase == GamePhase.attract) _updateWeather(dt);
      _updateZombies(dt);
      input.clearRequests();
      return;
    }
    time += dt;
    // The world slows down, the player does not.
    final world = slow > 0 ? dt * .3 : dt;
    slow = math.max(0, slow - dt);
    _sinceLoud += dt;
    _updateWeather(world);
    _updatePlayer(dt, input, aimOrigin, aimDirection);
    _updateInteraction(dt, input);
    _updateMission(dt);
    _flowTimer -= dt;
    if (_flowTimer <= 0) {
      flow.update(player.x, player.z);
      _flowTimer = .35;
    }
    _updateThrown(world);
    _updateZombies(world);
    _updateCivilians(dt);
    _updateEcho(dt, input);
    _updateDirector(world);
    _collectLoot();
    input.clearRequests();
  }

  // --- world ---------------------------------------------------------------

  void _updateWeather(double dt) {
    final a = district.ambience;
    hour = (hour + dt * a.hourPace) % 24;
    _weatherTimer -= dt;
    if (_weatherTimer <= 0) {
      _rainTarget = (_rng.nextDouble() < .55 ? .5 + _rng.nextDouble() * .5 : 0.0).clamp(a.rainMin, a.rainMax).toDouble();
      _weatherTimer = 30 + _rng.nextDouble() * 50;
    }
    rain += (_rainTarget - rain).clamp(-dt * .08, dt * .08);
    lightning = math.max(0, lightning - dt * 2.6);
    _thunder = math.max(0, _thunder - dt);
    if (rain > .45) {
      _nextLightning -= dt;
      if (_nextLightning <= 0) {
        lightning = 1;
        _nextLightning = a.storm ? 5 + _rng.nextDouble() * 9 : 7 + _rng.nextDouble() * 16;
        _thunder = 2.6;
        events.add(const CueEvent(Cue.thunder));
      }
    }
    if (phase == GamePhase.attract) return;
    var rate = rules.contaminationRate;
    if (district.id == LevelId.plant) {
      // Every open valve leaks; once they are shut the wind clears the air.
      final open = district.devices.length - devicesOnline;
      rate = open == 0 ? -.012 : rate * open / district.devices.length;
    }
    contamination = (contamination + dt * rate).clamp(.05, 1.0).toDouble();
    if (toxic) _hurt(dt * (contamination >= 1 ? 5 : 1.6), quiet: true);
  }

  void _updateInteraction(double dt, PlayerInput input) {
    final target = interaction, pressed = input.interact && !_interactHeld;
    _interactHeld = input.interact;
    if (pressed && target?.kind == InteractionKind.hide) {
      _hide(target!.spot!);
      return;
    }
    if (pressed && target?.kind == InteractionKind.leave) {
      _leaveHiding();
      return;
    }
    for (final d in district.devices) {
      if (d.active) continue;
      if (input.interact && identical(target?.device, d)) {
        if (d.progress == 0 && d.kind != DeviceKind.fuse) {
          events.add(CueEvent(Cue.deviceStart, Vector3(d.x, 1, d.z)));
        }
        d.progress += dt / d.seconds;
        if (d.progress >= 1) _finish(d);
      } else {
        d.progress = math.max(0, d.progress - dt * .5);
      }
    }
    for (final c in civilians) {
      if (!c.needsPlayer) continue;
      if (input.interact && identical(target?.civilian, c)) {
        c.progress += dt / (c.state == CivilianState.down ? 2.2 : .7);
        if (c.progress >= 1) {
          if (c.state == CivilianState.hiding) events.add(CueEvent(Cue.found, c.position));
          c
            ..state = CivilianState.following
            ..health = Civilian.maxHealth
            ..timer = 0
            ..progress = 0;
        }
      } else {
        c.progress = math.max(0, c.progress - dt);
      }
    }
    if (input.interact && target?.kind == InteractionKind.exit) {
      phase = GamePhase.won;
      events.add(const CueEvent(Cue.win));
    }
  }

  void _finish(Device d) {
    d
      ..active = true
      ..progress = 1;
    final at = Vector3(d.x, 1, d.z);
    switch (d.kind) {
      case DeviceKind.purifier:
        contamination = math.max(.05, contamination - .28);
        events.add(CueEvent(Cue.purifierOn, at));
        makeNoise(d.x, d.z, 34);
      case DeviceKind.fuse:
        events.add(CueEvent(Cue.fuse, at));
      case DeviceKind.generator:
        events.add(CueEvent(Cue.powerOn, at));
        makeNoise(d.x, d.z, 60);
      case DeviceKind.winch:
        final g = district.grilles[d.opens!];
        g.collider.enabled = false;
        flow.rebuildObstacles();
        events.add(CueEvent(Cue.grille, Vector3((g.collider.minX + g.collider.maxX) / 2, 1.5, (g.collider.minZ + g.collider.maxZ) / 2)));
        makeNoise(d.x, d.z, 40);
      case DeviceKind.valve:
        contamination = math.max(.05, contamination - .05);
        events.add(CueEvent(Cue.valve, at));
        makeNoise(d.x, d.z, 24);
      case DeviceKind.beacon:
        events.add(CueEvent(Cue.beacon, at));
        makeNoise(d.x, d.z, 90);
    }
    if (exitOpen) events.add(CueEvent(Cue.exitOpen, Vector3(district.exit.x, 2, district.exit.z)));
  }

  void _updateMission(double dt) {
    if (district.id == LevelId.hospital && _allDevices) power = math.min(1, power + dt / 9);
    if (district.id == LevelId.harbour && _allDevices && holdLeft > 0) {
      holdLeft -= dt;
      if (!_boatSeen && holdLeft < 45) {
        _boatSeen = true;
        events.add(CueEvent(Cue.boat, Vector3(5, 3, -60)));
      }
      if (holdLeft <= 0) {
        holdLeft = 0;
        events.add(CueEvent(Cue.exitOpen, Vector3(district.exit.x, 2, district.exit.z)));
      }
    }
  }

  // --- civilians -----------------------------------------------------------

  void _updateCivilians(double dt) {
    final exit = district.exit, atTruck = _near(exit.x, exit.z, 9);
    for (final c in civilians) {
      switch (c.state) {
        case CivilianState.hiding || CivilianState.safe:
          c.speed = 0;
        case CivilianState.down:
          c
            ..speed = 0
            ..timer += dt;
          if (c.timer > Civilian.patience) {
            phase = GamePhase.lost;
            events.add(const CueEvent(Cue.lose));
          }
        case CivilianState.following:
          c.health = math.min(Civilian.maxHealth, c.health + dt * 1.5);
          final ex = exit.x - c.x, ez = exit.z - c.z, toExit = math.sqrt(ex * ex + ez * ez);
          if (toExit < 1.6) {
            c.state = CivilianState.safe;
            events.add(CueEvent(Cue.rescued, c.position));
            if (exitOpen) events.add(CueEvent(Cue.exitOpen, Vector3(exit.x, 2, exit.z)));
            continue;
          }
          final gap = math.sqrt(_distance2(c.x, c.z));
          (double, double)? heading;
          if (atTruck && toExit < 14) {
            heading = (ex / toExit, ez / toExit);
          } else if (gap > 2.4) {
            heading = district.lineOfSight(c.x, c.z, player.x, player.z, y: .5) ? ((player.x - c.x) / gap, (player.z - c.z) / gap) : flow.direction(c.x, c.z);
          }
          // Hurry when left behind, stroll when close.
          final wanted = heading == null ? 0.0 : (atTruck ? 3.0 : (1.4 + (gap - 2.4) * 1.3).clamp(0, Civilian.pace).toDouble());
          c.speed += (wanted - c.speed) * (1 - math.exp(-dt * 6));
          if (heading case (final hx, final hz)) {
            var ax = hx, az = hz;
            for (final o in civilians) {
              if (identical(o, c) || o.state != CivilianState.following) continue;
              final dx = c.x - o.x, dz = c.z - o.z, d2 = dx * dx + dz * dz;
              if (d2 < 1.2 && d2 > 1e-6) {
                ax += dx / d2 * .4;
                az += dz / d2 * .4;
              }
            }
            c.turnTowards(ax, az, dt * 7);
            final (nx, nz) = district.slide(c.x + math.sin(c.yaw) * c.speed * dt, c.z + math.cos(c.yaw) * c.speed * dt, Civilian.radius);
            c.stride += math.sqrt((nx - c.x) * (nx - c.x) + (nz - c.z) * (nz - c.z));
            c
              ..x = nx
              ..z = nz
              ..y = district.groundHeight(nx, nz);
          }
      }
    }
  }

  void _hurtCivilian(Civilian c, double amount) {
    c.health -= amount;
    if (c.health > 0) return;
    c
      ..state = CivilianState.down
      ..timer = 0
      ..progress = 0;
    events.add(CueEvent(Cue.civilianDown, c.position));
  }

  void _collectLoot() {
    for (final l in district.loot) {
      if (l.taken) continue;
      if (l.hidden && !l.discovered) {
        if (player.vision && _near(l.x, l.z, 14)) l.discovered = true;
        continue;
      }
      if (!_near(l.x, l.z, 1.2)) continue;
      l.taken = true;
      switch (l.kind) {
        case LootKind.ammo:
          player.reserve += 12;
        case LootKind.medkit:
          player.medkits++;
        case LootKind.battery:
          player.battery = math.min(100, player.battery + 50);
        case LootKind.bottle || LootKind.radio || LootKind.flare:
          final k = l.kind.thrown!;
          player.items[k] = player.items[k]! + 1;
          if (player.itemCount == 0) player.item = k;
      }
      events.add(CueEvent(l.kind == LootKind.battery ? Cue.battery : Cue.pickup));
    }
  }

  // --- player --------------------------------------------------------------

  void _updatePlayer(double dt, PlayerInput input, Vector3 aimOrigin, Vector3 aimDirection) {
    final p = player;
    p.cooldown = math.max(0, p.cooldown - dt);
    p.recoil = math.max(0, p.recoil - dt * 6);
    p.sinceHurt += dt;
    p.sinceShot += dt;

    if (input.toggleLight) {
      p.lightOn = !p.lightOn;
      events.add(const CueEvent(Cue.light));
    }
    if (input.toggleVision && (p.vision || p.visionCharge > 10)) {
      p.vision = !p.vision;
      events.add(CueEvent(p.vision ? Cue.vision : Cue.visionOff));
    }
    p.visionCharge = (p.visionCharge + dt * (p.vision ? -9 : 6)).clamp(0, 100).toDouble();
    if (p.vision && p.visionCharge <= 0) {
      p.vision = false;
      events.add(const CueEvent(Cue.visionOff));
    }

    if (p.lit) p.battery = math.max(0, p.battery - dt * rules.batteryDrain);
    p.sinceThrow += dt;
    p.dodgeRest = math.max(0, p.dodgeRest - dt);
    if (input.nextItem) _nextItem();
    if (p.hiding != null) {
      // Holding one's breath: nothing else is possible.
      _searchParty(dt);
      p
        ..speed = p.vx = p.vz = 0
        ..aiming = p.sprinting = false
        ..dodging = 0
        ..crouching = false
        ..stamina = math.min(Player.maxStamina, p.stamina + dt * 20);
      return;
    }

    // Movement.
    var mx = input.moveX, my = input.moveY;
    final len = math.sqrt(mx * mx + my * my);
    if (len > 1) {
      mx /= len;
      my /= len;
    }
    final moving = len > .12;
    p.aiming = input.aim;
    p.crouching = input.crouch;
    if (input.dodge) _startDodge(mx, my, moving);
    if (input.throwItem) _throw(aimDirection);
    p.sprinting = input.sprint && moving && len > .5 && !p.aiming && !p.crouching && !p.exhausted && p.healing <= 0;
    if (p.sprinting) {
      p.stamina = math.max(0, p.stamina - dt * 15);
      if (p.stamina == 0) p.exhausted = true;
    } else {
      p.stamina = math.min(Player.maxStamina, p.stamina + dt * (moving ? 11 : 20));
      if (p.stamina > 30) p.exhausted = false;
    }
    final top = p.sprinting ? Player.run : (p.crouching ? Player.sneak : (p.aiming || p.healing > 0 ? Player.aimWalk : Player.walk));
    // Wading is slow and loud.
    final target = moving ? top * math.min(1, len) * (p.inWater ? .74 : 1) : 0.0;
    // The same pace in every direction: right of the view is forward turned
    // clockwise seen from above. The body has weight, so it gathers speed,
    // curves through a change of direction and stops within a step.
    final sn = math.sin(p.yaw), cs = math.cos(p.yaw), norm = math.max(math.min(1.0, len), 1e-6);
    final wx = moving ? (sn * my - cs * mx) / norm * target : 0.0, wz = moving ? (cs * my + sn * mx) / norm * target : 0.0;
    final grip = 1 - math.exp(-dt * (moving ? 11 : 14));
    p
      ..vx += (wx - p.vx) * grip
      ..vz += (wz - p.vz) * grip
      ..speed = math.sqrt(p.vx * p.vx + p.vz * p.vz);
    if (!moving && p.speed < .05) p.vx = p.vz = p.speed = 0;
    if (p.dodging > 0) {
      p.dodging = math.max(0, p.dodging - dt);
      final (nx, nz) = district.slide(p.x + p.dodgeX * Player.dodgePace * dt, p.z + p.dodgeZ * Player.dodgePace * dt, Player.radius);
      p
        ..x = nx
        ..z = nz
        ..y = district.groundHeight(nx, nz)
        ..inWater = district.inWater(nx, nz);
    } else if (p.speed > 0) {
      final ox = p.x, oz = p.z;
      final (nx, nz) = district.slide(p.x + p.vx * dt, p.z + p.vz * dt, Player.radius);
      p.x = nx;
      p.z = nz;
      p.y = district.groundHeight(nx, nz);
      p.inWater = district.inWater(nx, nz);
      final travelled = math.sqrt((nx - ox) * (nx - ox) + (nz - oz) * (nz - oz));
      p.stride += travelled;
      // A wall takes the speed that goes into it: no running on the spot.
      if (travelled < p.speed * dt * .92) {
        p
          ..vx = (nx - ox) / dt
          ..vz = (nz - oz) / dt
          ..speed = travelled / dt;
      }
      _stepDistance += travelled;
      if (_stepDistance > (p.sprinting ? 1.25 : .8)) {
        _stepDistance = 0;
        // Bent low, the feet make no sound, not even in water.
        if (!p.crouching) {
          events.add(CueEvent(p.inWater ? Cue.splash : Cue.step));
          final hush = 1 - rain * .35;
          makeNoise(p.x, p.z, (p.sprinting ? (p.inWater ? 14 : 8) : (p.aiming ? 0 : (p.inWater ? 6 : 4))) * hush);
        }
      }
    }
    // The body faces the view while fighting, otherwise the way it goes:
    // left, right or towards the camera. Standing still it keeps its heading
    // for a moment, then turns back to what the player looks at.
    p.sinceMove = moving ? 0 : p.sinceMove + dt;
    final ready = input.faceView || p.aiming || p.sinceShot < 1.4 || p.sinceThrow < .6;
    final going = moving && p.speed > .2;
    if (ready || going || p.sinceMove > .9) {
      var turn = ((ready || !going ? p.yaw : math.atan2(p.vx, p.vz)) - p.bodyYaw) % (2 * math.pi);
      if (turn > math.pi) turn -= 2 * math.pi;
      // Quick to answer, but never a snap.
      final most = (ready ? 16.0 : (going ? 11.0 : 4.0)) * dt;
      final by = (turn * (1 - math.exp(-dt * (ready ? 16 : 12)))).clamp(-most, most).toDouble();
      p
        ..bodyYaw += by
        ..turnRate += (by / dt - p.turnRate) * (1 - math.exp(-dt * 10));
    } else {
      p.turnRate *= math.exp(-dt * 10);
    }

    // First aid.
    if (p.dodging > 0) return;
    if (input.heal && p.medkits > 0 && p.healing <= 0 && p.health < Player.maxHealth) {
      p.healing = Player.healTime;
      p.medkits--;
      events.add(const CueEvent(Cue.heal));
    }
    if (p.healing > 0) {
      final slice = math.min(dt, p.healing);
      p.healing -= slice;
      p.health = math.min(Player.maxHealth, p.health + Player.healAmount * slice / Player.healTime);
    }

    // Sidearm.
    if (p.reloading > 0) {
      p.reloading -= dt;
      if (p.reloading <= 0) {
        p.reloading = 0;
        final n = math.min(Sidearm.magazine - p.rounds, p.reserve);
        p.rounds += n;
        p.reserve -= n;
      }
    } else if (input.reload && p.rounds < Sidearm.magazine && p.reserve > 0) {
      _startReload();
    } else if (input.fire && p.cooldown <= 0 && p.healing <= 0) {
      p.cooldown = Sidearm.interval;
      if (p.rounds > 0) {
        _fire(aimOrigin, aimDirection);
      } else if (p.reserve > 0) {
        _startReload();
      } else {
        events.add(const CueEvent(Cue.dryFire));
        p.cooldown = .4;
      }
    }
  }

  void _startReload() {
    player.reloading = Sidearm.reloadTime;
    events.add(const CueEvent(Cue.reload));
  }

  void _fire(Vector3 aimOrigin, Vector3 aimDirection) {
    final p = player;
    p.rounds--;
    p.recoil = 1;
    p.sinceShot = 0;
    shots++;
    // Thunder covers a shot.
    makeNoise(p.x, p.z, _thunder > 0 ? 12 : 30);

    // Hip fire and sprinting widen the cone.
    final spread = p.aiming ? .003 : .016 + p.speed * .004;
    final dir = aimDirection.clone()
      ..add(Vector3(_rng.nextDouble() - .5, _rng.nextDouble() - .5, _rng.nextDouble() - .5)..scale(2 * spread))
      ..normalize();

    // The camera decides what is aimed at; the bullet leaves from the hand,
    // so cover in front of the character still counts.
    final seen = _trace(aimOrigin, dir, ignoreBefore: _behindPlayer(aimOrigin, dir));
    final aimPoint = aimOrigin + dir * seen.distance;
    final hand = Vector3(p.x, p.y + 1.42, p.z);
    final shotDir = (aimPoint - hand)..normalize();
    final result = _trace(hand, shotDir, ignoreBefore: 0);
    final end = hand + shotDir * result.distance;

    var surface = result.surface;
    if (result.zombie case final z?) {
      hits++;
      _hitZombie(z, shotDir, head: surface == HitSurface.head);
    } else if (result.collider case final c?) {
      final i = district.crates.indexWhere((k) => identical(k.collider, c));
      if (i >= 0) {
        surface = HitSurface.wood;
        _hitCrate(i);
      }
    }
    events.add(ShotFired(end, surface, shotDir));
  }

  /// Objects between the third-person camera and the character are not targets.
  double _behindPlayer(Vector3 origin, Vector3 dir) =>
      math.max(0, (Vector3(player.x, origin.y, player.z) - origin).dot(dir));

  ({double distance, HitSurface surface, Zombie? zombie, Collider? collider}) _trace(Vector3 origin, Vector3 dir, {required double ignoreBefore}) {
    final from = origin + dir * ignoreBefore;
    final wall = district.raycast(from, dir, maxDistance: Sidearm.range);
    var best = wall.distance;
    var surface = wall.distance >= Sidearm.range
        ? HitSurface.none
        : wall.collider == null
            ? HitSurface.ground
            : wall.collider is CircleCollider
                ? HitSurface.metal
                : HitSurface.wall;
    Zombie? target;
    final grow = aimAssist ? .09 : 0.0;
    for (final z in zombies) {
      if (!z.alive) continue;
      final head = raySphere(from, dir, z.headCentre, z.headRadius + grow * .4);
      final body = rayCylinder(from, dir, z.x, z.z, (z.kind == ZombieKind.brute ? .46 : z.kind.bent ? .27 : .29) + grow, z.y, z.y + (z.kind.bent ? 1.35 : 1.5) * z.height);
      if (head != null && head < best && (body == null || head <= body + .3)) {
        best = head;
        surface = HitSurface.head;
        target = z;
      } else if (body != null && body < best) {
        best = body;
        surface = HitSurface.body;
        target = z;
      }
    }
    return (distance: best + ignoreBefore, surface: surface, zombie: target, collider: target == null ? wall.collider : null);
  }

  void _hitCrate(int index) {
    final c = district.crates[index];
    if (c.broken) return;
    c.health--;
    if (!c.broken) return;
    c.collider.enabled = false;
    if (c.drop case final kind?) district.loot.add(Loot(kind, c.x, c.z));
    events.add(CrateBroken(index, Vector3(c.x, .4, c.z)));
    flow.rebuildObstacles();
  }

  void _hurt(double amount, {bool quiet = false}) {
    // Nothing can turn a victory into a defeat.
    if (!player.alive || phase == GamePhase.won) return;
    if (!quiet && player.dodging > 0) return;
    player.health = math.max(0, player.health - amount);
    if (!quiet) {
      player.sinceHurt = 0;
      events.add(const CueEvent(Cue.hurt));
    }
    if (!player.alive) {
      phase = GamePhase.lost;
      events.add(const CueEvent(Cue.lose));
    }
  }

  // --- stealth -------------------------------------------------------------

  /// Bottles, radios and flares lie in the same places every time.
  void _scatter(LevelId level) {
    for (final g in district.grilles) {
      g.collider.enabled = false;
    }
    final all = FlowField(district)..update(district.start.x, district.start.z);
    for (final g in district.grilles) {
      g.collider.enabled = true;
    }
    final rng = math.Random(level.index * 97 + 11), start = district.start;
    const wanted = [LootKind.bottle, LootKind.flare, LootKind.radio, LootKind.bottle, LootKind.bottle, LootKind.flare, LootKind.radio, LootKind.bottle, LootKind.flare];
    var n = 0;
    for (var i = 0; i < 3000 && n < wanted.length; i++) {
      final x = rng.nextDouble() * 72 - 36, z = rng.nextDouble() * 72 - 36;
      if (all.distanceAt(x, z) < 0) continue;
      final (sx, sz) = district.slide(x, z, .45);
      if ((sx - x).abs() + (sz - z).abs() > .01) continue;
      double far(double ax, double az) => (ax - x) * (ax - x) + (az - z) * (az - z);
      if (far(start.x, start.z) < 25 || district.loot.any((l) => far(l.x, l.z) < 36)) continue;
      district.loot.add(Loot(wanted[n++], x, z));
    }
  }

  void _hide(HidingSpot spot) {
    player
      ..hiding = spot
      ..aiming = player.sprinting = false
      ..speed = 0;
    hides++;
    _hidden = 0;
    _search = 5;
    events.add(CueEvent(Cue.hide, Vector3(spot.x, 1, spot.z)));
    for (final z in zombies) {
      if (!z.alive) continue;
      final hunting = z.state == ZombieState.chase || z.state == ZombieState.attack;
      // Whoever watches the door close knows where to look.
      z.sawHide = hunting && z.kind != ZombieKind.blind && _near(z.x, z.z, 10) && district.lineOfSight(z.x, z.z, player.x, player.z);
      if (hunting && !z.sawHide) z.memory = 0;
    }
  }

  /// Staying long, or coming back too often, brings someone to the door.
  void _searchParty(double dt) {
    _hidden += dt;
    _search -= dt;
    if (_search > 0 || searchChance <= 0) return;
    _search = 5;
    Zombie? near;
    for (final z in zombies) {
      if (!z.alive || z.distracted > 0 || (z.state != ZombieState.wander && z.state != ZombieState.investigate)) continue;
      if (near == null || _distance2(z.x, z.z) < _distance2(near.x, near.z)) near = z;
    }
    if (near == null) return;
    if (_near(near.x, near.z, 9) && _rng.nextDouble() < searchChance) {
      near
        ..sawHide = true
        ..memory = 6
        ..enter(ZombieState.chase);
    } else {
      near
        ..trail = null
        ..targetX = player.x
        ..targetZ = player.z
        ..enter(ZombieState.investigate);
    }
  }

  void _leaveHiding({bool dragged = false}) {
    player.hiding = null;
    for (final z in zombies) {
      z.sawHide = false;
    }
    events.add(CueEvent(dragged ? Cue.draggedOut : Cue.unhide));
  }

  void _startDodge(double mx, double my, bool moving) {
    final p = player;
    if (p.dodgeRest > 0 || p.stamina < Player.dodgeCost || p.healing > 0) return;
    // Without a direction, one step back.
    if (!moving) (mx, my) = (0, -1);
    final s = math.sin(p.yaw), c = math.cos(p.yaw), n = math.max(math.sqrt(mx * mx + my * my), 1e-6);
    p
      ..dodgeX = (s * my - c * mx) / n
      ..dodgeZ = (c * my + s * mx) / n
      ..dodging = Player.dodgeTime
      ..dodgeRest = .85
      ..stamina = p.stamina - Player.dodgeCost;
    final perfect = zombies.any((z) => z.state == ZombieState.attack && !z.struck && z.timer > z.kind.windUp - .30 && _near(z.x, z.z, z.kind.reach + .7));
    if (perfect) slow = 2.4;
    events.add(CueEvent(perfect ? Cue.perfectDodge : Cue.dodge));
  }

  void _nextItem() {
    final p = player;
    for (var i = 1; i <= ThrowKind.values.length; i++) {
      final k = ThrowKind.values[(p.item.index + i) % ThrowKind.values.length];
      if (p.items[k]! > 0) {
        p.item = k;
        return;
      }
    }
  }

  void _throw(Vector3 direction) {
    final p = player;
    if (p.itemCount == 0 || p.sinceThrow < .6 || p.healing > 0) return;
    p
      ..items[p.item] = p.itemCount - 1
      ..sinceThrow = 0;
    final from = Vector3(p.x + math.cos(p.yaw) * .25, p.y + (p.crouching ? 1.25 : 1.62), p.z - math.sin(p.yaw) * .25);
    thrown.add(Thrown(p.item, from, direction * 12.5 + Vector3(0, 3.4, 0)));
    events.add(const CueEvent(Cue.throwItem));
    if (p.itemCount == 0) _nextItem();
  }

  void _updateThrown(double dt) {
    for (final t in thrown) {
      if (t.landed) {
        t.life -= dt;
        t.pulse -= dt;
        if (t.life > 0 && t.pulse <= 0) {
          t.pulse = 1.3;
          _lure(t);
        }
        continue;
      }
      t
        ..velocity.y -= 9.8 * dt
        ..spin += dt * 11;
      final step = t.velocity * dt, len = step.length;
      final wall = len < 1e-6 ? null : district.raycast(t.position, step / len, maxDistance: len + .06);
      if (wall?.collider != null) {
        // Off the wall and down.
        t.velocity
          ..x *= -.22
          ..z *= -.22;
        if (t.kind == ThrowKind.bottle) {
          _land(t);
          continue;
        }
      } else {
        t.position.add(step);
      }
      final floor = district.groundHeight(t.position.x, t.position.z);
      if (t.position.y <= floor + .06) {
        t.position.y = floor + .06;
        _land(t);
      }
    }
    thrown.removeWhere((t) => t.landed && t.life <= 0);
  }

  void _land(Thrown t) {
    t
      ..landed = true
      ..field = (FlowField.beside(flow)..update(t.position.x, t.position.z))
      ..pulse = 1.3;
    events.add(Landed(t.kind, t.position.clone()));
    _lure(t);
  }

  void _lure(Thrown t) {
    if (t.kind != ThrowKind.flare) {
      makeNoise(t.position.x, t.position.z, t.kind.reach, trail: t.field);
      return;
    }
    // A flare is silent: only those who can see its glow turn round.
    for (final z in zombies) {
      if (!z.alive || z.kind == ZombieKind.blind || z.kind == ZombieKind.stalker || z.sawHide) continue;
      if (z.state == ZombieState.attack || z.state == ZombieState.scream || z.state == ZombieState.stagger) continue;
      final dx = z.x - t.position.x, dz = z.z - t.position.z;
      if (dx * dx + dz * dz > t.kind.reach * t.kind.reach || _near(z.x, z.z, 5.5)) continue;
      if (!district.lineOfSight(z.x, z.z, t.position.x, t.position.z, y: 1.7)) continue;
      z
        ..memory = 0
        ..distracted = 3.2
        ..trail = t.field
        ..targetX = t.position.x
        ..targetZ = t.position.z
        ..enter(ZombieState.investigate);
    }
  }

  void _callHorde(Zombie caller) {
    for (final z in zombies) {
      if (!z.alive || identical(z, caller) || z.state == ZombieState.chase || z.state == ZombieState.attack) continue;
      z
        ..distracted = 0
        ..trail = null
        ..targetX = player.x
        ..targetZ = player.z
        ..enter(ZombieState.investigate);
    }
    _sinceLoud = 0;
    _spawnTimer = math.min(_spawnTimer, .4);
  }

  /// The light that falls on [z], if any: the flashlight or a flare.
  (double, double)? _lightOn(Zombie z) {
    for (final t in thrown) {
      if (t.kind != ThrowKind.flare || !t.landed) continue;
      final dx = z.x - t.position.x, dz = z.z - t.position.z;
      if (dx * dx + dz * dz < 64) return (t.position.x, t.position.z);
    }
    if (!player.lit || !_near(z.x, z.z, 13)) return null;
    final dx = z.x - player.x, dz = z.z - player.z, d = math.max(math.sqrt(dx * dx + dz * dz), 1e-6);
    final f = (math.sin(player.yaw) * dx + math.cos(player.yaw) * dz) / d;
    return f > .93 && district.lineOfSight(z.x, z.z, player.x, player.z) ? (player.x, player.z) : null;
  }

  void _fearLight(Zombie z, double dt) {
    z.fear = math.max(0, z.fear - dt);
    if (phase != GamePhase.playing || z.state == ZombieState.stagger || z.state == ZombieState.dead) return;
    if (_lightOn(z) == null) return;
    if (z.state != ZombieState.flee) events.add(ZombieEvent(ZombieCue.snarl, z.position, z.kind));
    z
      ..fear = 1.6
      ..enter(ZombieState.flee);
  }

  /// The most open of eight ways that leads away from the light.
  (double, double) _awayFromLight(Zombie z) {
    final (lx, lz) = _lightOn(z) ?? (player.x, player.z);
    final dx = z.x - lx, dz = z.z - lz, d = math.max(math.sqrt(dx * dx + dz * dz), 1e-6);
    var best = -9.0;
    var way = (dx / d, dz / d);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4, x = math.sin(a), y = math.cos(a);
      final open = district.raycast(Vector3(z.x, .5, z.z), Vector3(x, 0, y), maxDistance: 4).distance / 4;
      final score = (x * dx + y * dz) / d + open * 1.2;
      if (score > best) {
        best = score;
        way = (x, y);
      }
    }
    return way;
  }

  // --- the dog -------------------------------------------------------------

  void _updateEcho(double dt, PlayerInput input) {
    final e = echo, p = player;
    e
      ..timer += dt
      ..sinceBark += dt
      ..sinceGrowl += dt
      ..tired = math.max(0, e.tired - dt)
      ..calm = math.max(0, e.calm - dt);
    if (input.bark) {
      if (e.tired > 0 || e.state == EchoState.run || e.state == EchoState.bark) {
        events.add(const CueEvent(Cue.echoTired));
      } else {
        // Straight ahead, as far as nothing stands in the way.
        final way = Vector3(math.sin(p.yaw), 0, math.cos(p.yaw));
        final free = math.max(0.0, district.raycast(Vector3(p.x, .45, p.z), way, maxDistance: 10).distance - .7);
        e
          ..targetX = p.x + way.x * free
          ..targetZ = p.z + way.z * free
          ..tired = Echo.rest
          ..enter(EchoState.run);
      }
    }
    _warn(e);

    (double, double)? heading;
    var wanted = 0.0;
    double gapTo(double x, double z) => math.sqrt((x - e.x) * (x - e.x) + (z - e.z) * (z - e.z));
    switch (e.state) {
      case EchoState.run:
        final gap = gapTo(e.targetX, e.targetZ);
        if (gap < .6 || e.timer > 2.6) {
          e
            ..left = Echo.barks
            ..enter(EchoState.bark);
        } else {
          heading = ((e.targetX - e.x) / gap, (e.targetZ - e.z) / gap);
          wanted = Echo.pace;
        }
      case EchoState.bark:
        if (e.timer > .8) {
          e.timer = 0;
          if (e.left-- > 0) {
            e.sinceBark = 0;
            events.add(EchoEvent(EchoCue.bark, e.position));
            makeNoise(e.x, e.z, 24, trail: FlowField.beside(flow)..update(e.x, e.z));
          } else {
            e.enter(EchoState.follow);
          }
        }
      case EchoState.sniff:
        final l = e.scent!, gap = gapTo(l.x, l.z);
        if (l.discovered) {
          e.enter(EchoState.follow);
        } else if (e.timer > 5 || !_near(e.x, e.z, 13)) {
          e
            ..lost.add(l)
            ..enter(EchoState.follow);
        } else if (gap < .8) {
          e.enter(EchoState.dig);
        } else {
          heading = ((l.x - e.x) / gap, (l.z - e.z) / gap);
          wanted = 3.4;
        }
      case EchoState.dig:
        if (e.timer > 1.3) {
          e.scent!.discovered = true;
          e.sinceBark = 0;
          events.add(EchoEvent(EchoCue.scent, e.position));
          e.enter(EchoState.follow);
        }
      case EchoState.follow:
        final gap = gapTo(p.x, p.z);
        // At heel: on the left and a little ahead, out of the camera's way.
        final s = math.sin(p.yaw), c = math.cos(p.yaw);
        var (hx, hz) = district.slide(p.x + c * 1.15 + s * .7, p.z - s * 1.15 + c * .7, Echo.radius);
        if (!district.lineOfSight(p.x, p.z, hx, hz, y: .4)) (hx, hz) = (p.x, p.z);
        final off = gapTo(hx, hz);
        // He waits for a real move before he gets up.
        if (off > (e.speed > .5 ? .35 : 1.0)) {
          heading = district.lineOfSight(e.x, e.z, hx, hz, y: .4) ? ((hx - e.x) / off, (hz - e.z) / off) : flow.direction(e.x, e.z);
          wanted = (1.0 + off * 1.9).clamp(0, Echo.pace).toDouble();
        }
        // Left behind by a gate or a corner: he finds another way round.
        e.stuck = gap > 5 && e.moved < .6 * dt ? e.stuck + dt : 0;
        if (e.stuck > 4 || gap > 26) {
          final (x, z) = district.slide(p.x - math.sin(p.yaw) * 1.4, p.z - math.cos(p.yaw) * 1.4, Echo.radius);
          e
            ..x = x
            ..z = z
            ..stuck = 0;
        }
        if (e.timer > 1.5 && p.hiding == null) {
          for (final l in district.loot) {
            if (!l.hidden || l.discovered || l.taken || e.lost.contains(l) || !_near(l.x, l.z, 12) || !district.lineOfSight(e.x, e.z, l.x, l.z, y: .4)) continue;
            e
              ..scent = l
              ..enter(EchoState.sniff);
            break;
          }
        }
    }
    e.speed += (wanted - e.speed) * (1 - math.exp(-dt * 7));
    if (heading case (final hx, final hz)) {
      e.turnTowards(hx, hz, dt * 9);
      final (nx, nz) = district.slide(e.x + math.sin(e.yaw) * e.speed * dt, e.z + math.cos(e.yaw) * e.speed * dt, Echo.radius);
      e
        ..moved = math.sqrt((nx - e.x) * (nx - e.x) + (nz - e.z) * (nz - e.z))
        ..stride += e.moved
        ..x = nx
        ..z = nz;
    } else {
      e.moved = 0;
      e.speed = math.min(e.speed, .2);
    }
    e.y = district.groundHeight(e.x, e.z);
  }

  /// Growls at the nearest infected that comes closer unseen.
  void _warn(Echo e) {
    if (e.calm > 0 || e.state == EchoState.bark) return;
    Zombie? near;
    var best = 14.0 * 14;
    for (final z in zombies) {
      if (!z.alive || (z.state == ZombieState.wander && z.kind != ZombieKind.stalker)) continue;
      final d = _distance2(z.x, z.z);
      if (d > best) continue;
      final ahead = (math.sin(player.yaw) * (z.x - player.x) + math.cos(player.yaw) * (z.z - player.z)) / math.max(math.sqrt(d), 1e-6);
      if (ahead > .55 && player.hiding == null && district.lineOfSight(z.x, z.z, player.x, player.z)) continue;
      best = d;
      near = z;
    }
    if (near == null) return;
    near.marked = 4;
    var angle = (math.atan2(near.x - player.x, near.z - player.z) - player.yaw) % (2 * math.pi);
    if (angle > math.pi) angle -= 2 * math.pi;
    e
      ..calm = 7
      ..sinceGrowl = 0;
    if (e.state == EchoState.follow) e.turnTowards(near.x - e.x, near.z - e.z, 3);
    events.add(EchoEvent(EchoCue.growl, e.position, angle));
  }

  // --- infected ------------------------------------------------------------

  /// Alerts every zombie that can hear a sound of the given [radius].
  ///
  /// With a [trail] the sound is a lure: it also turns away those who hunt
  /// the player from afar.
  void makeNoise(double x, double z, double radius, {FlowField? trail}) {
    if (radius <= 0) return;
    final own = trail == null && _near(x, z, 1.5);
    if (own && radius > 12) _sinceLoud = 0;
    for (final o in zombies) {
      if (!o.alive || o.state == ZombieState.scream || o.state == ZombieState.flee) continue;
      final dx = o.x - x, dz = o.z - z, d2 = dx * dx + dz * dz, blind = o.kind == ZombieKind.blind;
      final range = blind ? radius * 1.5 : radius;
      if (d2 > range * range) continue;
      // The Blind One hunts by ear alone.
      if (blind && own && d2 < 81) {
        o.memory = 2.6;
        if (o.state == ZombieState.wander || o.state == ZombieState.investigate) {
          o.enter(ZombieState.chase);
          events.add(ZombieEvent(ZombieCue.snarl, o.position, o.kind));
        }
        continue;
      }
      if (o.state == ZombieState.attack) continue;
      if (o.state == ZombieState.chase) {
        if (trail == null || _near(o.x, o.z, 5.5) || o.sawHide) continue;
        o.memory = 0;
      }
      if (trail != null) o.distracted = 3.2;
      o.trail = trail;
      o.targetX = x;
      o.targetZ = z;
      if (o.state != ZombieState.stagger) o.enter(ZombieState.investigate);
    }
  }

  void _hitZombie(Zombie z, Vector3 dir, {required bool head}) {
    z.health -= head ? Sidearm.headDamage : Sidearm.bodyDamage;
    z.hitX = dir.x;
    z.hitZ = dir.z;
    z.lastHitHead = head;
    if (z.health <= 0) {
      z.enter(ZombieState.dead);
      z.speed = 0;
      kills++;
      events.add(ZombieEvent(ZombieCue.fall, z.position, z.kind));
    } else {
      // The heavy ones only flinch when hit in the head.
      if (z.kind != ZombieKind.brute || head) {
        z.state = ZombieState.chase;
        z.enter(ZombieState.stagger);
      } else if (z.state != ZombieState.attack) {
        z.enter(ZombieState.chase);
      }
      z.memory = 8;
      events.add(ZombieEvent(ZombieCue.hit, z.position, z.kind));
    }
  }

  bool _sees(Zombie z) {
    if (player.hiding != null) return z.sawHide;
    final dx = player.x - z.x, dz = player.z - z.z;
    final d2 = dx * dx + dz * dz, low = player.crouching;
    if (z.kind == ZombieKind.blind) return d2 < .95 * .95;
    final close = low ? 1.3 : 2.2;
    if (d2 < close * close) return true;
    if (z.distracted > 0 && d2 > 4.5 * 4.5) return false;
    final range = (13.0 + (player.lit ? 5 : 0) + contamination * 4) * rules.senses * (low ? .55 : 1);
    if (d2 > range * range) return false;
    final facing = (math.sin(z.yaw) * dx + math.cos(z.yaw) * dz) / math.sqrt(d2);
    // Crouched, a car or a low wall is enough to be out of sight.
    return facing > .25 && district.lineOfSight(z.x, z.z, player.x, player.z, y: low ? .85 : 1.5);
  }

  void _updateZombies(double dt) {
    for (final z in zombies) {
      z
        ..timer += dt
        ..marked = math.max(0, z.marked - dt)
        ..distracted = math.max(0, z.distracted - dt)
        ..call = math.max(0, z.call - dt);
      if (!z.alive) continue;
      if (phase == GamePhase.playing) {
        z.nextVoice -= dt;
        if (z.nextVoice <= 0) {
          z.nextVoice = 4 + _rng.nextDouble() * 7;
          if (_near(z.x, z.z, 26)) events.add(ZombieEvent(ZombieCue.groan, z.position, z.kind));
        }
      }
      _think(z, dt);
    }
    zombies.removeWhere((z) => !z.alive && z.timer > 9);
  }

  void _think(Zombie z, double dt) {
    final sees = player.alive && phase == GamePhase.playing && _sees(z);
    if (sees && z.kind != ZombieKind.blind) z.memory = 6;
    if (z.kind == ZombieKind.stalker) _fearLight(z, dt);
    z.memory = math.max(0, z.memory - dt);
    var wanted = 0.0;
    (double, double)? heading;
    final prey = _prey(z), px = prey?.x ?? player.x, pz = prey?.z ?? player.z;
    double gap2() => (px - z.x) * (px - z.x) + (pz - z.z) * (pz - z.z);

    switch (z.state) {
      case ZombieState.wander:
        if (sees) {
          z.enter(ZombieState.chase);
          events.add(ZombieEvent(ZombieCue.snarl, z.position, z.kind));
          break;
        }
        if (z.timer > 3.5 + z.gait * 3) {
          z.timer = 0;
          final a = _rng.nextDouble() * 2 * math.pi;
          z.targetX = z.x + math.sin(a) * 5;
          z.targetZ = z.z + math.cos(a) * 5;
        }
        if (z.timer < 2.6) {
          heading = _straight(z, z.targetX, z.targetZ);
          wanted = .55;
        }
      case ZombieState.investigate:
        if (sees) {
          z.enter(ZombieState.chase);
          events.add(ZombieEvent(ZombieCue.snarl, z.position, z.kind));
          break;
        }
        heading = _straight(z, z.targetX, z.targetZ);
        if (heading != null && !district.lineOfSight(z.x, z.z, z.targetX, z.targetZ, y: .5)) {
          heading = (z.trail ?? flow).direction(z.x, z.z) ?? heading;
        }
        // Something to look at makes them hurry.
        wanted = z.distracted > 0 ? math.max(1.05, z.pace * .8) : 1.05;
        if (heading == null || z.timer > 14) {
          if (player.hiding != null && _near(z.x, z.z, 9) && _rng.nextDouble() < searchChance) {
            z
              ..sawHide = true
              ..memory = 6
              ..enter(ZombieState.chase);
          } else {
            z.enter(ZombieState.wander);
          }
        }
      case ZombieState.chase:
        if (z.memory <= 0) {
          z
            ..targetX = player.x
            ..targetZ = player.z
            ..trail = null
            ..enter(ZombieState.investigate);
          break;
        }
        if (z.kind == ZombieKind.screamer && z.call <= 0 && sees && gap2() < 17 * 17) {
          z.enter(ZombieState.scream);
          break;
        }
        if (player.alive && gap2() < z.kind.reach * z.kind.reach) {
          z.enter(ZombieState.attack);
          break;
        }
        // Straight at the player across open ground, the flow field otherwise.
        heading = district.lineOfSight(z.x, z.z, px, pz, y: .5) ? _straight(z, px, pz) : flow.direction(z.x, z.z);
        wanted = z.pace * (1 + contamination * .35);
      case ZombieState.attack:
        z.turnTowards(px - z.x, pz - z.z, dt * (z.kind == ZombieKind.brute ? 1.6 : 4));
        if (!z.struck && z.timer > z.kind.windUp) {
          z.struck = true;
          final reach = z.kind.reach + .3;
          if (gap2() < reach * reach) {
            if (prey != null) {
              _hurtCivilian(prey, z.kind.damage);
            } else if (player.hiding == null) {
              _hurt(z.kind.damage);
            } else if (z.sawHide) {
              _leaveHiding(dragged: true);
              _hurt(z.kind.damage * .5);
            }
          }
        }
        if (z.timer > z.kind.rest) z.enter(ZombieState.chase);
      case ZombieState.stagger:
        if (z.timer < .16) {
          final (nx, nz) = district.slide(z.x + z.hitX * dt * 1.6, z.z + z.hitZ * dt * 1.6, z.kind.radius);
          z.x = nx;
          z.z = nz;
        }
        if (z.timer > .5) z.enter(ZombieState.chase);
      case ZombieState.scream:
        z.turnTowards(px - z.x, pz - z.z, dt * 5);
        if (!z.struck && z.timer > 1.25) {
          z
            ..struck = true
            ..call = 17;
          events.add(ZombieEvent(ZombieCue.scream, z.position, z.kind));
          _callHorde(z);
        }
        if (z.timer > 2.6) z.enter(ZombieState.chase);
      case ZombieState.flee:
        heading = _awayFromLight(z);
        wanted = z.pace * 1.1;
        if (z.fear <= 0) z.enter(z.memory > 0 ? ZombieState.chase : ZombieState.wander);
      case ZombieState.dead:
        return;
    }

    if (district.inWater(z.x, z.z)) wanted *= .85;
    z.speed += (wanted - z.speed) * (1 - math.exp(-dt * 5));
    if (heading case (final hx, final hz)) {
      // Keep a little distance from the others.
      var ax = hx, az = hz;
      for (final o in zombies) {
        if (identical(o, z) || !o.alive) continue;
        final dx = z.x - o.x, dz = z.z - o.z, d2 = dx * dx + dz * dz;
        if (d2 < 1.1 && d2 > 1e-6) {
          ax += dx / d2 * .35;
          az += dz / d2 * .35;
        }
      }
      z.turnTowards(ax, az, dt * 4.5);
      final nx = z.x + math.sin(z.yaw) * z.speed * dt, nz = z.z + math.cos(z.yaw) * z.speed * dt;
      final (sx, sz) = district.slide(nx, nz, z.kind.radius);
      z.x = sx;
      z.z = sz;
    }
    z.y = district.groundHeight(z.x, z.z);
    // Never stand inside the player.
    final dx = z.x - player.x, dz = z.z - player.z, d2 = dx * dx + dz * dz;
    if (d2 < .49 && d2 > 1e-6) {
      final d = math.sqrt(d2);
      final (sx, sz) = district.slide(player.x + dx / d * .7, player.z + dz / d * .7, z.kind.radius);
      z.x = sx;
      z.z = sz;
    }
  }

  static (double, double)? _straight(Zombie z, double x, double y) {
    final dx = x - z.x, dz = y - z.z, d = math.sqrt(dx * dx + dz * dz);
    return d < .5 ? null : (dx / d, dz / d);
  }

  /// A follower closer than the player draws the attack.
  Civilian? _prey(Zombie z) {
    Civilian? best;
    var d = math.min(36.0, _distance2(z.x, z.z));
    for (final c in civilians) {
      if (c.state != CivilianState.following) continue;
      final dx = c.x - z.x, dz = c.z - z.z, e = dx * dx + dz * dz;
      if (e < d) {
        d = e;
        best = c;
      }
    }
    return best;
  }

  /// 0 when the boat is called, 1 when it docks. Zero elsewhere.
  double get siege => district.id == LevelId.harbour && _allDevices ? 1 - holdLeft / holdTime : 0;

  /// Keeps up the pressure: more contamination, more infected.
  void _updateDirector(double dt) {
    _spawnTimer -= dt;
    if (_spawnTimer > 0) return;
    _spawnTimer = (rules.interval - contamination * 1.6 - siege * .8).clamp(.8, 9).toDouble();
    final done = district.id == LevelId.market ? rescued : devicesOnline;
    final wanted = math.min(math.min(maxZombies, rules.cap), rules.base + (contamination * rules.perContamination).round() + (district.id == LevelId.quarter ? done * 2 : done) + (siege * 7).round());
    if (aliveZombies < wanted) _spawn();
  }

  ZombieKind _kind() {
    // The first ones to arrive are always ordinary.
    if (time < 8) return ZombieKind.walker;
    // At most one Screamer and two of each other special kind at a time.
    var special = _rng.nextDouble();
    for (final (kind, share, most) in [(ZombieKind.screamer, rules.screamers, 1), (ZombieKind.blind, rules.blinds, 2), (ZombieKind.stalker, rules.stalkers, 2)]) {
      if (special < share && zombies.where((z) => z.alive && z.kind == kind).length < most) return kind;
      special -= share;
      if (special < 0) break;
    }
    final roll = _rng.nextDouble(), brutes = zombies.where((z) => z.alive && z.kind == ZombieKind.brute).length;
    if (roll < rules.brutes && brutes < (siege > .5 ? 3 : 2)) return ZombieKind.brute;
    return roll > 1 - rules.runners - siege * .15 && rules.runners > 0 ? ZombieKind.runner : ZombieKind.walker;
  }

  void _spawn() {
    // Only places connected to the player: nobody waits behind a closed gate.
    final free = district.spawnPoints.where((s) {
      if (_near(s.x, s.z, district.ambience.indoor ? 13 : 17) || flow.distanceAt(s.x, s.z) < 0) return false;
      return !district.lineOfSight(s.x, s.z, player.x, player.z) || !_near(s.x, s.z, 30);
    }).toList();
    if (free.isEmpty) return;
    final s = free[_rng.nextInt(free.length)];
    add(_kind(), s.x + _rng.nextDouble() - .5, s.z + _rng.nextDouble() - .5);
  }

  /// Puts one infected into the level.
  Zombie add(ZombieKind kind, double px, double pz) {
    final (x, z) = district.slide(px, pz, kind.radius);
    final zombie = Zombie(_nextId++, x, z, _rng, kind)..y = district.groundHeight(x, z);
    // Later arrivals know where the noise came from. A quiet player leaves
    // them guessing.
    if (time > 5) {
      final doubt = _sinceLoud > 9 ? 26.0 : 0.0;
      zombie
        ..targetX = player.x + (_rng.nextDouble() - .5) * doubt
        ..targetZ = player.z + (_rng.nextDouble() - .5) * doubt
        ..enter(ZombieState.investigate);
    }
    zombies.add(zombie);
    return zombie;
  }
}
