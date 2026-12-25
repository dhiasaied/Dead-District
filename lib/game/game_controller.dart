import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' show Camera;

import '../audio/game_audio.dart';
import '../core/dev_options.dart';
import '../core/progress.dart';
import '../core/settings.dart';
import '../core/strings.dart';
import '../scene/world_view.dart';
import '../sim/autopilot.dart';
import '../sim/district.dart';
import '../sim/events.dart';
import '../sim/game_sim.dart';
import '../sim/player.dart';
import '../sim/stealth.dart';
import '../sim/zombie.dart';

enum Stage { loading, failed, title, menu, map, briefing, playing, paused, over }

/// Connects the simulation, the 3D view, the sound and the interface.
class GameController extends ChangeNotifier {
  GameController(this.settings, [Campaign? campaign]) : campaign = campaign ?? Campaign() {
    settings.addListener(_applySettings);
  }

  final Settings settings;
  final Campaign campaign;

  /// The level shown in the briefing or being played.
  LevelId level = LevelId.quarter;
  final PlayerInput input = PlayerInput();

  /// Ticks about twenty times a second, for the head-up display.
  final ValueNotifier<int> pulse = ValueNotifier(0);

  /// 1 is a black screen. Drives every transition.
  final ValueNotifier<double> black = ValueNotifier(1);

  /// How far the shaders are, 0..1, while loading.
  final ValueNotifier<double> progress = ValueNotifier(0);
  Timer? _watchdog;

  Stage _stage = Stage.loading;
  Stage get stage => _stage;
  String? failure;

  WorldView? world;
  GameAudio? audio;
  GameSim sim = GameSim(phase: GamePhase.attract);
  Strings get strings => Strings(settings.french);

  /// Shown while a keyboard is in use, to keep the screen free of buttons.
  bool keyboardInUse = false;

  /// Short messages for the head-up display, newest last.
  final List<({String text, double born})> notices = [];
  double clock = 0;

  /// When each part of the discreet display was last needed.
  double objectiveSeen = -99, healthSeen = -99, ammoSeen = -99, staminaSeen = -99, itemSeen = -99;

  /// The last warning of the dog: when, and from which side.
  double warnedAt = -99, warnedAngle = 0;
  double _lastHealth = 100, _overTimer = 0, _pulseTimer = 0, _playSecond = 0, _blackTarget = 1, _frameTime = 0;
  int _frames = 0;
  final Set<LogicalKeyboardKey> _held = {};
  VoidCallback? _whenBlack;

  /// Plays by itself, in developer builds only.
  Bot? _auto;
  double _speed = 1;

  Future<void> load() async {
    // Never leave the player in front of a frozen loading screen.
    _watchdog = Timer(const Duration(seconds: 120), () {
      if (_stage != Stage.loading) return;
      failure = 'Timeout';
      _go(Stage.failed);
    });
    try {
      final assets = await WorldAssets.load();
      final w = WorldView(assets, sim, settings.quality)..rig.firstPerson = settings.firstPerson;
      world = w;
      audio = GameAudio(w.scene, settings)..enter(sim.district);
    } on Object catch (e, trace) {
      debugPrint('The world could not be loaded: $e\n$trace');
      failure = '$e';
      _go(Stage.failed);
      return;
    }
    notifyListeners();
  }

  /// On the first frame, once shaders and textures are on the GPU.
  void _reveal() {
    if (_stage != Stage.loading) return;
    _watchdog?.cancel();
    _blackTarget = 0;
    _go(Stage.title);
    final dev = DevOptions.current;
    dev.log('ready');
    if (dev.number('level') case final n?) level = LevelId.values[(n.toInt() - 1).clamp(0, LevelId.values.length - 1)];
    _speed = dev.number('speed') ?? 1;
    if (dev.flag('autostart')) {
      if (dev.flag('sound')) unawaited(audio?.start());
      startGame(instant: true);
    } else if (dev.flag('briefing')) {
      openLevel(level);
    } else if (dev.flag('map')) {
      _go(Stage.map);
    } else if (dev.flag('menu')) {
      _go(Stage.menu);
    }
  }

  @visibleForTesting
  void show(Stage s) => _go(s);

  void _go(Stage s) {
    _stage = s;
    notifyListeners();
  }

  void _applySettings() {
    final w = world;
    if (w == null) return;
    w.applyQuality(settings.quality);
    w.rig.firstPerson = settings.firstPerson;
    sim
      ..aimAssist = settings.aimAssist
      ..maxZombies = settings.quality.maxZombies;
    audio?.applyVolumes();
    notifyListeners();
  }

  // --- flow ----------------------------------------------------------------

  void _throughBlack(VoidCallback action) {
    if (_whenBlack != null) return;
    _blackTarget = 1;
    _whenBlack = action;
  }

  /// First touch: unlocks the sound and opens the menu.
  void begin() {
    if (_stage != Stage.title) return;
    unawaited(audio?.start());
    _go(Stage.menu);
  }

  void openMap() => _go(Stage.map);
  void closeMap() => _go(Stage.menu);

  bool canPlay(LevelId id) => campaign.unlocked(id) || DevOptions.current.flag('open');

  /// Shows a level and its briefing before the mission starts.
  void openLevel(LevelId id) => _throughBlack(() {
        level = id;
        _backdrop(id);
        _go(Stage.briefing);
      });

  void _backdrop(LevelId id) {
    sim = GameSim(level: id, phase: GamePhase.attract);
    world?.restart(sim);
    audio?.enter(sim.district);
  }

  void startGame({bool instant = false}) {
    void start() {
      final dev = DevOptions.current;
      sim = GameSim(level: level, seed: dev.number('seed')?.toInt() ?? DateTime.now().millisecondsSinceEpoch & 0xffff, maxZombies: settings.quality.maxZombies, aimAssist: settings.aimAssist);
      _applyDevState(dev);
      world
        ?..restart(sim)
        ..crane = dev.flag('nocrane') ? 0 : 1;
      audio?.enter(sim.district);
      _auto = dev.flag('auto') ? Bot(sim, seed: dev.number('seed')?.toInt() ?? 1) : null;
      _reserve = sim.player.reserve;
      _medkits = sim.player.medkits;
      _warnedBattery = false;
      input
        ..moveX = 0
        ..moveY = 0
        ..sprint = input.aim = input.fire = input.interact = input.crouch = false
        ..clearRequests();
      warnedAt = -99;
      _items = sim.player.items.values.toList();
      _held.clear();
      notices.clear();
      _lastHealth = sim.player.health;
      _overTimer = 0;
      objectiveSeen = clock;
      _go(settings.timeIsUp ? Stage.paused : Stage.playing);
    }

    if (instant) {
      start();
    } else {
      _throughBlack(start);
    }
  }

  void _applyDevState(DevOptions dev) {
    if (!DevOptions.enabled) return;
    final at = dev.numbers('at');
    if (at.length >= 3) {
      sim.player
        ..x = at[0]
        ..z = at[1]
        ..y = sim.district.groundHeight(at[0], at[1])
        ..yaw = at[2]
        ..bodyYaw = at[2];
    }
    sim
      ..hour = dev.number('hour') ?? sim.hour
      ..rain = dev.number('rain') ?? sim.rain
      ..contamination = dev.number('contamination') ?? sim.contamination;
    for (var i = 0; i < (dev.number('done')?.toInt() ?? 0); i++) {
      final d = sim.district.devices[i]..active = true;
      if (d.opens case final g?) sim.district.grilles[g].collider.enabled = false;
    }
  }

  void pause() {
    if (_stage != Stage.playing) return;
    _releaseAll();
    _go(Stage.paused);
  }

  void resume() {
    if (_stage != Stage.paused || settings.timeIsUp) return;
    _go(Stage.playing);
  }

  void leave() => _throughBlack(() {
        _backdrop(LevelId.quarter);
        _go(Stage.menu);
      });

  void _releaseAll() {
    _held.clear();
    input
      ..moveX = 0
      ..moveY = 0
      ..sprint = input.aim = input.fire = input.interact = false;
  }

  // --- input ---------------------------------------------------------------

  /// Turns the view by a drag of ([dx], [dy]) logical pixels.
  void look(double dx, double dy) {
    if (_stage != Stage.playing) return;
    world?.skipCrane();
    final k = .0052 * settings.sensitivity * (sim.player.aiming ? .55 : 1);
    sim.player.look(-dx * k, -dy * k * (settings.invertY ? -1 : 1));
  }

  void toggleCrouch() {
    input
      ..crouch = !input.crouch
      ..sprint = false;
  }

  void toggleCamera() => settings.edit((s) => s.firstPerson = !s.firstPerson);

  static final Set<LogicalKeyboardKey> _steps = {LogicalKeyboardKey.keyW, LogicalKeyboardKey.keyZ, LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyQ, LogicalKeyboardKey.keyS, LogicalKeyboardKey.keyD, ..._arrows};
  static const _arrows = [LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowRight];
  LogicalKeyboardKey? _lastStep;
  double _lastStepAt = -9;

  /// Hardware keyboard, for tablets, emulators and the browser.
  bool onKey(KeyEvent e) {
    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
      if (_stage == Stage.playing) {
        pause();
        return true;
      }
      return false;
    }
    if (_stage != Stage.playing) return false;
    final k = e.logicalKey;
    if (DevOptions.enabled && e is KeyDownEvent) _devView(k.keyLabel);
    if (e is KeyUpEvent) {
      _held.remove(k);
    } else if (e is KeyDownEvent) {
      _held.add(k);
      if (k == LogicalKeyboardKey.keyR) input.reload = true;
      if (k == LogicalKeyboardKey.keyH) input.heal = true;
      if (k == LogicalKeyboardKey.keyF) input.toggleLight = true;
      if (k == LogicalKeyboardKey.keyV) input.toggleVision = true;
      if (k == LogicalKeyboardKey.keyP) toggleCamera();
      if (k == LogicalKeyboardKey.keyC) toggleCrouch();
      if (k == LogicalKeyboardKey.keyJ) input.dodge = true;
      if (k == LogicalKeyboardKey.keyG) input.throwItem = true;
      if (k == LogicalKeyboardKey.keyT) {
        input.nextItem = true;
        itemSeen = clock;
      }
      if (k == LogicalKeyboardKey.keyB) input.bark = true;
      if (k == LogicalKeyboardKey.shiftLeft || k == LogicalKeyboardKey.shiftRight) input.crouch = false;
      // Twice the same way in a quarter of a second is a dodge too.
      if (_steps.contains(k)) {
        if (k == _lastStep && clock - _lastStepAt < .25) input.dodge = true;
        _lastStep = k;
        _lastStepAt = clock;
      }
    }
    bool on(LogicalKeyboardKey a, [LogicalKeyboardKey? b]) => _held.contains(a) || (b != null && _held.contains(b));
    double axis(bool plus, bool minus) => (plus ? 1.0 : 0.0) - (minus ? 1.0 : 0.0);
    final aim = on(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyX);
    // WASD, ZQSD and the arrows all move. While aiming, the arrows aim.
    bool arrow(LogicalKeyboardKey a) => !aim && on(a);
    input
      ..moveX = axis(on(LogicalKeyboardKey.keyD) || arrow(LogicalKeyboardKey.arrowRight), on(LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyQ) || arrow(LogicalKeyboardKey.arrowLeft))
      ..moveY = axis(on(LogicalKeyboardKey.keyW, LogicalKeyboardKey.keyZ) || arrow(LogicalKeyboardKey.arrowUp), on(LogicalKeyboardKey.keyS) || arrow(LogicalKeyboardKey.arrowDown))
      ..sprint = on(LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.shiftRight)
      ..interact = on(LogicalKeyboardKey.keyE)
      ..aim = aim
      ..fire = on(LogicalKeyboardKey.space);
    if (!keyboardInUse) {
      keyboardInUse = true;
      notifyListeners();
    }
    return true;
  }

  /// In developer builds, digits jump to fixed views of the level, N goes to
  /// the next level: x, z, yaw.
  static const _views = <LevelId, List<(double, double, double)>>{
    LevelId.quarter: [(0, 33, 3.14), (-3, -4, 3.5), (20, 10, 0), (-5.5, 19.5, -2.0), (30.5, -16.5, 3.14), (9, -8, 2.75), (-22, 0, 1.57), (5, 12, -2.5), (34, 20, 1.2)],
    LevelId.hospital: [(0, 26, 3.14), (-9, 22, -.6), (-25, -19, 3.14), (24, -20, 2.6), (27, 0, 1.57), (0, 1, 3.14), (-20, 0, 1.57), (24, 22, 1.4)],
    LevelId.metro: [(-28, 30, 2.4), (-14, 24, 2.2), (0, 16, 1.57), (12, 7, .9), (17, 16, 1.57), (25, 4, 3.14), (10, -8, -1.9), (10, -33, -1.57), (-30, -33, -1.57)],
    LevelId.market: [(1, 31, 3.14), (0, 17, 3.14), (0, 1, 1.57), (-6, 1, -1.57), (-22, -24, -.5), (-24, 17, 1.6), (3.4, 32.4, 1.57), (26, -16, 2.4)],
    LevelId.plant: [(0, 30, 3.14), (-12, 10, -2.3), (-27.5, -27, -1.57), (27, 14, 1.57), (13, -3, 2.9), (0, 12, 3.14), (-28, 6, 0), (0, -30, 3.14)],
    LevelId.harbour: [(1, 32, 3.14), (0, 18, 3.14), (0, -2, 3.14), (-14, -14, -1.4), (0, -13, 3.14), (14, -14, 1.4), (5, -12, 3.14), (24, 9, 2.4)],
  };

  void _devView(String key) {
    if (key == '0') {
      // One infected, five metres ahead.
      final p = sim.player;
      sim.zombies.add(Zombie(100000 + sim.zombies.length + sim.kills * 100, p.x + math.sin(p.yaw) * 5, p.z + math.cos(p.yaw) * 5, math.Random(4), ZombieKind.values[(DevOptions.current.number('kind')?.toInt() ?? sim.zombies.length) % ZombieKind.values.length])
        ..y = p.y
        ..yaw = p.yaw + math.pi);
    }
    if (key == 'N') {
      level = LevelId.values[(level.index + 1) % LevelId.values.length];
      startGame(instant: true);
    }
    final views = _views[sim.district.id]!, i = (int.tryParse(key) ?? 0) - 1;
    if (i >= 0 && i < views.length) {
      final (x, z, yaw) = views[i];
      world?.crane = 0;
      sim.player
        ..x = x
        ..z = z
        ..y = sim.district.groundHeight(x, z)
        ..yaw = yaw
        ..bodyYaw = yaw
        ..pitch = 0
        ..health = 100;
    }
  }

  void touched() {
    if (!keyboardInUse) return;
    keyboardInUse = false;
    _releaseAll();
    notifyListeners();
  }

  // --- frame ---------------------------------------------------------------

  Camera camera() => world!.camera();

  void tick(double dt) {
    final w = world;
    if (w == null) return;
    if (_stage == Stage.loading) {
      scheduleMicrotask(_reveal);
      return;
    }
    if (_stage == Stage.failed) return;
    clock += dt;
    _fade(dt);
    _measure(dt);

    final playing = _stage == Stage.playing;
    if (_stage != Stage.paused) {
      // Long frames are cut into short steps so nothing walks through walls.
      var left = math.min(dt, .1);
      while (left > 1e-6) {
        final step = math.min(left, 1 / 30);
        left -= step;
        if (playing) _arrowKeys(step);
        input.faceView = settings.firstPerson;
        if (_auto case final bot? when playing && w.crane <= 0) {
          for (var i = 0; i < _speed; i++) {
            _steer(bot, step);
          }
        } else {
          sim.step(step, input, aimOrigin: w.rig.position, aimDirection: w.rig.direction);
        }
      }
      for (final e in sim.events) {
        audio?.handle(e, sim);
        _announce(e);
      }
      w.update(math.min(dt, .1), gentle: settings.gentle, menu: sim.phase == GamePhase.attract);
      sim.events.clear();
    }
    audio?.update(dt, sim, playing: playing, muted: _stage != Stage.playing);
    if (playing) _watch(dt);

    _pulseTimer += dt;
    if (_pulseTimer > .05) {
      _pulseTimer = 0;
      pulse.value++;
    }
  }

  void _steer(Bot bot, double dt) {
    input
      ..moveX = 0
      ..moveY = 0
      ..sprint = input.aim = input.fire = input.interact = false;
    final (eye, direction) = bot.drive(input);
    sim.player.pitch = math.asin(direction.y.clamp(-.6, .6));
    sim.step(dt, input, aimOrigin: eye, aimDirection: direction);
  }

  void _arrowKeys(double dt) {
    double axis(LogicalKeyboardKey a, LogicalKeyboardKey b) => (_held.contains(a) ? 1.0 : 0.0) - (_held.contains(b) ? 1.0 : 0.0);
    final x = axis(LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowLeft), y = axis(LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowUp);
    if (input.aim) {
      if (x != 0 || y != 0) look(x * dt * 420, y * dt * 260);
    } else if (x != 0) {
      // Walking sideways with the arrows brings the view along, so the whole
      // district can be crossed without a mouse.
      sim.player.look(-x * dt * .75, 0);
    }
  }

  void _fade(double dt) {
    final b = black.value;
    if (b != _blackTarget) {
      final step = dt * (_blackTarget > b ? 2.6 : 1.1);
      black.value = b < _blackTarget ? math.min(_blackTarget, b + step) : math.max(_blackTarget, b - step);
    } else if (b == 1 && _whenBlack != null) {
      final action = _whenBlack!;
      _whenBlack = null;
      _blackTarget = 0;
      action();
    }
  }

  void _measure(double dt) {
    if (!DevOptions.enabled) return;
    _frames++;
    _frameTime += dt;
    if (_frameTime >= 2) {
      final p = sim.player;
      DevOptions.current.log('fps ${(_frames / _frameTime).toStringAsFixed(1)} stage ${_stage.name} level ${sim.district.id.name} time ${sim.time.toStringAsFixed(0)} goal ${sim.goal.goal.name} phase ${sim.phase.name} '
          'at ${p.x.toStringAsFixed(1)},${p.z.toStringAsFixed(1)} yaw ${p.yaw.toStringAsFixed(2)} hp ${p.health.toStringAsFixed(0)} ammo ${p.rounds}/${p.reserve} '
          'infected ${sim.aliveZombies} kills ${sim.kills} done ${sim.devicesOnline} saved ${sim.rescued} battery ${p.battery.toStringAsFixed(0)} crouch ${p.crouching} hiding ${p.hiding?.kind.name} items ${p.items.values.toList()} echo ${sim.echo.state.name} kinds ${[for (final z in sim.zombies) if (z.alive) '${z.kind.name}:${z.state.name}'].join('/')} slow ${sim.slow.toStringAsFixed(1)} cont ${sim.contamination.toStringAsFixed(2)} audio ${audio?.ready}');
      _frames = 0;
      _frameTime = 0;
    }
  }

  void _notice(String text) {
    notices.add((text: text, born: clock));
    if (notices.length > 3) notices.removeAt(0);
  }

  void _announce(GameEvent e) {
    if (_stage != Stage.playing) return;
    if (e is ShotFired) {
      ammoSeen = clock;
      if (settings.vibration) unawaited(HapticFeedback.lightImpact());
    }
    if (e is EchoEvent && e.cue != EchoCue.bark) {
      if (e.cue == EchoCue.growl) {
        warnedAt = clock;
        warnedAngle = e.angle;
      }
      _notice(e.cue == EchoCue.growl ? strings.echoGrowl(e.angle) : strings.echoFound);
    }
    if (e is ZombieEvent && e.cue == ZombieCue.scream) _notice(strings.screamHeard);
    if (e is! CueEvent) return;
    switch (e.cue) {
      case Cue.pickup:
        ammoSeen = healthSeen = clock;
      case Cue.reload || Cue.dryFire:
        ammoSeen = clock;
        if (e.cue == Cue.dryFire) _notice(strings.emptyGun);
      case Cue.hurt:
        healthSeen = clock;
        if (settings.vibration) unawaited(HapticFeedback.heavyImpact());
      case Cue.deviceStart:
        if (sim.interaction?.device?.kind case DeviceKind.purifier || DeviceKind.generator || DeviceKind.winch) _notice(strings.noiseWarning);
      case Cue.purifierOn:
        _goalNotice(strings.purifierOnline);
      case Cue.fuse:
        _goalNotice(strings.fuseTaken);
      case Cue.powerOn:
        _goalNotice(strings.powerBack);
      case Cue.grille:
        _goalNotice(strings.grilleUp);
      case Cue.valve:
        _goalNotice(strings.valveShut);
      case Cue.beacon:
        _goalNotice(strings.beaconLit);
      case Cue.boat:
        _goalNotice(strings.boatSeen);
      case Cue.exitOpen:
        _goalNotice(strings.exitReady(sim.district.id));
      case Cue.found:
        _goalNotice(strings.foundOne);
      case Cue.rescued:
        _goalNotice(strings.savedOne);
      case Cue.civilianDown:
        _goalNotice(strings.civilianHurt);
      case Cue.perfectDodge:
        _notice(strings.perfectDodge);
        if (settings.vibration) unawaited(HapticFeedback.mediumImpact());
      case Cue.throwItem:
        itemSeen = clock;
      case Cue.draggedOut:
        _notice(strings.draggedOut);
        healthSeen = clock;
      case Cue.echoTired:
        _notice(strings.echoTired);
      case Cue.battery:
        _notice(strings.batteryUp);
        _warnedBattery = false;
      case _:
        break;
    }
  }

  void _goalNotice(String text) {
    _notice(text);
    objectiveSeen = clock;
  }

  int _reserve = 24, _medkits = 1;
  List<int> _items = [];
  bool _warnedBattery = false;

  void _watch(double dt) {
    final p = sim.player;
    if (p.reserve > _reserve && p.reloading <= 0) _notice(strings.gotAmmo(p.reserve - _reserve));
    if (p.medkits > _medkits) _notice(strings.gotMedkit);
    for (final k in ThrowKind.values) {
      if (_items.length > k.index && p.items[k]! > _items[k.index]) {
        _notice(strings.gotItem(k));
        itemSeen = clock;
      }
    }
    _items = p.items.values.toList();
    _reserve = p.reserve;
    _medkits = p.medkits;
    if ((p.health - _lastHealth).abs() > .5 || p.health < 60) healthSeen = clock;
    _lastHealth = p.health;
    if (p.aiming || p.reloading > 0) ammoSeen = clock;
    if (p.stamina < 99) staminaSeen = clock;
    if (p.battery < 20 && !_warnedBattery) {
      _warnedBattery = true;
      _notice(strings.batteryLow);
    }
    notices.removeWhere((n) => clock - n.born > 3.6);

    _playSecond += dt;
    if (_playSecond >= 5) {
      settings.addPlayTime(_playSecond.round());
      _playSecond = 0;
      if (settings.timeIsUp) pause();
    }
    if (sim.phase == GamePhase.won || sim.phase == GamePhase.lost) {
      _overTimer += dt;
      if (_overTimer > (sim.phase == GamePhase.won ? .6 : 2.4)) {
        _releaseAll();
        campaign.record(sim.district.id, sim.score);
        _go(Stage.over);
      }
    }
  }

  @override
  void dispose() {
    settings.removeListener(_applySettings);
    _watchdog?.cancel();
    progress.dispose();
    pulse.dispose();
    black.dispose();
    super.dispose();
  }
}
