import 'dart:math' as math;

import 'package:dead_district/sim/district.dart';
import 'package:dead_district/sim/echo.dart';
import 'package:dead_district/sim/events.dart';
import 'package:dead_district/sim/flow_field.dart';
import 'package:dead_district/sim/game_sim.dart';
import 'package:dead_district/sim/player.dart';
import 'package:dead_district/sim/stealth.dart';
import 'package:dead_district/sim/zombie.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';

const dt = 1 / 30;

/// Plays [seconds] and returns everything that happened.
List<GameEvent> run(GameSim sim, double seconds, [void Function(PlayerInput i)? hold]) {
  final all = <GameEvent>[];
  for (var t = 0.0; t < seconds; t += dt) {
    final input = PlayerInput();
    hold?.call(input);
    sim.step(dt, input, aimOrigin: Vector3(sim.player.x, 1.5, sim.player.z), aimDirection: sim.player.forward);
    all.addAll(sim.events);
    sim.events.clear();
  }
  return all;
}

/// One request, as a key press.
List<GameEvent> tap(GameSim sim, void Function(PlayerInput i) press) => run(sim, dt * .5, press);

GameSim quiet([LevelId level = LevelId.quarter]) => GameSim(level: level, maxZombies: 0)..zombies.clear();

Zombie place(GameSim sim, double x, double z, {double yaw = 0, ZombieKind kind = ZombieKind.walker}) {
  final zombie = Zombie(900 + sim.zombies.length, x, z, math.Random(1), kind)..yaw = yaw
    // Between two strolls, so it stands still.
    ..timer = 3;
  sim.zombies.add(zombie);
  return zombie;
}

/// Free ground ahead of the start of the first level, seen by both sides.
({double x, double z, double yaw}) lane(GameSim sim, double length) {
  final d = sim.district;
  for (var x = -30.0; x <= 30; x += 1) {
    for (var z = -30.0; z <= 30; z += 1) {
      for (var a = 0; a < 4; a++) {
        final yaw = a * math.pi / 2, dx = math.sin(yaw), dz = math.cos(yaw);
        var free = true;
        for (var r = -2.0; r <= length && free; r += .5) {
          final (sx, sz) = d.slide(x + dx * r, z + dz * r, .9);
          free = (sx - x - dx * r).abs() + (sz - z - dz * r).abs() < .01;
        }
        if (free && !d.hidingSpots.any((s) => s.within(x, z))) return (x: x, z: z, yaw: yaw);
      }
    }
  }
  throw StateError('no free lane of $length m');
}

/// Player at one end of a free lane, looking along it.
({double dx, double dz}) stand(GameSim sim, double length) {
  final l = lane(sim, length);
  // Nothing else for the dog to smell.
  sim.district.loot.clear();
  sim.player
    ..x = l.x
    ..z = l.z
    ..yaw = l.yaw
    ..bodyYaw = l.yaw
    ..lightOn = false;
  sim.echo
    ..x = l.x
    ..z = l.z;
  return (dx: math.sin(l.yaw), dz: math.cos(l.yaw));
}

void main() {
  group('stealth', () {
    test('steps are heard, crouched steps are not', () {
      for (final crouched in const [false, true]) {
        final sim = quiet(), w = stand(sim, 12);
        // Behind the player, looking away.
        final z = place(sim, sim.player.x - w.dx * 2.6, sim.player.z - w.dz * 2.6, yaw: sim.player.yaw + math.pi);
        run(sim, 1.2, (i) {
          i.crouch = crouched;
          i.moveY = .8;
        });
        expect(z.state == ZombieState.wander, crouched, reason: 'crouched: $crouched, state ${z.state}');
      }
    });

    test('crouching halves how far the player is seen', () {
      for (final crouched in const [false, true]) {
        final sim = quiet(), w = stand(sim, 12);
        final z = place(sim, sim.player.x + w.dx * 10, sim.player.z + w.dz * 10, yaw: sim.player.yaw + math.pi);
        run(sim, .3, (i) => i.crouch = crouched);
        expect(z.state == ZombieState.chase, !crouched, reason: 'crouched: $crouched, state ${z.state}');
      }
    });

    test('every level has places to hide that can be reached', () {
      for (final id in LevelId.values) {
        final d = District.of(id);
        for (final g in d.grilles) {
          g.collider.enabled = false;
        }
        final flow = FlowField(d)..update(d.start.x, d.start.z);
        var reachable = 0;
        for (final s in d.hidingSpots) {
          var ok = false;
          for (var x = -5.0; x <= 5 && !ok; x += .5) {
            for (var z = -5.0; z <= 5 && !ok; z += .5) {
              ok = s.within(s.x + x, s.z + z) && flow.distanceAt(s.x + x, s.z + z) >= 0;
            }
          }
          if (ok) reachable++;
        }
        expect(reachable, greaterThanOrEqualTo(3), reason: '$id has $reachable of ${d.hidingSpots.length}');
      }
    });

    void besideSpot(GameSim sim) {
      final s = sim.district.hidingSpots.firstWhere((s) => s.kind == HidingKind.car);
      for (var r = 1.0; r < 4; r += .1) {
        for (var a = 0; a < 16; a++) {
          final x = s.x + math.sin(a * math.pi / 8) * r, z = s.z + math.cos(a * math.pi / 8) * r;
          final (sx, sz) = sim.district.slide(x, z, Player.radius);
          if ((sx - x).abs() + (sz - z).abs() > .01) continue;
          sim.player
            ..x = x
            ..z = z;
          if (sim.interaction?.kind == InteractionKind.hide) return;
        }
      }
      fail('no way to stand beside the car');
    }

    test('hidden, the player is lost from sight and safe', () {
      final sim = quiet();
      besideSpot(sim);
      final z = place(sim, sim.player.x + 12, sim.player.z, kind: ZombieKind.walker);
      final events = tap(sim, (i) => i.interact = true);
      expect(events.whereType<CueEvent>().any((e) => e.cue == Cue.hide), isTrue);
      expect(sim.player.hiding, isNotNull);
      z
        ..x = sim.player.x + .9
        ..z = sim.player.z;
      run(sim, 4);
      expect(sim.player.health, 100);
      expect(sim.player.hiding, isNotNull);
      // Holding the button does not open the door again; a new press does.
      tap(sim, (i) => i.interact = true);
      expect(sim.player.hiding, isNull);
    });

    test('whoever saw the player hide drags them out', () {
      final sim = quiet();
      besideSpot(sim);
      final z = place(sim, sim.player.x, sim.player.z);
      final (zx, zz) = sim.district.slide(sim.player.x + .9, sim.player.z + .3, z.kind.radius);
      z
        ..x = zx
        ..z = zz
        ..memory = 6
        ..enter(ZombieState.chase);
      tap(sim, (i) => i.interact = true);
      expect(z.sawHide, isTrue);
      final events = run(sim, 4);
      expect(events.whereType<CueEvent>().any((e) => e.cue == Cue.draggedOut), isTrue);
      expect(sim.player.hiding, isNull);
      expect(sim.player.health, lessThan(100));
    });

    test('hiding too often teaches the horde to look inside', () {
      final sim = quiet();
      expect(sim.searchChance, 0);
      sim.hides = 2;
      expect(sim.searchChance, 0);
      sim.hides = 4;
      expect(sim.searchChance, greaterThan(.3));
      sim.hides = 50;
      expect(sim.searchChance, lessThan(1));
    });

    test('nobody can stay hidden for ever', () {
      final sim = quiet();
      besideSpot(sim);
      final (x, z) = sim.district.slide(sim.player.x + 5, sim.player.z, .4);
      place(sim, x, z);
      tap(sim, (i) => i.interact = true);
      final events = run(sim, 120);
      expect(events.whereType<CueEvent>().any((e) => e.cue == Cue.draggedOut), isTrue);
    });
  });

  group('throwing', () {
    test('a bottle turns a distant hunter away, a flare is seen, not heard', () {
      for (final kind in ThrowKind.values) {
        final sim = quiet(), w = stand(sim, 20);
        sim.player
          ..item = kind
          ..items[kind] = 1;
        final z = place(sim, sim.player.x + w.dx * 17, sim.player.z + w.dz * 17, yaw: sim.player.yaw + math.pi);
        tap(sim, (i) => i.throwItem = true);
        expect(sim.player.items[kind], 0);
        final events = run(sim, 3);
        expect(events.whereType<Landed>().single.kind, kind);
        expect(z.distracted, greaterThan(0), reason: '$kind, state ${z.state}');
        if (kind != ThrowKind.bottle) expect(sim.thrown, isNotEmpty);
        run(sim, 20);
        expect(sim.thrown, isEmpty);
      }
    });

    test('nothing is thrown with empty hands, and the next kind is selected', () {
      final sim = quiet();
      for (var i = 0; i < 3; i++) {
        tap(sim, (i) => i.throwItem = true);
        run(sim, .8);
      }
      expect(sim.player.items.values.every((n) => n == 0), isTrue);
      final before = sim.thrown.length;
      final events = tap(sim, (i) => i.throwItem = true);
      expect(events.whereType<CueEvent>().where((e) => e.cue == Cue.throwItem), isEmpty);
      expect(sim.thrown.length, lessThanOrEqualTo(before));
    });

    test('bottles, radios and flares lie in every level', () {
      for (final id in LevelId.values) {
        final kinds = {for (final l in GameSim(level: id, maxZombies: 0).district.loot) ?l.kind.thrown};
        expect(kinds, ThrowKind.values.toSet(), reason: '$id');
      }
    });
  });

  group('dodge', () {
    test('moves fast, costs stamina and cannot be repeated at once', () {
      final sim = quiet();
      stand(sim, 8);
      final x = sim.player.x, z = sim.player.z;
      tap(sim, (i) {
        i.dodge = true;
        i.moveY = 1;
      });
      final spent = sim.player.stamina;
      expect(spent, lessThan(Player.maxStamina - 15));
      run(sim, .5);
      final far = math.sqrt(math.pow(sim.player.x - x, 2) + math.pow(sim.player.z - z, 2));
      expect(far, inInclusiveRange(2.2, 3.6));
      expect(sim.slow, 0);
      tap(sim, (i) => i.dodge = true);
      expect(sim.player.dodging, 0);
    });

    test('at the last moment it avoids the blow and slows the world', () {
      final sim = quiet(), w = stand(sim, 8);
      final z = place(sim, sim.player.x + w.dx * 1.0, sim.player.z + w.dz * 1.0, yaw: sim.player.yaw + math.pi)
        ..memory = 6
        ..enter(ZombieState.attack);
      while (z.timer < z.kind.windUp - .12) {
        run(sim, dt * .5);
      }
      final events = tap(sim, (i) => i.dodge = true);
      expect(events.whereType<CueEvent>().any((e) => e.cue == Cue.perfectDodge), isTrue);
      expect(sim.slow, greaterThan(2));
      final before = z.timer;
      run(sim, .3);
      expect(z.timer - before, lessThan(.15));
      expect(sim.player.health, 100);
    });
  });

  group('Echo', () {
    test('follows the player through a whole street', () {
      final sim = quiet();
      stand(sim, 18);
      run(sim, 6, (i) => i.moveY = 1);
      final gap = math.sqrt(math.pow(sim.echo.x - sim.player.x, 2) + math.pow(sim.echo.z - sim.player.z, 2));
      expect(gap, lessThan(4));
    });

    test('warns of an infected coming from behind', () {
      final sim = quiet(), w = stand(sim, 12);
      sim.echo.calm = 0;
      final z = place(sim, sim.player.x - w.dx * 1.9, sim.player.z - w.dz * 1.9, yaw: sim.player.yaw)..memory = 6;
      z.enter(ZombieState.chase);
      final growl = run(sim, .3).whereType<EchoEvent>().where((e) => e.cue == EchoCue.growl);
      expect(growl, hasLength(1));
      expect(growl.single.angle.abs(), greaterThan(2.4));
      expect(z.marked, greaterThan(0));
    });

    test('barks on command, draws the infected, then rests', () {
      final sim = quiet(), w = stand(sim, 20);
      final z = place(sim, sim.player.x + w.dx * 18, sim.player.z + w.dz * 18, yaw: sim.player.yaw);
      tap(sim, (i) => i.bark = true);
      final events = run(sim, 4);
      expect(events.whereType<EchoEvent>().where((e) => e.cue == EchoCue.bark), isNotEmpty);
      expect(z.state, ZombieState.investigate);
      expect(tap(sim, (i) => i.bark = true).whereType<CueEvent>().any((e) => e.cue == Cue.echoTired), isTrue);
      expect(sim.echo.tired, lessThan(Echo.rest));
    });

    test('digs up a hidden supply', () {
      final sim = quiet(), w = stand(sim, 10);
      final l = Loot(LootKind.ammo, sim.player.x + w.dx * 6, sim.player.z + w.dz * 6, hidden: true);
      sim.district.loot.add(l);
      final events = run(sim, 8);
      expect(l.discovered, isTrue);
      expect(events.whereType<EchoEvent>().any((e) => e.cue == EchoCue.scent), isTrue);
    });
  });

  group('new infected', () {
    test('the Screamer calls everyone, unless stopped first', () {
      for (final stopped in const [false, true]) {
        final sim = quiet(), w = stand(sim, 12);
        final s = place(sim, sim.player.x + w.dx * 8, sim.player.z + w.dz * 8, yaw: sim.player.yaw + math.pi, kind: ZombieKind.screamer);
        final far = place(sim, -sim.player.x, -sim.player.z);
        if (stopped) {
          run(sim, .5);
          s
            ..health = 0
            ..enter(ZombieState.dead);
        }
        final events = run(sim, 2);
        expect(events.whereType<ZombieEvent>().any((e) => e.cue == ZombieCue.scream), !stopped);
        expect(far.state == ZombieState.wander, stopped);
      }
    });

    test('the Blind One ignores a still player and hunts a noisy one', () {
      final sim = quiet(), w = stand(sim, 12);
      final z = place(sim, sim.player.x + w.dx * 4, sim.player.z + w.dz * 4, yaw: sim.player.yaw + math.pi, kind: ZombieKind.blind);
      run(sim, 1, (i) => i.crouch = true);
      expect(z.state, ZombieState.wander);
      run(sim, 1, (i) => i.moveY = -.8);
      expect(z.state, anyOf(ZombieState.chase, ZombieState.attack));
    });

    test('the Stalker runs from the flashlight', () {
      final sim = quiet(), w = stand(sim, 14);
      final z = place(sim, sim.player.x + w.dx * 7, sim.player.z + w.dz * 7, yaw: sim.player.yaw + math.pi, kind: ZombieKind.stalker);
      double gap() => math.sqrt(math.pow(z.x - sim.player.x, 2) + math.pow(z.z - sim.player.z, 2));
      run(sim, .8);
      expect(z.state, ZombieState.chase);
      final near = gap();
      expect(near, lessThan(7));
      sim.player.lightOn = true;
      run(sim, 1);
      expect(z.state, ZombieState.flee);
      expect(gap(), greaterThan(near));
    });
  });
}
