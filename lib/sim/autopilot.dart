import 'dart:math' as math;

import 'civilian.dart';
import 'district.dart';
import 'flow_field.dart';
import 'game_sim.dart';
import 'player.dart';
import 'zombie.dart';
import 'package:vector_math/vector_math.dart';

/// Used by the tests and, in developer builds, to check a level on screen.
///
/// Plays a level by its own rules: walks to the objective, holds the button,
/// shoots what comes near. It aims with a human-sized error and reaction, so
/// its results say something about the difficulty.
class Bot {
  Bot(this.sim, {int seed = 1, this.error = .055, this.calm = false}) : _rng = math.Random(seed), _way = FlowField(sim.district);

  final GameSim sim;
  final double error;

  /// Never shoots: used to check that a level can be walked from end to end.
  final bool calm;
  final math.Random _rng;
  final FlowField _way;
  static const dt = 1 / 30;
  double _think = 0, _react = 0;
  int _open = 0;
  Zombie? _target;

  /// The supply being fetched, until when, and those given up.
  Loot? _detour;
  double _until = 0;
  final Set<Loot> _given = {};

  void play({double limit = 900}) {
    while (sim.phase == GamePhase.playing && sim.time < limit) {
      step();
    }
  }

  void step() {
    final input = PlayerInput();
    final (eye, direction) = drive(input);
    sim
      ..step(dt, input, aimOrigin: eye, aimDirection: direction)
      ..events.clear();
  }

  /// Fills [input] for the next step and returns the line of fire.
  (Vector3, Vector3) drive(PlayerInput input) {
    final p = sim.player;
    final open = sim.district.colliders.where((c) => c.enabled).length;
    if (open != _open) {
      _open = open;
      _way.rebuildObstacles();
      _think = 0;
    }
    _think -= dt;
    if (_think <= 0) {
      _think = .4;
      final (x, z) = _goal();
      _way.update(x, z);
    }

    var direction = p.forward;
    final eye = Vector3(p.x, p.y + 1.5, p.z);
    if (!calm) {
      Zombie? near;
      var best = 13.0;
      for (final z in sim.zombies) {
        if (!z.alive) continue;
        final d = math.sqrt(math.pow(z.x - p.x, 2) + math.pow(z.z - p.z, 2));
        if (d < best && sim.district.lineOfSight(p.x, p.z, z.x, z.z, y: p.y + 1.4)) {
          best = d;
          near = z;
        }
      }
      if (near != _target) {
        _target = near;
        _react = .35;
      }
      _react -= dt;
      if (near != null) {
        final aimed = (near.kind == ZombieKind.brute ? near.headCentre : Vector3(near.x, near.y + 1.15 * near.height, near.z)) - eye;
        aimed
          ..normalize()
          ..add(Vector3(_rng.nextDouble() - .5, _rng.nextDouble() - .5, _rng.nextDouble() - .5)..scale(error * 2));
        direction = aimed.normalized();
        input
          ..aim = best > 2.5
          ..fire = _react <= 0 && _rng.nextDouble() < .2;
      }
      if (p.health < 50) input.heal = true;
      if (near == null && p.rounds < 6) input.reload = true;
    }

    final here = sim.interaction;
    // It never hides: its games measure the fights.
    if (here != null && here.kind != InteractionKind.hide) {
      input.interact = true;
    } else {
      final (gx, gz) = _goal();
      final near = math.sqrt(math.pow(gx - p.x, 2) + math.pow(gz - p.z, 2));
      final way = near < 1.6 && near > .1 ? ((gx - p.x) / near, (gz - p.z) / near) : _way.direction(p.x, p.z);
      if (way case (final wx, final wz)) {
        if (_target == null || calm || p.rounds + p.reserve == 0) {
          input
            ..sprint = _target != null
            ..aim = false
            ..fire = false;
          p.yaw = math.atan2(wx, wz);
          direction = p.forward;
          input.moveY = 1;
        } else {
          // Keep going while shooting, step back when it gets close.
          final yaw = math.atan2(direction.x, direction.z);
          p.yaw = yaw;
          final back = math.sqrt(math.pow(_target!.x - p.x, 2) + math.pow(_target!.z - p.z, 2)) < 3.5;
          final s = math.sin(yaw), c = math.cos(yaw);
          input
            ..moveY = back ? -1 : wx * s + wz * c
            ..moveX = back ? 0 : -wx * c + wz * s;
        }
      }
    }
    return (eye, direction);
  }

  (double, double) _goal() {
    // Supplies on the way, when they are close and wanted.
    if (_detour case final l?) {
      if (l.taken) {
        _detour = null;
      } else if (sim.time < _until) {
        return (l.x, l.z);
      } else {
        _given.add(l);
        _detour = null;
      }
    }
    for (final l in sim.district.loot) {
      if (_given.contains(l) || l.kind.thrown != null || l.taken || (l.hidden && !l.discovered)) continue;
      final d = math.sqrt(math.pow(l.x - sim.player.x, 2) + math.pow(l.z - sim.player.z, 2));
      final path = _way.distanceAt(l.x, l.z);
      if (d < 9 && path >= 0 && !calm && (sim.player.reserve < 30 || l.kind == LootKind.medkit)) {
        _detour = l;
        _until = sim.time + 9;
        return (l.x, l.z);
      }
    }
    if (sim.civilians.any((c) => c.state == CivilianState.following) && !sim.civilians.any((c) => c.state == CivilianState.down)) return (sim.district.exit.x, sim.district.exit.z);
    final device = sim.district.devices.where(sim.usable).toList()
      ..sort((a, b) => (math.pow(a.x - sim.player.x, 2) + math.pow(a.z - sim.player.z, 2)).compareTo(math.pow(b.x - sim.player.x, 2) + math.pow(b.z - sim.player.z, 2)));
    if (!sim.exitOpen && device.isNotEmpty) return (device.first.frontX, device.first.frontZ);
    return sim.objective;
  }
}
