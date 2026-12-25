import 'dart:math' as math;

import 'package:vector_math/vector_math.dart';

import 'district.dart';
import 'player.dart';

/// Places the camera: over the shoulder, or behind the eyes.
class CameraRig {
  bool firstPerson = false;

  final Vector3 position = Vector3(0, 1.6, 35);
  Vector3 direction = Vector3(0, 0, -1);
  double fieldOfView = _wide;
  final Vector3 _pivot = Vector3(0, -99, 0);
  double _boom = 2.7, _shake = 0, _clock = 0, _bob = 0, _low = 0;

  static const _wide = 58 * math.pi / 180, _tight = 40 * math.pi / 180;

  void kick(double strength) => _shake = math.max(_shake, strength);

  void update(double dt, Player player, District district) {
    _clock += dt;
    _shake *= math.exp(-dt * 7);
    final wanted = player.aiming ? _tight : (player.sprinting ? _wide * 1.12 : _wide);
    fieldOfView += (wanted - fieldOfView) * (1 - math.exp(-dt * 10));

    // Handheld feel: a breath when still, a sway when moving.
    _bob += (math.min(1, player.speed / Player.run) - _bob) * (1 - math.exp(-dt * 6));
    final tired = 1 - player.stamina / Player.maxStamina;
    final swayY = math.sin(player.stride * 5.2) * .022 * _bob + math.sin(_clock * (1.4 + tired * 2)) * (.004 + tired * .010);
    final swayX = math.cos(player.stride * 2.6) * .016 * _bob;

    _low += ((player.crouching ? .40 : 0) + (player.dodging > 0 ? .18 : 0) - _low) * (1 - math.exp(-dt * 9));

    direction = player.forward;
    final right = Vector3(-math.cos(player.yaw), 0, math.sin(player.yaw));
    final jx = math.sin(_clock * 61) * _shake, jy = math.sin(_clock * 47 + 1) * _shake;

    if (firstPerson && player.hiding == null) {
      position
        ..setValues(player.x, player.y + 1.64 - _low + swayY, player.z)
        ..add(Vector3(math.sin(player.yaw), 0, math.cos(player.yaw))..scale(.10))
        ..add(right * (swayX + jx * .03))
        ..y += jy * .03;
      return;
    }

    // The camera trails a little, so a step to the side is seen as one.
    final at = Vector3(player.x, player.y + 1.58 - _low, player.z);
    if ((at - _pivot).length > 1.5 || !district.lineOfSight(at.x, at.z, _pivot.x, _pivot.z)) _pivot.setFrom(at);
    _pivot.add((at - _pivot) * (1 - math.exp(-dt * (player.aiming ? 30 : 11))));
    final pivot = _pivot + Vector3(0, swayY, 0);
    final reach = player.aiming ? 1.25 : 2.7, side = player.aiming ? .46 : .56;
    // Pull the camera in when a wall is in the way, quickly in, slowly out.
    final offset = right * side - direction * reach;
    final length = offset.length;
    final hit = district.raycast(pivot, offset / length, maxDistance: length + .25).distance;
    final free = math.max(.25, math.min(length, hit - .25)) / length;
    final target = reach * free;
    _boom += (target - _boom) * (1 - math.exp(-dt * (target < _boom ? 24 : 6)));
    final k = math.min(_boom / reach, free + .02);
    position
      ..setFrom(pivot + offset * k)
      ..add(right * (jx * .05))
      ..y += jy * .05;
    final floor = district.groundHeight(position.x, position.z);
    position.y = position.y.clamp(floor + .25, (district.ceiling ?? 99) - .22);
  }
}
