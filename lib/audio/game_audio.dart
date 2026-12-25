import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_scene/audio.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_scene_soloud/flutter_scene_soloud.dart';
import 'package:vector_math/vector_math.dart';

import '../core/settings.dart';
import '../sim/district.dart';
import '../sim/events.dart';
import '../sim/game_sim.dart';
import '../sim/stealth.dart';
import '../sim/zombie.dart';

/// Music, ambience and positional sound effects.
///
/// If the device refuses to open its audio output the game stays silent and
/// goes on.
class GameAudio {
  GameAudio(this._scene, this._settings);

  final Scene _scene;
  final Settings _settings;
  final math.Random _rng = math.Random();

  static const _names = [
    'shot', 'dry', 'reload', 'hit', 'impact', 'smash', 'step1', 'step2', 'step3', 'groan1', 'groan2', 'groan3', 'snarl', 'fall', 'hurt', 'pickup', 'ui', 'purifier_on', 'shelter', 'thunder', //
    'shriek', 'runner_breath', 'roar', 'brute_groan', 'stomp', 'wade1', 'wade2', 'fuse', 'power_on', 'grille', 'valve', 'horn', 'beacon', 'relief', 'alarm', //
    'bark', 'growl', 'whine', 'bottle', 'radio', 'flare', 'whoosh', 'locker', 'slow', 'scream', 'screamer_breath', 'blind_call', 'blind_snarl', 'stalker_call', 'stalker_hiss',
  ];
  static const _loops = ['music_loop', 'tension_loop', 'wind_loop', 'rain_loop', 'heart_loop', 'drip_loop', 'sea_loop'];
  static const _spots = ['fire_loop', 'purifier_loop', 'steam_loop'];

  final Map<String, AudioClip> _clips = {};
  final Map<String, AudioVoice> _beds = {};
  final Map<String, double> _levels = {};
  final List<Node> _nodes = [];
  final Map<Device, ClipAudioSource> _machines = {};
  final Map<int, double> _stomps = {};
  final Map<Thrown, double> _tunes = {};
  District? _district;
  SoloudAudioEngine? _engine;
  AudioBus? _music, _effects;
  bool _starting = false;
  int _foot = 0;

  bool get ready => _beds.length == _loops.length;

  /// Call after the first touch: browsers keep audio locked until then.
  Future<void> start() async {
    if (_starting) return;
    _starting = true;
    try {
      final engine = SoloudAudioEngine();
      _scene.root.addComponent(engine);
      _engine = engine;
      for (final n in [..._names, ..._loops, ..._spots]) {
        _clips[n] = await engine.loadClip('assets/audio/$n.wav');
      }
      _music = engine.createBus('music');
      _effects = engine.createBus('effects');
      applyVolumes();
      for (final n in _loops) {
        _beds[n] = engine.playMusic(_clips[n]!, bus: n == 'music_loop' || n == 'tension_loop' ? _music : _effects, volume: 0);
        _levels[n] = 0;
      }
      if (_district case final d?) enter(d);
    } on Object catch (e) {
      debugPrint('Audio is unavailable: $e');
    }
  }

  /// Puts the fires, the machines and the leaks of a level in place.
  void enter(District d) {
    _district = d;
    _nodes
      ..forEach(_scene.remove)
      ..clear();
    _machines.clear();
    _stomps.clear();
    if (_effects == null) return;
    final near = AudioAttenuation(minDistance: 1.2, maxDistance: 16, rolloff: AudioRolloff.linear);
    ClipAudioSource loop(String clip, double x, double y, double z, double volume) {
      final s = ClipAudioSource(clip: _clips[clip], looping: true, autoplay: true, volume: volume, bus: _effects, attenuation: near);
      final n = Node(name: 'sound $clip')
        ..position = Vector3(x, y, z)
        ..addComponent(s);
      _nodes.add(n);
      _scene.add(n);
      return s;
    }

    for (final f in d.fires) {
      loop('fire_loop', f.x, d.groundHeight(f.x, f.z) + .9, f.z, .8);
    }
    for (final v in d.devices) {
      if (v.kind case DeviceKind.purifier || DeviceKind.generator) _machines[v] = loop('purifier_loop', v.x, 1.2, v.z, 0);
      if (v.kind == DeviceKind.valve) _machines[v] = loop('steam_loop', v.x, 1.2, v.z, .7);
    }
  }

  void applyVolumes() {
    _music?.volume = _settings.musicVolume;
    _effects?.volume = _settings.effectsVolume;
  }

  void ui() => _play('ui', volume: .5);

  void _play(String name, {Vector3? at, double volume = 1, double vary = 0, double reach = 30}) {
    final clip = _clips[name];
    final engine = _engine;
    if (clip == null || engine == null || _effects == null) return;
    engine.playOneShot(
      clip,
      position: at,
      volume: volume,
      pitch: 1 + (_rng.nextDouble() * 2 - 1) * vary,
      bus: _effects,
      attenuation: at == null ? null : AudioAttenuation(minDistance: 1.5, maxDistance: reach, rolloff: AudioRolloff.linear),
    );
  }

  void handle(GameEvent e, GameSim sim) {
    switch (e) {
      case ShotFired(:final end, :final surface):
        _play('shot', volume: .85, vary: .04);
        if (surface == HitSurface.body || surface == HitSurface.head) {
          _play('hit', at: end, volume: .9, vary: .1);
        } else if (surface != HitSurface.none) {
          _play('impact', at: end, volume: .6, vary: .15);
        }
      case ZombieEvent(:final cue, :final position, :final kind):
        final (call, attack) = switch (kind) { ZombieKind.walker => ('groan${1 + _rng.nextInt(3)}', 'snarl'), ZombieKind.runner => ('runner_breath', 'shriek'), ZombieKind.brute => ('brute_groan', 'roar'), ZombieKind.screamer => ('screamer_breath', 'screamer_breath'), ZombieKind.blind => ('blind_call', 'blind_snarl'), ZombieKind.stalker => ('stalker_call', 'stalker_hiss') };
        switch (cue) {
          case ZombieCue.groan:
            _play(call, at: position, vary: .12, reach: 28);
          case ZombieCue.snarl:
            _play(attack, at: position, vary: .10, reach: kind == ZombieKind.brute ? 44 : 34);
          case ZombieCue.scream:
            _play('scream', at: position, volume: _settings.gentle ? .6 : 1, vary: .05, reach: 70);
          case ZombieCue.hit:
            _play(call, at: position, volume: .6, vary: .2);
          case ZombieCue.fall:
            _play('fall', at: position, vary: .08);
            if (kind == ZombieKind.brute) _play('stomp', at: position);
        }
      case CrateBroken(:final position):
        _play('smash', at: position, vary: .08);
      case Landed(:final kind, :final position):
        switch (kind) {
          case ThrowKind.bottle:
            _play('bottle', at: position, vary: .08, reach: 40);
          case ThrowKind.radio:
            _play('dry', at: position);
          case ThrowKind.flare:
            _play('flare', at: position, reach: 40);
        }
      case EchoEvent(:final cue, :final position):
        _play(switch (cue) { EchoCue.growl => 'growl', EchoCue.bark => 'bark', EchoCue.scent => 'whine' }, at: position, vary: .06, reach: 45);
      case CueEvent(:final cue, :final position):
        switch (cue) {
          case Cue.step:
            _foot = (_foot + 1) % 3;
            _play('step${_foot + 1}', volume: sim.player.sprinting ? .55 : .3, vary: .08);
          case Cue.dryFire:
            _play('dry');
          case Cue.reload:
            _play('reload', volume: .8);
          case Cue.hurt:
            _play('hurt', volume: _settings.gentle ? .4 : .8, vary: .06);
          case Cue.splash:
            _foot = (_foot + 1) % 2;
            _play('wade${_foot + 1}', volume: sim.player.sprinting ? .7 : .45, vary: .10);
          case Cue.heal || Cue.pickup || Cue.battery:
            _play('pickup', volume: .7);
          case Cue.vision || Cue.visionOff || Cue.light:
            _play('ui', volume: .6);
          case Cue.dodge || Cue.throwItem:
            _play('whoosh', volume: .6, vary: .1);
          case Cue.perfectDodge:
            _play('whoosh', volume: .6);
            _play('slow', volume: .9);
          case Cue.hide || Cue.unhide:
            _play('locker', volume: .7, vary: .06);
          case Cue.draggedOut:
            _play('locker', volume: 1);
            _play('hurt', volume: _settings.gentle ? .4 : .7);
          case Cue.echoTired:
            _play('whine', at: sim.echo.position, volume: .6);
          case Cue.deviceStart:
            _play('dry', at: position);
          case Cue.purifierOn:
            _play('purifier_on', at: position, reach: 60);
          case Cue.fuse:
            _play('fuse', at: position);
          case Cue.powerOn:
            _play('power_on', volume: .9);
          case Cue.grille:
            _play('grille', at: position, reach: 60);
          case Cue.valve:
            _play('valve', at: position, reach: 40);
          case Cue.beacon:
            _play('beacon', at: position, reach: 40);
            _play('alarm', volume: .4);
          case Cue.boat:
            _play('horn', volume: .8);
          case Cue.found || Cue.rescued:
            _play('relief', volume: .7);
          case Cue.civilianDown:
            _play('hurt', at: position, volume: .8, vary: .1);
          case Cue.exitOpen:
            _play(sim.district.id == LevelId.harbour ? 'horn' : 'shelter', volume: .9);
          case Cue.thunder:
            _play('thunder', volume: .55 + _rng.nextDouble() * .4, vary: .1);
          case Cue.win:
            _play('shelter');
          case Cue.lose:
            _play('fall');
        }
    }
  }

  void _level(String name, double target, double dt, {double rate = 1.2}) {
    final voice = _beds[name];
    if (voice == null) return;
    final now = _levels[name]!, next = now + (target - now) * (1 - math.exp(-dt * rate));
    if ((next - now).abs() < .0005) return;
    _levels[name] = next;
    voice.volume = next;
  }

  /// Mixes the beds: tension rises with every infected on the hunt.
  void update(double dt, GameSim sim, {required bool playing, required bool muted}) {
    if (!ready) return;
    var threat = 0.0;
    if (playing) {
      for (final z in sim.zombies) {
        if (z.state != ZombieState.chase && z.state != ZombieState.attack) continue;
        final dx = z.x - sim.player.x, dz = z.z - sim.player.z;
        threat += (1 - math.sqrt(dx * dx + dz * dz) / 24).clamp(0.0, 1.0) * .6;
      }
    }
    threat = threat.clamp(0.0, 1.0);
    final weak = playing && !_settings.gentle ? (1 - sim.player.health / 40).clamp(0.0, 1.0) : 0.0;
    final open = muted ? .25 : 1.0;
    _level('music_loop', (.55 - threat * .35) * (muted ? .6 : 1), dt);
    _level('tension_loop', threat * .75 * open, dt, rate: threat > (_levels['tension_loop'] ?? 0) ? 1.8 : .5);
    final d = sim.district;
    _level('wind_loop', (d.ambience.indoor ? .10 : .35) * open, dt);
    _level('drip_loop', d.id == LevelId.metro ? .6 * open : 0, dt);
    _level('sea_loop', d.id == LevelId.harbour ? .5 * open : 0, dt);
    _level('rain_loop', sim.rain * .7 * open, dt);
    _level('heart_loop', weak * .9 * open, dt, rate: 3);
    for (final MapEntry(key: p, value: source) in _machines.entries) {
      final target = p.kind == DeviceKind.valve ? (p.active ? 0.0 : .7 * (1 - p.progress * .6)) : (p.active ? .8 : p.progress * .5);
      if ((source.volume - target).abs() > .02) source.volume = target;
    }
    // A radio plays its tune again and again.
    _tunes.removeWhere((t, _) => !sim.thrown.contains(t));
    for (final t in sim.thrown) {
      if (t.kind != ThrowKind.radio || !t.landed || muted) continue;
      final left = (_tunes[t] ?? 0) - dt;
      _tunes[t] = left > 0 ? left : 2.5;
      if (left <= 0) _play('radio', at: t.position, volume: .8, reach: 40);
    }
    // The ground answers to every step of a brute.
    for (final z in sim.zombies) {
      if (z.kind != ZombieKind.brute || !z.alive || muted) continue;
      final walked = (_stomps[z.id] ?? 0) + z.speed * dt;
      _stomps[z.id] = walked > .85 ? 0 : walked;
      if (walked > .85) _play('stomp', at: Vector3(z.x, z.y, z.z), volume: .7, vary: .08, reach: 22);
    }
  }
}
