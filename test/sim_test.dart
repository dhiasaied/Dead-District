import 'dart:math' as math;

import 'package:dead_district/sim/camera_rig.dart';
import 'package:dead_district/sim/colliders.dart';
import 'package:dead_district/sim/district.dart';
import 'package:dead_district/sim/events.dart';
import 'package:dead_district/sim/flow_field.dart';
import 'package:dead_district/sim/game_sim.dart';
import 'package:dead_district/sim/levels/quarter.dart';
import 'package:dead_district/sim/player.dart';
import 'package:dead_district/sim/zombie.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';

const dt = 1 / 30;

void run(GameSim sim, double seconds, [void Function(PlayerInput i)? hold]) {
  for (var t = 0.0; t < seconds; t += dt) {
    final input = PlayerInput();
    hold?.call(input);
    sim.step(dt, input, aimOrigin: Vector3(sim.player.x, 1.5, sim.player.z), aimDirection: sim.player.forward);
  }
}

/// A game without infected, for rules that do not involve them.
GameSim quiet() => GameSim(maxZombies: 0)..zombies.clear();

Zombie place(GameSim sim, double x, double z, {double yaw = 0}) {
  final zombie = Zombie(900 + sim.zombies.length, x, z, math.Random(1))..yaw = yaw;
  sim.zombies.add(zombie);
  return zombie;
}

void put(GameSim sim, double x, double z, double yaw) => sim.player
  ..x = x
  ..z = z
  ..yaw = yaw
  ..bodyYaw = yaw;

void main() {
  group('district', () {
    test('every goal, spawn and supply can be walked to from the start', () {
      final d = District.of(LevelId.quarter);
      final flow = FlowField(d)..update(d.start.x, d.start.z);
      void reachable(String what, double x, double z) {
        // The object itself is solid, so look for a free cell around it.
        final ok = [
          for (final r in const [0.0, 1.6, 2.2])
            for (var a = 0; a < 8; a++) flow.direction(x + math.sin(a * math.pi / 4) * r, z + math.cos(a * math.pi / 4) * r)
        ].any((e) => e != null);
        expect(ok, isTrue, reason: '$what at $x, $z');
      }

      for (final p in d.devices) {
        reachable('purifier', p.x, p.z);
      }
      for (final l in d.loot) {
        reachable('loot', l.x, l.z);
      }
      for (final c in d.crates) {
        reachable('crate', c.x, c.z);
      }
      for (final s in d.spawnPoints) {
        reachable('spawn', s.x, s.z);
      }
      reachable('gate', Quarter.gate.x + 1, Quarter.gate.z);
    });

    test('supplies and spawns are not inside walls', () {
      final d = District.of(LevelId.quarter);
      for (final (x, z) in [for (final l in d.loot) (l.x, l.z), for (final s in d.spawnPoints) (s.x, s.z), (d.start.x, d.start.z)]) {
        final (nx, nz) = d.slide(x, z, .3);
        expect((nx - x).abs() + (nz - z).abs(), lessThan(.05), reason: 'at $x, $z');
      }
    });

    test('nobody walks through a wall', () {
      final sim = quiet();
      put(sim, -9, -15, -math.pi / 2);
      run(sim, 4, (i) => i.moveY = 1);
      expect(sim.player.x, greaterThanOrEqualTo(-10 + Player.radius - .01));
    });
  });

  group('player', () {
    test('forward and right follow the view', () {
      final sim = quiet();
      put(sim, 0, 25, math.pi);
      run(sim, 1, (i) => i.moveY = 1);
      expect(sim.player.z, lessThan(23.5));
      final x = sim.player.x;
      run(sim, 1, (i) => i.moveX = 1);
      // Facing north, right is east.
      expect(sim.player.x, greaterThan(x + 1));
    });

    /// Angle between two headings, 0..pi.
    double apart(double a, double b) => ((a - b + math.pi) % (2 * math.pi) - math.pi).abs();

    test('the body turns to the side it walks to, and the view stays', () {
      for (final (side, east) in const [(1.0, 1.0), (-1.0, -1.0)]) {
        final sim = quiet();
        put(sim, 0, 25, math.pi);
        run(sim, .6, (i) => i.moveX = side);
        expect(sim.player.x * east, greaterThan(.8), reason: 'moves to its $side side');
        expect(apart(sim.player.bodyYaw, east * math.pi / 2), lessThan(.15));
        expect(sim.player.yaw, math.pi);
      }
    });

    test('left, right and back are as fast as forward, walking or sprinting', () {
      double pace(double x, double y, {bool sprint = false}) {
        final sim = quiet();
        put(sim, 0, 20, math.pi);
        run(sim, .8, (i) => i..moveX = x..moveY = y..sprint = sprint);
        return sim.player.speed;
      }

      for (final sprint in const [false, true]) {
        final ahead = pace(0, 1, sprint: sprint);
        expect(ahead, closeTo(sprint ? Player.run : Player.walk, .1));
        for (final (x, y) in const [(1.0, 0.0), (-1.0, 0.0), (0.0, -1.0), (.7, .7), (-.7, -.7)]) {
          expect(pace(x, y, sprint: sprint), closeTo(ahead, .12), reason: '$x, $y');
        }
      }
    });

    test('aiming keeps the body on the target while stepping aside', () {
      final sim = quiet();
      put(sim, 0, 25, math.pi);
      run(sim, .8, (i) => i..moveX = 1..aim = true);
      expect(sim.player.x, greaterThan(.6));
      expect(apart(sim.player.bodyYaw, math.pi), lessThan(.05));
    });

    test('a stop takes less than half a step, and a rest turns the body back', () {
      final sim = quiet();
      put(sim, 0, 25, math.pi);
      run(sim, .8, (i) => i.moveX = 1);
      final x = sim.player.x;
      run(sim, .5);
      expect(sim.player.speed, 0);
      expect(sim.player.x - x, lessThan(.3));
      expect(apart(sim.player.bodyYaw, math.pi), greaterThan(1.2));
      run(sim, 2.5);
      expect(apart(sim.player.bodyYaw, math.pi), lessThan(.1));
    });

    test('nobody runs on the spot against a wall', () {
      final sim = quiet();
      put(sim, -7, 20, math.pi);
      run(sim, 4, (i) => i.moveX = -1);
      final x = sim.player.x;
      run(sim, .5, (i) => i.moveX = -1);
      expect(sim.player.x, closeTo(x, .02));
      expect(sim.player.speed, lessThan(1.2));
    });

    test('sprinting empties the stamina, then forces a rest', () {
      final sim = quiet();
      put(sim, 0, 36, math.pi);
      run(sim, 3, (i) => i..moveY = 1..sprint = true);
      expect(sim.player.sprinting, isTrue);
      expect(sim.player.stamina, lessThan(60));
      sim.player.stamina = .2;
      run(sim, .2, (i) => i..moveY = 1..sprint = true);
      expect(sim.player.exhausted, isTrue);
      expect(sim.player.sprinting, isFalse);
    });

    test('the magazine empties, reloads itself and spends the reserve', () {
      final sim = quiet();
      put(sim, 0, 25, 0);
      run(sim, 3.2, (i) => i.fire = true);
      expect(sim.shots, Sidearm.magazine);
      run(sim, 2);
      expect(sim.player.rounds, Sidearm.magazine);
      expect(sim.player.reserve, 24 - Sidearm.magazine);
    });

    test('first aid heals and is used up', () {
      final sim = quiet()..player.health = 30;
      run(sim, 2, (i) => i.heal = true);
      expect(sim.player.health, closeTo(75, .5));
      expect(sim.player.medkits, 0);
    });
  });

  group('combat', () {
    test('body shots stagger, a head shot stops an infected at once', () {
      final sim = quiet();
      put(sim, 0, 30, math.pi);
      final z = place(sim, 0, 22);
      sim.player.aiming = true;
      final target = Vector3(0, 1.0, 22), eye = Vector3(0, 1.42, 30);
      sim.step(dt, PlayerInput()..aim = true..fire = true, aimOrigin: eye, aimDirection: (target - eye).normalized());
      expect(z.state, ZombieState.stagger);
      expect(z.health, 100 - Sidearm.bodyDamage);
      sim.player.cooldown = 0;
      final head = z.headCentre;
      sim.step(dt, PlayerInput()..aim = true..fire = true, aimOrigin: eye, aimDirection: (head - eye).normalized());
      expect(z.alive, isFalse);
      expect(sim.kills, 1);
    });

    test('walls stop bullets', () {
      final sim = quiet();
      put(sim, -8.5, -15, -math.pi / 2);
      final z = place(sim, -28, -15);
      run(sim, .1, (i) => i..aim = true..fire = true);
      expect(z.health, 100);
      expect(sim.hits, 0);
    });

    test('an infected sees, hunts, hits, and can be escaped only by distance', () {
      final sim = quiet();
      put(sim, 0, 30, math.pi);
      final z = place(sim, 0, 22);
      run(sim, .2);
      expect(z.state, ZombieState.chase);
      run(sim, 8);
      expect(sim.player.health, lessThan(100));
    });

    test('a shot behind a building calls the infected over', () {
      final sim = quiet();
      put(sim, 0, 20, 0);
      final z = place(sim, 12, 33.5, yaw: 0);
      expect(z.state, ZombieState.wander);
      run(sim, .1, (i) => i.fire = true);
      expect(z.state, ZombieState.investigate);
    });

    test('being overrun loses the game', () {
      final sim = quiet();
      put(sim, 0, 30, math.pi);
      for (var i = 0; i < 6; i++) {
        place(sim, i - 3.0, 27);
      }
      run(sim, 40);
      expect(sim.phase, GamePhase.lost);
    });

    test('crates break and spill what they hold', () {
      final sim = quiet();
      final c = sim.district.crates[4], before = sim.district.loot.length;
      put(sim, c.x, c.z + 4, math.pi);
      final eye = Vector3(c.x, 1.42, c.z + 4), dir = (Vector3(c.x, .5, c.z) - eye).normalized();
      final seen = <GameEvent>[];
      for (var i = 0; i < 20; i++) {
        sim.step(dt, PlayerInput()..aim = true..fire = true, aimOrigin: eye, aimDirection: dir);
        seen.addAll(sim.events);
        sim.events.clear();
      }
      expect(c.broken, isTrue);
      expect(c.collider.enabled, isFalse);
      expect(seen.whereType<CrateBroken>().length, 1);
      expect(sim.district.loot.length, before + 1);
    });
  });

  group('mission', () {
    test('three purifiers clean the air, open the gate and lead to the end', () {
      final sim = quiet();
      final start = sim.contamination;
      expect(sim.interaction, isNull);
      for (final p in sim.district.devices) {
        put(sim, p.x + math.sin(p.yaw) * 1.4, p.z + math.cos(p.yaw) * 1.4, p.yaw + math.pi);
        run(sim, .2);
        expect(sim.interaction?.device, p);
        run(sim, 4, (i) => i.interact = true);
        expect(p.active, isTrue);
      }
      expect(sim.contamination, lessThan(start));
      expect(sim.exitOpen, isTrue);
      put(sim, Quarter.gate.x + 1.2, Quarter.gate.z, -math.pi / 2);
      run(sim, .2, (i) => i.interact = true);
      expect(sim.phase, GamePhase.won);
    });

    test('letting go early loses the progress', () {
      final sim = quiet();
      final p = sim.district.devices.first;
      put(sim, p.x + math.sin(p.yaw) * 1.4, p.z + math.cos(p.yaw) * 1.4, 0);
      run(sim, 1.5, (i) => i.interact = true);
      expect(p.progress, greaterThan(.3));
      run(sim, 3);
      expect(p.progress, 0);
      expect(p.active, isFalse);
    });

    test('hidden supplies need the infection vision', () {
      final sim = quiet();
      final l = sim.district.loot.firstWhere((l) => l.hidden);
      put(sim, l.x, l.z, 0);
      run(sim, .5);
      expect(l.taken, isFalse);
      sim.step(dt, PlayerInput()..toggleVision = true, aimOrigin: Vector3(0, 1, 0), aimDirection: Vector3(0, 0, 1));
      run(sim, .2);
      expect(l.taken, isTrue);
    });

    test('contamination rises, and full contamination hurts', () {
      final sim = quiet()..contamination = .9;
      run(sim, 5);
      expect(sim.contamination, greaterThan(.9));
      expect(sim.player.health, lessThan(95));
    });

    test('the menu backdrop is harmless', () {
      final sim = GameSim(phase: GamePhase.attract);
      put(sim, 0, 30, 0);
      place(sim, 0, 29);
      run(sim, 20);
      expect(sim.player.health, 100);
      expect(sim.phase, GamePhase.attract);
    });
  });

  test('the horde grows with the danger and never passes the limit', () {
    final sim = GameSim(seed: 3, maxZombies: 9)..contamination = .8;
    put(sim, 0, 36, math.pi);
    for (var i = 0; i < 90; i++) {
      sim.player.health = 100;
      run(sim, 1);
      expect(sim.aliveZombies, lessThanOrEqualTo(9));
    }
    expect(sim.aliveZombies, greaterThan(5));
  });

  test('infected find their way around buildings', () {
    final sim = quiet();
    put(sim, -8.5, -2, 0);
    final z = place(sim, -28, -28)
      ..state = ZombieState.chase
      ..memory = 60;
    for (var i = 0; i < 45 && math.sqrt(math.pow(z.x - sim.player.x, 2) + math.pow(z.z - sim.player.z, 2)) > 2; i++) {
      z.memory = 60;
      sim.player.health = 100;
      run(sim, 1);
    }
    expect(math.sqrt(math.pow(z.x - sim.player.x, 2) + math.pow(z.z - sim.player.z, 2)), lessThan(2.2));
  });

  test('the camera never sits inside a wall', () {
    final d = District.of(LevelId.quarter), p = Player(0, 0, 0);
    final rng = math.Random(8);
    final boxes = d.colliders.whereType<BoxCollider>().where((b) => b.height > 3).toList();
    for (var i = 0; i < 400; i++) {
      final (x, z) = d.slide(rng.nextDouble() * 74 - 37, rng.nextDouble() * 74 - 37, Player.radius);
      if (boxes.any((b) => x > b.minX && x < b.maxX && z > b.minZ && z < b.maxZ)) continue;
      p
        ..x = x
        ..z = z
        ..yaw = rng.nextDouble() * 6.28
        ..pitch = rng.nextDouble() - .5;
      final rig = CameraRig();
      for (var k = 0; k < 40; k++) {
        rig.update(dt, p, d);
      }
      final c = rig.position;
      expect(boxes.any((b) => c.x > b.minX && c.x < b.maxX && c.z > b.minZ && c.z < b.maxZ && c.y < b.height), isFalse, reason: 'player $x,$z yaw ${p.yaw} camera $c');
    }
  });
}
