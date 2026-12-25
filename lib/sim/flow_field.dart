import 'dart:math' as math;
import 'dart:typed_data';

import 'district.dart';

/// Shortest-path distances from every walkable cell to one target.
///
/// One breadth-first search serves the whole horde, so adding zombies costs
/// nothing in path-finding.
class FlowField {
  FlowField(this.district) : _blocked = Uint8List(size * size) {
    rebuildObstacles();
  }

  /// Another target over the same obstacles.
  FlowField.beside(FlowField other) : district = other.district, _blocked = other._blocked;

  static const size = 80;
  final District district;
  final Uint8List _blocked;
  final Int32List _distance = Int32List(size * size);
  final Int32List _queue = Int32List(size * size);

  static int _cell(double v) => (v + District.half).floor().clamp(0, size - 1);
  static double _centre(int c) => c + .5 - District.half;

  void rebuildObstacles() {
    for (var j = 0; j < size; j++) {
      for (var i = 0; i < size; i++) {
        final x = _centre(i), z = _centre(j);
        _blocked[j * size + i] = district.colliders.any((c) => c.enabled && c.contains(x, z, .34)) ? 1 : 0;
      }
    }
  }

  bool isBlocked(double x, double z) => _blocked[_cell(z) * size + _cell(x)] == 1;

  /// Steps to the target, or -1 where it cannot be reached.
  int distanceAt(double x, double z) => _distance[_cell(z) * size + _cell(x)];

  void update(double targetX, double targetZ) {
    _distance.fillRange(0, _distance.length, -1);
    final start = _cell(targetZ) * size + _cell(targetX);
    _distance[start] = 0;
    _queue[0] = start;
    var head = 0, tail = 1;
    while (head < tail) {
      final c = _queue[head++];
      final i = c % size, j = c ~/ size, d = _distance[c] + 1;
      for (final (di, dj) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final a = i + di, b = j + dj;
        if (a < 0 || b < 0 || a >= size || b >= size) continue;
        final n = b * size + a;
        if (_distance[n] >= 0 || _blocked[n] == 1) continue;
        _distance[n] = d;
        _queue[tail++] = n;
      }
    }
  }

  /// Direction to walk from ([x], [z]), as a unit vector, or null when stuck.
  (double, double)? direction(double x, double z) {
    final i = _cell(x), j = _cell(z);
    var best = _distance[j * size + i];
    if (best < 0) best = 1 << 30;
    // Squeezed into a corner, any way out will do.
    final cornered = _blocked[j * size + i] == 1;
    int? bi, bj;
    for (var dj = -1; dj <= 1; dj++) {
      for (var di = -1; di <= 1; di++) {
        if (di == 0 && dj == 0) continue;
        final a = i + di, b = j + dj;
        if (a < 0 || b < 0 || a >= size || b >= size) continue;
        final d = _distance[b * size + a];
        if (d < 0 || d >= best) continue;
        // No cutting across the corner of an obstacle.
        if (!cornered && di != 0 && dj != 0 && (_blocked[j * size + a] == 1 || _blocked[b * size + i] == 1)) continue;
        best = d;
        bi = a;
        bj = b;
      }
    }
    if (bi == null || bj == null) return null;
    final dx = _centre(bi) - x, dz = _centre(bj) - z;
    final l = math.sqrt(dx * dx + dz * dz);
    return l < 1e-6 ? null : (dx / l, dz / l);
  }
}
