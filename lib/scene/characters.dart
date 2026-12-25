import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import '../sim/civilian.dart';
import '../sim/echo.dart';
import '../sim/player.dart';
import '../sim/zombie.dart';
import 'rig.dart';

double _ease(double t) => t <= 0 ? 0.0 : (t >= 1 ? 1.0 : t * t * (3 - 2 * t));

/// The survivor's body, sidearm and torch.
class SurvivorView {
  SurvivorView(Node model, Node pistol, {required bool torchShadows}) : _rig = Rig(model) {
    root.add(model);
    // The grip sits in the right palm: muzzle along the fingers, sights
    // towards the thumb.
    final arm = Vector3(-Rig.armDirection.x, Rig.armDirection.y, Rig.armDirection.z);
    final hold = Node(name: 'pistol')
      ..add(pistol)
      ..rotation = alignFrames(Vector3(0, 0, 1), Vector3(0, 1, 0), arm, Vector3(0, 0, 1))
      ..position = arm * .072 + Vector3(0, 0, -.004);
    hold.add(muzzle..position = Vector3(0, .074, .17));
    _rig.joints['hand.R']!.add(hold);
    torch = SpotLight(
      color: Vector3(1, .93, .80), intensity: 0, range: 34, falloffExponent: 1.15, innerConeAngle: .10, outerConeAngle: .50, //
      direction: Vector3(0, 0, -1), castsShadow: torchShadows, shadowMapResolution: 1024, shadowNear: .25,
    );
    torchNode.addComponent(SpotLightComponent(torch));
    _bounceNode.addComponent(PointLightComponent(_bounce));
  }

  final Node root = Node(name: 'survivor');
  final Node muzzle = Node(name: 'muzzle');

  /// Lives in world space, next to the camera line, to light what is seen.
  final Node torchNode = Node(name: 'torch');
  late final SpotLight torch;
  final PointLight _bounce = PointLight(color: Vector3(.86, .93, 1), intensity: 0, range: 3.2);
  final Node _bounceNode = Node(name: 'bounce');
  Node get bounceNode => _bounceNode;
  final Rig _rig;
  double _reach = 12, _aim = 0, _reload = 0, _clock = 0, _heal = 0, _down = 0, _low = 0, _dash = 0;
  double _phase = 0, _stride = 0, _hip = 0, _bank = 0, _gaze = 0, _pace = 0, _push = 0;

  void stand() => _down = _aim = _heal = _low = _dash = _bank = _push = 0;

  void update(double dt, Player p, {required bool firstPerson}) {
    _clock += dt;
    double follow(double v, double target, double rate) => v + (target - v) * (1 - math.exp(-dt * rate));
    final armed = p.aiming || p.sinceShot < 1.4 || p.reloading > 0 || firstPerson;
    _aim = follow(_aim, armed && p.healing <= 0 ? 1 : 0, 12);
    _heal = follow(_heal, p.healing > 0 ? 1 : 0, 10);
    _reload = p.reloading > 0 ? 1 - p.reloading / Sidearm.reloadTime : 0;
    _down = p.alive ? 0 : math.min(1.0, _down + dt * 1.1);
    _low = follow(_low, p.crouching && p.alive ? 1 : 0, 11);
    _dash = follow(_dash, p.dodging > 0 ? 1 : 0, 22);
    final sink = _low * .34 + _dash * .20;

    root
      ..position = Vector3(p.x, p.y, p.z)
      ..rotation = turnY(p.bodyYaw);

    final gait = math.min(1.0, p.speed / Player.walk), run = ((p.speed - Player.walk) / (Player.run - Player.walk)).clamp(0.0, 1.0);
    // Which way the feet go, seen from the body. Stepping back, the cycle
    // runs backwards instead of the legs crossing.
    var heading = p.speed > .15 ? _wrap(math.atan2(p.vx, p.vz) - p.bodyYaw) : 0.0;
    final back = heading.abs() > 1.75;
    if (back) heading = _wrap(heading + math.pi);
    final walked = p.stride - _stride;
    _stride = p.stride;
    // Counted step by step: a change of pace must not spin the legs.
    if (walked > 0 && walked < 1) _phase += walked * (3.9 - run * 1.05 + _low * .9) * (back ? -1 : 1);
    final phase = _phase;
    // The hips turn towards the way of the feet, the chest stays on its aim.
    _hip = follow(_hip, heading * .72 * gait, 10);
    // Leaning into a curve, forward into a start and back into a stop.
    _bank = follow(_bank, (-p.turnRate * .035 * gait).clamp(-.22, .22).toDouble(), 8);
    _push = follow(_push, ((p.speed - _pace) / math.max(dt, 1e-3) * .012).clamp(-.14, .14).toDouble(), 9);
    _pace = p.speed;
    // The eyes stay on what the player looks at, as far as a neck allows.
    final view = _wrap(p.yaw - p.bodyYaw);
    _gaze = follow(_gaze, view.abs() < 2.0 && p.alive ? view.clamp(-1.25, 1.25).toDouble() : 0, 7);
    final breathe = math.sin(_clock * 1.7) * .012;
    final down = _ease(_down);
    final pitch = p.pitch * _aim;
    final lean = .04 + run * .24 + _low * .34 + _push;
    final hips = turnZ(_bank) * turnY(math.sin(phase) * .07 * gait + _hip) * turnZ(math.cos(phase) * .03 * gait) * turnX(lean * .4 - down * 1.5) * _dodgeLean(p);
    final spine = turnX(lean * .5 + breathe - pitch * .25 + _aim * .05) * turnY(-math.sin(phase) * .05 * gait - _hip * .5 + _gaze * .10);
    // Blade the shoulders a little when aiming.
    final chest = turnX(breathe - pitch * .35 + _heal * .12) * turnY(-math.sin(phase) * .06 * gait * (1 - _aim) - _hip * .5 + _gaze * .18);
    _rig.torso(
      shift: Vector3(math.cos(phase) * .012 * gait, -.022 - .03 * gait * math.cos(phase * 2).abs() - run * .04 - down * .82 - sink, 0),
      hips: hips, spine: spine, chest: chest,
      neck: turnY(_gaze * .30) * turnX(-lean * .4 - pitch * .2), head: turnY(_gaze * .38) * turnX(-lean * .45 - pitch * .2 + _heal * .3 + _reload * .12),
    );
    _rig.legs(phase, .42 * gait + run * .34, heading: heading, facing: _hip, lift: 1 + run * .5, crouch: _aim * .12 * (1 - _low) + down * .9 + _low * 1.62 + _dash * 1.1, spread: .035 + _aim * .03 + _low * .05);

    // Right hand: hanging, or up on the line of sight.
    final fwd = Vector3(0, math.sin(pitch), math.cos(pitch)), up = Vector3(0, math.cos(pitch), -math.sin(pitch));
    final kick = p.recoil * p.recoil;
    final eye = Vector3(0, 1.56 - sink, .06 + _low * .12);
    final sight = firstPerson ? Vector3(p.aiming ? -.015 : -.12, p.aiming ? -.105 : -.17, 0) : Vector3(-.055, -.12, 0);
    final gun = eye + Vector3(sight.x, 0, 0) + up * (sight.y + kick * .030) + fwd * (.40 - kick * .06);
    final busy = math.sin(math.pi * _reload);
    gun.add(Vector3(-.02, -.10, -.08) * busy);
    final swing = math.sin(phase) * (.13 + run * .16) * gait;
    final idleR = Vector3(-.27 + _low * .05, .90 - sink * 1.25 + run * .26, .06 + _low * .30 + swing + run * .14), idleL = Vector3(.27 - _low * .05, .90 - sink * 1.25 + run * .26, .06 + _low * .30 - swing + run * .14);
    final wristR = idleR + (gun - idleR) * _aim;
    final muzzleUp = fwd * math.cos(kick * .22 + busy * .5) + up * math.sin(kick * .22 + busy * .5);
    final armR = Vector3(-Rig.armDirection.x, Rig.armDirection.y, Rig.armDirection.z);
    final grip = alignFrames(armR, Vector3(0, 0, 1), muzzleUp.normalized(), up);
    _rig.reach(false, wristR, Vector3(-.75, -1, -.25), hand: _aim > .35 ? grip : null);

    // Left hand: supporting the grip, fetching a magazine, or on a bandage.
    final support = gun + Vector3(.075, -.035, .03);
    final belt = Vector3(.13, 1.02, .16), wound = Vector3(-.04, 1.24, .22);
    final double fetch = _reload == 0 ? 0.0 : (_reload < .3 ? _ease(_reload / .3) : (_reload < .5 ? 1.0 : 1 - _ease((_reload - .5) / .3)));
    var wristL = idleL + (support + (belt - support) * fetch - idleL) * _aim;
    wristL += (wound - wristL) * _heal;
    // Throwing: back over the shoulder, then forward.
    final cast = p.sinceThrow;
    if (cast < .55) {
      final forward = _ease(cast / .16), blend = 1 - _ease((cast - .30) / .25);
      final arc = Vector3(.26, 1.72 - sink, -.16) + (Vector3(.10, 1.42 - sink, .58) - Vector3(.26, 1.72 - sink, -.16)) * forward;
      wristL += (arc - wristL) * blend;
    }
    final cup = alignFrames(Rig.armDirection, Vector3(0, 0, 1), (fwd * .8 + Vector3(-.55, 0, 0) + up * -.1).normalized(), up);
    _rig.reach(true, wristL, Vector3(.8, -1, -.2), hand: _aim > .5 && fetch < .1 && _heal < .1 ? cup : null);

    // The head would fill the first-person view.
    final s = firstPerson ? Vector3.all(.001) : Vector3.all(1);
    _rig.joints['neck']!.scale = s;
  }

  static double _wrap(double a) {
    final t = a % (2 * math.pi);
    return t > math.pi ? t - 2 * math.pi : t;
  }

  /// Leans into a dodge, whichever way it goes.
  Quaternion _dodgeLean(Player p) {
    if (_dash < .01) return Quaternion.identity();
    final s = math.sin(p.bodyYaw), c = math.cos(p.bodyYaw);
    final ahead = p.dodgeX * s + p.dodgeZ * c, left = p.dodgeX * c - p.dodgeZ * s;
    return turnX(ahead * .55 * _dash) * turnZ(-left * .55 * _dash);
  }

  void aimTorch(double dt, Player p, Vector3 cameraPosition, Vector3 direction, {bool off = false, double distance = 12}) {
    // The eye adapts: a face lit from one metre must not burn out.
    _reach += (distance - _reach) * (1 - math.exp(-dt * 9));
    // Ahead of the chest, so the body does not shadow its own beam.
    final flat = Vector3(math.sin(p.yaw), 0, math.cos(p.yaw));
    final eye = Vector3(p.x, p.y + 1.38, p.z) + flat * .42 + Vector3(-flat.z, 0, flat.x) * -.16;
    torchNode.lookAtFrom(eye, cameraPosition + direction * 14);
    // A dying battery gives less light and stutters more.
    final charge = (p.battery / 45).clamp(0.0, 1.0), calm = .55 + .31 * charge;
    final flicker = (1 - math.max(0.0, math.sin(_clock * 1.3) * math.sin(_clock * 7.1) - calm) * 4).clamp(.1, 1.0) * (.16 + .84 * charge);
    torch.intensity = p.lightOn && p.alive && !off ? (85 * flicker * (_reach / 12).clamp(.07, 1.0)).toDouble() : 0.0;
    // A faint light from behind the shoulder keeps the survivor readable
    // in the dark.
    _bounce.intensity = 3.2;
    _bounceNode.position = Vector3(p.x, p.y + 2.0, p.z) - flat * 1.25;
  }
}

/// How each kind of infected carries itself.
class _Bearing {
  const _Bearing({required this.stride, required this.step, required this.lift, required this.crouch, required this.spread, required this.hunch, required this.chase, required this.sway, required this.limp, required this.bob});
  final double stride, step, lift, crouch, spread, hunch, chase, sway, limp, bob;

  static const walker = _Bearing(stride: 4.4, step: .34, lift: .55, crouch: .18, spread: .05, hunch: .30, chase: .16, sway: 1, limp: .45, bob: .03);
  static const runner = _Bearing(stride: 3.0, step: .72, lift: 1.25, crouch: .30, spread: .03, hunch: .62, chase: .30, sway: .55, limp: .1, bob: .06);
  static const brute = _Bearing(stride: 3.6, step: .30, lift: .75, crouch: .16, spread: .17, hunch: .20, chase: .10, sway: 1.8, limp: 0, bob: .05);

  static const screamer = _Bearing(stride: 4.6, step: .30, lift: .45, crouch: .10, spread: .03, hunch: .10, chase: .10, sway: 1.5, limp: .2, bob: .02);
  static const blind = _Bearing(stride: 3.6, step: .48, lift: .90, crouch: .34, spread: .08, hunch: .34, chase: .16, sway: .7, limp: 0, bob: .04);
  static const stalker = _Bearing(stride: 2.9, step: .70, lift: 1.05, crouch: .62, spread: .06, hunch: .82, chase: .22, sway: .35, limp: 0, bob: .03);

  static _Bearing of(ZombieKind k) => switch (k) { ZombieKind.walker => walker, ZombieKind.runner => runner, ZombieKind.brute => brute, ZombieKind.screamer => screamer, ZombieKind.blind => blind, ZombieKind.stalker => stalker };
}

/// One infected body. Bodies are recycled when their owner is gone.
class ZombieView {
  ZombieView(Node model, this.kind)
      : _rig = Rig(model),
        _b = _Bearing.of(kind) {
    _pivot.add(model);
    root.add(_pivot);
  }

  final ZombieKind kind;
  final _Bearing _b;
  final Node root = Node(name: 'infected');
  final Node _pivot = Node(name: 'pivot');
  final Rig _rig;
  double _walk = 0, _lunge = 0, _hunt = 0, _glow = -1, _cry = 0, _shy = 0;

  /// Makes the infected stand out in infection vision; [amount] is 0..1.
  void reveal(double amount) {
    if ((amount - _glow).abs() < .02) return;
    _glow = amount;
    final c = amount <= .02 ? null : Vector4(1, .16, .08, amount);
    void visit(Node n) {
      n.highlightColor = c;
      n.children.where((c) => c.name != 'contact').forEach(visit);
    }

    visit(root);
  }

  void update(double dt, Zombie z, {required bool gentle}) {
    final runner = kind.bent, brute = kind == ZombieKind.brute;
    _walk += z.speed * dt * _b.stride;
    double follow(double v, double target, double rate) => v + (target - v) * (1 - math.exp(-dt * rate));
    final hunting = z.state == ZombieState.chase || z.state == ZombieState.attack;
    _hunt = follow(_hunt, hunting ? 1 : 0, 4);
    _cry = follow(_cry, z.state == ZombieState.scream ? 1 : 0, z.timer < 1.1 ? 3 : 14);
    _shy = follow(_shy, z.state == ZombieState.flee ? 1 : 0, 9);
    // Leans back to breathe in, then throws the head up and trembles.
    final cry = _cry * (z.timer > 1.15 ? 1.0 : .55), shake = _cry * (z.timer > 1.15 ? math.sin(z.timer * 62) * .02 : 0);
    _lunge = z.state == ZombieState.attack ? z.timer : math.max(0.0, _lunge - dt * 3);

    final g = z.gait * 2 - 1, t = z.timer, windUp = kind.windUp;
    final amount = math.min(1.0, z.speed / (runner ? 3.4 : (brute ? 1.0 : 1.7)));
    final sway = (math.sin(_walk * (brute ? 1 : .5) + z.gait * 9) * .10 + math.sin(_walk) * .05) * _b.sway * (brute ? .3 + .7 * amount : 1);
    // A bullet hardly moves the big one.
    final jolt = z.state == ZombieState.stagger ? math.exp(-t * 7) * math.sin(math.min(1.0, t * 14) * math.pi / 2) * (brute ? .45 : 1) : 0.0;
    // Attack: wind up, then throw both arms down.
    final wind = z.state == ZombieState.attack ? _ease(t / windUp) * (1 - _ease((t - windUp) / .18)) : 0.0;
    final blow = z.state == ZombieState.attack ? _ease((t - windUp + .1) / .16) * (1 - _ease((t - windUp - .30) / .35)) : 0.0;

    var fall = 0.0, sink = 0.0;
    if (!z.alive) {
      fall = _ease(t / (brute ? 1.25 : .75));
      sink = _ease((t - (gentle ? .6 : 5.5)) / (gentle ? 1.0 : 2.5));
    }
    // Falls along the shot: backwards when hit from the front.
    final away = math.sin(z.yaw) * z.hitX + math.cos(z.yaw) * z.hitZ;
    final side = away < 0 ? -1.0 : 1.0;
    root
      ..position = Vector3(z.x, z.y - sink * (brute ? .95 : .55), z.z)
      ..rotation = turnY(z.yaw)
      ..scale = Vector3.all(z.height);
    _pivot
      ..rotation = turnX(fall * 1.45 * side) * turnZ(fall * .25 * g)
      ..position = Vector3(0, fall * (brute ? .24 : .13), -fall * .35 * side);

    final hunch = _b.hunch + _hunt * _b.chase + z.gait * (brute ? .03 : .10);
    final limpBody = fall * .5, twist = math.sin(_walk) * amount;
    _rig.torso(
      shift: Vector3(sway * .25, -.05 - math.cos(_walk * 2).abs() * _b.bob * amount - fall * .10 - (runner ? .05 : 0), 0),
      hips: turnX((runner ? .20 : .08) - jolt * .15) * turnZ(sway * .6) * turnY(twist * .12),
      spine: turnX(hunch * .5 - cry * .30 + shake - jolt * .35 - wind * .25 + blow * .4) * turnZ(-sway * .5 + g * (brute ? .02 : .07)),
      chest: turnX(hunch * .5 - cry * .26 - jolt * .45 - wind * .2 + blow * .25) * turnY(math.sin(_walk + .6) * -(runner ? .22 : .10) * amount + g * .10),
      neck: turnX(-hunch * .45 - cry * .20 + _shy * .3 + limpBody) * turnZ(g * (brute ? .05 : .14)),
      head: turnX(-cry * .45 + shake + _shy * .35 - hunch * (runner ? .55 : .35) - _hunt * .10 - jolt * (z.lastHitHead ? 1.0 : .4) + limpBody * .6) * turnZ(g * (brute ? .06 : .22) + math.sin(_walk * .5) * .08) * turnY(g * .15),
    );
    _rig.legs(_walk, .10 + _b.step * amount, lift: _b.lift, crouch: _b.crouch + z.gait * (brute ? .03 : .12) + fall * .45, limp: _b.limp * z.gait, spread: _b.spread);

    for (final left in const [true, false]) {
      final m = left ? 1.0 : -1.0, lag = left ? 0.0 : 1.3, swing = math.sin(_walk + (left ? math.pi : 0));
      final Vector3 hang, grab;
      if (runner) {
        // Arms trail behind the body until the prey is close.
        hang = Vector3(m * .24, .92, .10 + swing * .22 * amount);
        final near = 1 - amount * .8;
        grab = Vector3(m * (.26 - .1 * near), 1.02 + .24 * near + swing.abs() * .06, -.18 + .66 * near + swing * .26 * amount);
      } else if (kind == ZombieKind.blind) {
        // Feels its way with both hands, always.
        final probe = math.sin(_walk * .8 + lag * 2);
        hang = Vector3(m * (.24 + .06 * probe), 1.06 + .05 * probe, .44 + .05 * math.sin(_walk + lag));
        grab = Vector3(m * .20, 1.20 + .05 * probe, .60);
      } else if (brute) {
        // Heavy arms held wide, knuckles forward.
        hang = Vector3(m * .46, .80, .12 + swing * .12 * amount);
        grab = Vector3(m * .46, 1.00 + math.sin(_walk + lag) * .03, .32 + swing * .10 * amount);
      } else {
        hang = Vector3(m * .27, .84 + math.sin(_walk * .5 + lag) * .03, .16 + math.sin(_walk + lag) * .08 * amount);
        grab = Vector3(m * (.15 + .05 * z.gait), 1.32 + math.sin(_walk * .7 + lag) * .06 + (left ? g * .10 : -g * .10), .56 + math.sin(_walk + lag) * .04);
      }
      final target = hang + (grab - hang) * _hunt;
      target
        ..add((Vector3(m * .44, 1.02, -.26) - target) * cry)
        // Hands before the eyes, away from the light.
        ..add((Vector3(m * .10, 1.52, .30) - target) * _shy)
        ..add((Vector3(m * (brute ? .30 : .20), brute ? 1.95 : 1.80, brute ? .12 : .30) - target) * wind)
        ..add((Vector3(m * (brute ? .12 : .06), brute ? .80 : 1.05, .62) - target) * blow)
        ..add((Vector3(m * .52, 1.12, -.10) - target) * math.max(jolt, fall * .8));
      _rig.reach(left, target, Vector3(m * (brute ? 1 : .8), brute ? -.3 : -.7, -.5));
    }
  }
}

/// The dog: trots, sniffs, digs and barks.
class EchoView {
  EchoView(Node model) {
    for (final n in const ['body', 'neck', 'dogHead', 'tail', 'fore.L', 'foreLow.L', 'hind.L', 'hindLow.L', 'fore.R', 'foreLow.R', 'hind.R', 'hindLow.R']) {
      _joints[n] = model.getChildByName(n)!;
    }
    root.add(model);
    root.scale = Vector3.all(1.06);
  }

  final Node root = Node(name: 'Echo');
  final Map<String, Node> _joints = {};
  double _clock = 0, _nose = 0, _alert = 0, _dig = 0, _speed = 0;

  void update(double dt, Echo e) {
    _clock += dt;
    double follow(double v, double target, double rate) => v + (target - v) * (1 - math.exp(-dt * rate));
    _speed = follow(_speed, e.speed, 10);
    _nose = follow(_nose, e.state == EchoState.sniff || e.state == EchoState.dig ? 1 : 0, 6);
    _alert = follow(_alert, e.sinceGrowl < 2.2 || e.state == EchoState.bark ? 1 : 0, 9);
    _dig = follow(_dig, e.state == EchoState.dig ? 1 : 0, 9);
    final gait = math.min(1.0, _speed / 1.6), run = ((_speed - 2.6) / 3.2).clamp(0.0, 1.0);
    final phase = e.stride * (8.6 - run * 3.4), amount = gait * (.42 + run * .30);
    // Every bark throws the head up.
    final yap = e.sinceBark < .7 ? math.max(0.0, math.sin(e.sinceBark * 21)) * math.exp(-e.sinceBark * 2.4) : 0.0;
    final low = _alert * (1 - math.min(1.0, yap * 2)) * (e.state == EchoState.bark ? .3 : 1);
    void turn(String joint, Quaternion q) => _joints[joint]!.rotation = q;

    root
      ..position = Vector3(e.x, e.y, e.z)
      ..rotation = turnY(e.yaw);
    _joints['body']!.position = Vector3(0, .47 + math.sin(phase * 2) * .012 * gait - _dig * .05 - low * .02, 0);
    turn('body', turnX(math.sin(phase * (run > .3 ? 1 : 2)) * (.02 + run * .09) * gait + _dig * .20 - yap * .10) * turnZ(math.sin(phase) * .03 * gait));
    turn('neck', turnX(_nose * .85 + low * .42 + run * .20 - yap * .30 + math.sin(_clock * 1.9) * .02) * turnY(math.sin(_clock * .5) * .22 * (1 - gait) * (1 - _alert)));
    turn('dogHead', turnX(_nose * .25 - low * .30 - run * .10 - yap * .35 + _nose * math.sin(_clock * 11) * .05) * turnY(math.sin(_clock * .5 + .4) * .30 * (1 - gait) * (1 - _nose) * (1 - _alert)));
    // Up and wagging when content, straight and still when worried.
    turn('tail', turnX(.55 * (1 - _alert) + _alert * .85 + run * .25) * turnY(math.sin(_clock * (9 + gait * 4)) * .42 * (1 - _alert)));
    for (final (leg, offset, front) in const [('L', 0.0, true), ('R', math.pi, true), ('L', math.pi, false), ('R', 0.0, false)]) {
      // Diagonal pairs at a trot; front and hind pairs apart at a gallop.
      final p = phase + offset + (front ? 0 : run * 1.2), swing = -math.sin(p) * amount, lift = math.max(0.0, math.cos(p)) * amount;
      final dig = front ? _dig * (.55 + .45 * math.sin(_clock * 21 + offset)) : 0.0;
      if (front) {
        turn('fore.$leg', turnX(swing - lift * .35 - dig * .8 - _dig * .2));
        turn('foreLow.$leg', turnX(lift * 1.5 + dig * .9));
      } else {
        turn('hind.$leg', turnX(swing - lift * .30 - _dig * .2));
        turn('hindLow.$leg', turnX(lift * 1.1 - swing * .15));
      }
    }
  }
}

/// Someone to rescue: hiding, running behind the player, hurt, or aboard.
class CivilianView {
  CivilianView(Node model) : _rig = Rig(model) {
    root.add(model);
  }

  final Node root = Node(name: 'survivor to rescue');
  final Rig _rig;
  double _clock = 0, _low = 1, _hurt = 0;

  void reveal(double amount) {
    final c = amount <= .02 ? null : Vector4(.45, .85, 1, amount);
    void visit(Node n) {
      n.highlightColor = c;
      n.children.where((c) => c.name != 'contact').forEach(visit);
    }

    visit(root);
  }

  /// [seat] is where they sit once aboard the truck.
  void update(double dt, Civilian c, {required (Vector3, double) seat}) {
    _clock += dt;
    double follow(double v, double target, double rate) => v + (target - v) * (1 - math.exp(-dt * rate));
    final hiding = c.state == CivilianState.hiding, down = c.state == CivilianState.down;
    if (c.state == CivilianState.safe) {
      final (at, yaw) = seat;
      root
        ..position = at
        ..rotation = turnY(yaw);
      _rig.torso(shift: Vector3(0, -.92, 0), hips: turnX(0), spine: turnX(.14), chest: turnX(.10 + math.sin(_clock * 1.6 + c.look) * .012), neck: turnX(0), head: turnX(.08) * turnY(math.sin(_clock * .4 + c.look * 2) * .35));
      _rig.legs(0, 0);
      for (final s in const ['L', 'R']) {
        _rig
          ..turn('thigh.$s', turnX(-1.50))
          ..turn('shin.$s', turnX(1.45))
          ..turn('foot.$s', turnX(0));
      }
      for (final left in const [true, false]) {
        _rig.reach(left, Vector3(left ? .14 : -.14, .16, .34), Vector3(left ? 1 : -1, -.6, -.4));
      }
      return;
    }
    _low = follow(_low, hiding || down ? 1 - c.progress * .5 : 0, 5);
    _hurt = follow(_hurt, down ? 1 : 0, 6);
    root
      ..position = Vector3(c.x, c.y, c.z)
      ..rotation = turnY(c.yaw);
    final phase = c.stride * 2.9, gait = math.min(1.0, c.speed / 2.2), run = (c.speed / Civilian.pace).clamp(0.0, 1.0);
    final shiver = _low * math.sin(_clock * 23) * .006, breath = math.sin(_clock * 2.2 + c.look) * .015;
    _rig.torso(
      shift: Vector3(shiver, -.022 - run * .05 - _low * .50 - .03 * gait * math.cos(phase * 2).abs(), 0),
      hips: turnX(.06 + run * .12 + _low * .18) * turnY(math.sin(phase) * .08 * gait),
      spine: turnX(.05 + run * .10 + _low * .26 + breath), chest: turnX(run * .08 + _low * .24) * turnY(-math.sin(phase) * .10 * gait),
      neck: turnX(-run * .10 + _low * .12), head: turnX(-run * .12 + _low * (.10 - c.progress * .5)) * turnY(math.sin(_clock * .8 + c.look * 2) * .25 * (1 - run)),
    );
    _rig.legs(phase, .40 * gait + run * .26, lift: 1.3, crouch: _low * 2.0, spread: .04);
    for (final left in const [true, false]) {
      final m = left ? 1.0 : -1.0, swing = math.sin(phase) * -m;
      final free = Vector3(m * .25, .95 + run * .20, .08 + run * .14 + swing * .22 * gait);
      // Hiding: arms over the head. Hurt: one hand on the ground, one on the ribs.
      final cover = Vector3(m * .13, 1.16, .34), hurt = left ? Vector3(.10, .78, .30) : Vector3(-.34, .10, .34);
      final low = cover + (hurt - cover) * _hurt;
      _rig.reach(left, free + (low - free) * _low, Vector3(m * .9, -.6, -.3));
    }
  }
}
