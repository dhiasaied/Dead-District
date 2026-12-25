import 'dart:math' as math;

import 'package:dead_district/sim/autopilot.dart';
import 'package:dead_district/sim/civilian.dart';
import 'package:dead_district/sim/district.dart';
import 'package:dead_district/sim/flow_field.dart';
import 'package:dead_district/sim/game_sim.dart';
import 'package:dead_district/sim/player.dart';
import 'package:dead_district/sim/zombie.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';


void main() {
  for (final id in LevelId.values) {
    group(id.name, () {
      test('everything can be reached once the gates are open', () {
        final d = District.of(id);
        for (final g in d.grilles) {
          g.collider.enabled = false;
        }
        final flow = FlowField(d)..update(d.start.x, d.start.z);
        bool free(double x, double z) => [
              for (final r in const [0.0, 1.2, 1.7])
                for (var a = 0; a < 8; a++) flow.distanceAt(x + math.sin(a * math.pi / 4) * r, z + math.cos(a * math.pi / 4) * r)
            ].any((e) => e >= 0);
        for (final (what, x, z) in [
          for (final p in d.devices) (p.kind.name, p.frontX, p.frontZ),
          for (final l in d.loot) ('loot', l.x, l.z),
          for (final c in d.crates) ('crate', c.x, c.z),
          for (final c in d.civilians) ('civilian', c.x, c.z),
          ('exit', d.exit.x, d.exit.z),
        ]) {
          expect(free(x, z), isTrue, reason: '$what at $x, $z');
        }
        for (final s in d.spawnPoints) {
          expect(flow.distanceAt(s.x, s.z), greaterThanOrEqualTo(0), reason: 'spawn at ${s.x}, ${s.z}');
        }
      });

      test('supplies, spawns and people are not inside walls', () {
        final d = District.of(id);
        for (final (what, x, z) in [for (final l in d.loot) ('loot', l.x, l.z), for (final s in d.spawnPoints) ('spawn', s.x, s.z), for (final c in d.civilians) ('civilian', c.x, c.z), ('start', d.start.x, d.start.z), ('exit', d.exit.x, d.exit.z)]) {
          final (nx, nz) = d.slide(x, z, .3);
          expect((nx - x).abs() + (nz - z).abs(), lessThan(.05), reason: '$what at $x, $z');
        }
        for (final c in d.crates) {
          expect(d.colliders.where((k) => !identical(k, c.collider) && k.contains(c.x, c.z, .4)), isEmpty, reason: 'crate at ${c.x}, ${c.z}');
        }
      });

      test('it can be finished', () {
        final sim = GameSim(level: id, maxZombies: 0)..zombies.clear();
        Bot(sim, calm: true).play();
        expect(sim.phase, GamePhase.won, reason: 'stuck at ${sim.player.x.toStringAsFixed(1)}, ${sim.player.z.toStringAsFixed(1)} after ${sim.time.round()} s, goal ${sim.goal}');
        expect(sim.time, lessThan(sim.rules.par), reason: 'the time star must be possible');
      });
    });
  }

  test('difficulty report', () {
    for (final id in LevelId.values) {
      final runs = [
        for (var i = 0; i < 12; i++) GameSim(level: id, seed: 40 + i, maxZombies: 10)
      ];
      for (var i = 0; i < runs.length; i++) {
        Bot(runs[i], seed: i).play();
      }
      double mean(num Function(GameSim s) f) => runs.map(f).reduce((a, b) => a + b) / runs.length;
      // ignore: avoid_print
      print('${id.name.padRight(9)} won ${runs.where((r) => r.phase == GamePhase.won).length}/12  time ${mean((r) => r.time).round()} s (par ${runs.first.rules.par.round()})  '
          'health ${mean((r) => r.player.health).round()}  kits ${mean((r) => r.player.medkits).toStringAsFixed(1)}  kills ${mean((r) => r.kills).round()}  shots ${mean((r) => r.shots).round()}  accuracy ${(mean((r) => r.hits / math.max(1, r.shots)) * 100).round()} %  '
          'reserve ${mean((r) => r.player.reserve).round()}  air ${mean((r) => r.contamination).toStringAsFixed(2)}  battery ${mean((r) => r.player.battery).round()}  lost at ${[for (final r in runs) if (r.phase != GamePhase.won) '${r.time.round()}s ${r.goal.goal.name} ${r.player.x.round()},${r.player.z.round()}']}');
    }
  });

  group('infected', () {
    Zombie put(GameSim sim, ZombieKind k, double x, double z) => Zombie(900, x, z, math.Random(1), k)..let(sim.zombies.add);

    test('a runner falls after two bullets, a brute takes many', () {
      for (final (kind, bullets) in const [(ZombieKind.runner, 2), (ZombieKind.walker, 3), (ZombieKind.brute, 9)]) {
        final sim = GameSim(maxZombies: 0)..zombies.clear();
        sim.player
          ..x = 0
          ..z = 30
          ..yaw = math.pi;
        final z = put(sim, kind, 0, 20);
        var n = 0;
        while (z.alive && n < 30) {
          sim.player
            ..cooldown = 0
            ..rounds = 5;
          z
            ..x = 0
            ..z = 20;
          final eye = Vector3(0, 1.42, 30), dir = (Vector3(0, .9, 20) - eye).normalized();
          sim.step(1 / 30, PlayerInput()..aim = true..fire = true, aimOrigin: eye, aimDirection: dir);
          n++;
        }
        expect(n, bullets, reason: kind.name);
      }
    });

    test('a runner is faster than a walking player, a brute slower than all', () {
      final rng = math.Random(3);
      for (var i = 0; i < 40; i++) {
        final r = Zombie(i, 0, 0, rng, ZombieKind.runner), b = Zombie(i, 0, 0, rng, ZombieKind.brute), w = Zombie(i, 0, 0, rng);
        expect(r.pace, inExclusiveRange(Player.walk, Player.run));
        expect(b.pace, lessThan(w.pace));
      }
    });
  });

  group('missions', () {
    test('the generator needs the three fuses', () {
      final sim = GameSim(level: LevelId.hospital, maxZombies: 0)..zombies.clear();
      final g = sim.district.devices.firstWhere((d) => d.kind == DeviceKind.generator);
      expect(sim.usable(g), isFalse);
      for (final d in sim.district.devices.where((d) => d.kind == DeviceKind.fuse)) {
        d.active = true;
      }
      expect(sim.usable(g), isTrue);
      expect(sim.exitOpen, isFalse);
    });

    test('the metro is closed by two gates', () {
      final d = District.of(LevelId.metro);
      final flow = FlowField(d)..update(d.start.x, d.start.z);
      expect(flow.distanceAt(d.exit.x, d.exit.z), -1);
      d.grilles[0].collider.enabled = false;
      flow
        ..rebuildObstacles()
        ..update(d.start.x, d.start.z);
      expect(flow.distanceAt(d.exit.x, d.exit.z), -1);
      expect(flow.distanceAt(d.devices[1].frontX, d.devices[1].frontZ), greaterThan(0));
    });

    test('a wounded survivor can be helped up, or lost', () {
      GameSim hurt() {
        final sim = GameSim(level: LevelId.market, maxZombies: 0)..zombies.clear();
        sim.civilians.first
          ..state = CivilianState.down
          ..x = sim.player.x
          ..z = sim.player.z - 1.4;
        return sim;
      }

      void run(GameSim s, double t, bool hold) {
        for (var i = 0; i < t * 30; i++) {
          s.step(1 / 30, PlayerInput()..interact = hold, aimOrigin: Vector3(0, 1, 0), aimDirection: Vector3(0, 0, 1));
        }
      }

      final a = hurt();
      run(a, 2.5, true);
      expect(a.civilians.first.state, CivilianState.following);
      final b = hurt();
      run(b, Civilian.patience + 1, false);
      expect(b.phase, GamePhase.lost);
    });

    test('the air of the plant turns deadly, and clears once the valves are shut', () {
      final sim = GameSim(level: LevelId.plant, maxZombies: 0)..zombies.clear();
      void run(double t) {
        for (var i = 0; i < t * 30; i++) {
          sim.step(1 / 30, PlayerInput(), aimOrigin: Vector3(0, 1, 0), aimDirection: Vector3(0, 0, 1));
        }
      }

      run(60);
      expect(sim.contamination, greaterThan(.55));
      for (final d in sim.district.devices) {
        d.active = true;
      }
      final before = sim.contamination;
      run(10);
      expect(sim.contamination, lessThan(before));
      final late = GameSim(level: LevelId.plant, maxZombies: 0)..zombies.clear();
      for (var i = 0; i < 260 * 30 && late.phase == GamePhase.playing; i++) {
        late.step(1 / 30, PlayerInput(), aimOrigin: Vector3(0, 1, 0), aimDirection: Vector3(0, 0, 1));
      }
      expect(late.phase, GamePhase.lost);
    });

    test('the flashlight runs down only in the metro', () {
      for (final id in LevelId.values) {
        final sim = GameSim(level: id, maxZombies: 0)..zombies.clear();
        for (var i = 0; i < 300; i++) {
          sim.step(1 / 30, PlayerInput(), aimOrigin: Vector3(0, 1, 0), aimDirection: Vector3(0, 0, 1));
        }
        expect(sim.player.battery < 100, id == LevelId.metro, reason: id.name);
      }
    });

    test('a victory stays a victory', () {
      final sim = GameSim(level: LevelId.quarter, seed: 2);
      Bot(sim).play();
      expect(sim.phase, GamePhase.won);
      final health = sim.player.health;
      for (var i = 0; i < 3600; i++) {
        sim.step(1 / 30, PlayerInput(), aimOrigin: Vector3(0, 1.5, 0), aimDirection: Vector3(0, 0, 1));
      }
      expect(sim.phase, GamePhase.won);
      expect(sim.player.health, greaterThanOrEqualTo(health));
    });

    test('stars reward success, time and accuracy', () {
      final sim = GameSim()
        ..phase = GamePhase.won
        ..time = 100
        ..shots = 10
        ..hits = 7;
      expect(sim.score.stars, 3);
      sim.hits = 2;
      expect(sim.score.stars, 2);
      sim.time = 9999;
      expect(sim.score.stars, 1);
      sim.phase = GamePhase.lost;
      expect(sim.score.stars, 0);
    });
  });
}

extension<T> on T {
  void let(void Function(T) f) => f(this);
}
