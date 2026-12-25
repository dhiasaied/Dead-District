import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

/// Quaternion helpers with one explicit convention: `a * b` applies b first.
Quaternion axisTurn(Vector3 axis, double angle) {
  final s = math.sin(angle / 2);
  return Quaternion(axis.x * s, axis.y * s, axis.z * s, math.cos(angle / 2));
}

Quaternion turnX(double a) => axisTurn(Vector3(1, 0, 0), a);
Quaternion turnY(double a) => axisTurn(Vector3(0, 1, 0), a);
Quaternion turnZ(double a) => axisTurn(Vector3(0, 0, 1), a);

Vector3 turned(Quaternion q, Vector3 v) {
  final u = Vector3(q.x, q.y, q.z);
  final t = u.cross(v)..scale(2);
  return v + t * q.w + u.cross(t);
}

/// Shortest rotation taking unit vector [a] to unit vector [b].
Quaternion between(Vector3 a, Vector3 b) {
  final d = a.dot(b);
  if (d < -.9999) return axisTurn(a.x.abs() < .8 ? (Vector3(1, 0, 0).cross(a)..normalize()) : (Vector3(0, 1, 0).cross(a)..normalize()), math.pi);
  final c = a.cross(b);
  return Quaternion(c.x, c.y, c.z, 1 + d)..normalize();
}

/// Rotation taking the frame ([f0], [u0]) onto ([f1], [u1]).
Quaternion alignFrames(Vector3 f0, Vector3 u0, Vector3 f1, Vector3 u1) {
  final q = between(f0, f1);
  final u = turned(q, u0);
  final a = (u - f1 * u.dot(f1))..normalize(), b = (u1 - f1 * u1.dot(f1))..normalize();
  return axisTurn(f1, math.atan2(a.cross(b).dot(f1), a.dot(b))) * q;
}

/// Drives the skeleton written by tool/bake_characters.py. All joints share
/// the model's axes in the bind pose, so poses are plain model rotations.
class Rig {
  Rig(this.model) {
    for (final n in _names) {
      final j = model.getChildByName(n);
      if (j == null) throw StateError('Joint $n is missing from ${model.name}');
      joints[n] = j;
    }
  }

  static const _names = ['hips', 'spine', 'chest', 'neck', 'head', 'upperArm.L', 'foreArm.L', 'hand.L', 'upperArm.R', 'foreArm.R', 'hand.R', 'thigh.L', 'shin.L', 'foot.L', 'thigh.R', 'shin.R', 'foot.R'];
  static final Vector3 _shoulder = Vector3(.185, 1.44, -.01), _elbow = Vector3(.371, 1.218, -.01), _wrist = Vector3(.538, 1.019, 0);
  static final Vector3 _hips = Vector3(0, .98, 0), _spine = Vector3(0, 1.10, 0), _chest = Vector3(0, 1.28, 0);
  static final double upperLength = (_elbow - _shoulder).length, foreLength = (_wrist - _elbow).length;

  /// Bind direction of the left arm, from wrist to knuckles.
  static final Vector3 armDirection = (_wrist - _elbow)..normalize();

  final Node model;
  final Map<String, Node> joints = {};

  Quaternion _hipsQ = Quaternion.identity(), _chestQ = Quaternion.identity();
  Vector3 _hipsP = _hips.clone(), _chestP = _chest.clone();

  void turn(String joint, Quaternion q) => joints[joint]!.rotation = q;

  void torso({Vector3? shift, required Quaternion hips, required Quaternion spine, required Quaternion chest, required Quaternion neck, required Quaternion head}) {
    _hipsP = _hips + (shift ?? Vector3.zero());
    joints['hips']!.position = _hipsP;
    turn('hips', hips);
    turn('spine', spine);
    turn('chest', chest);
    turn('neck', neck);
    turn('head', head);
    _hipsQ = hips;
    final spineQ = hips * spine;
    _chestQ = spineQ * chest;
    _chestP = _hipsP + turned(hips, _spine - _hips) + turned(spineQ, _chest - _spine);
  }

  /// Bends an arm so its wrist reaches [target], in model space.
  /// [pole] is where the elbow points.
  void reach(bool left, Vector3 target, Vector3 pole, {Quaternion? hand}) {
    final m = left ? 1.0 : -1.0, s = left ? 'L' : 'R';
    Vector3 side(Vector3 v) => Vector3(v.x * m, v.y, v.z);
    final shoulder = _chestP + turned(_chestQ, side(_shoulder) - _chest);
    final to = target - shoulder;
    final d = to.length.clamp(.12, upperLength + foreLength - .004).toDouble();
    final dir = to.normalized();
    final along = (upperLength * upperLength - foreLength * foreLength + d * d) / (2 * d);
    final out = math.sqrt(math.max(0, upperLength * upperLength - along * along));
    final bend = (pole - dir * pole.dot(dir))..normalize();
    final elbow = shoulder + dir * along + bend * out, wrist = shoulder + dir * d;
    final upperQ = between(side(_elbow - _shoulder)..normalize(), (elbow - shoulder)..normalize());
    final foreQ = between(side(armDirection.clone()), (wrist - elbow)..normalize());
    turn('upperArm.$s', _chestQ.conjugated() * upperQ);
    turn('foreArm.$s', upperQ.conjugated() * foreQ);
    turn('hand.$s', hand == null ? Quaternion.identity() : foreQ.conjugated() * hand);
  }

  /// One step cycle. [phase] advances by 2π per two steps, [heading] is the
  /// walking direction relative to the body, [facing] where the knees point.
  void legs(double phase, double amount, {double heading = 0, double facing = 0, double lift = 1, double crouch = 0, double limp = 0, double spread = .03}) {
    final axis = turned(turnY(heading), Vector3(1, 0, 0));
    for (final (s, offset, sign) in const [('L', 0.0, 1.0), ('R', math.pi, -1.0)]) {
      final p = phase + offset, a = amount * (s == 'L' ? 1 - limp : 1);
      final swing = -math.sin(p) * a - crouch * .55;
      final knee = math.max(0, math.cos(p)) * a * 1.25 * lift + .06 + crouch * 1.1;
      final thigh = axisTurn(axis, swing) * turnY(facing) * turnZ(sign * spread);
      turn('thigh.$s', _hipsQ.conjugated() * thigh);
      turn('shin.$s', turnX(knee));
      turn('foot.$s', turnX(-(knee * .55 + swing * .6) - crouch * .2));
    }
  }
}
