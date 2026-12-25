import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../sim/district.dart';
import '../sim/game_sim.dart' show Score;

/// Best result reached in one level.
class LevelResult {
  const LevelResult(this.stars, this.time, this.accuracy);
  final int stars;
  final double time;

  /// 0..1, or null when no shot was fired.
  final double? accuracy;
}

/// The campaign as this player has finished it, saved on the device only.
class Campaign extends ChangeNotifier {
  Campaign([this._store]);

  final SharedPreferences? _store;
  final Map<LevelId, LevelResult> _best = {};

  static Future<Campaign> load() async => Campaign(await SharedPreferences.getInstance()).._read();

  void _read() {
    final raw = _store?.getString('campaign');
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      for (final id in LevelId.values) {
        if (m[id.name] case final List<dynamic> v) {
          _best[id] = LevelResult((v[0] as num).toInt().clamp(1, 3), (v[1] as num).toDouble(), (v[2] as num?)?.toDouble());
        }
      }
    } on Object catch (e) {
      debugPrint('The campaign could not be read and starts again: $e');
      _best.clear();
    }
  }

  void _write() => _store?.setString('campaign', jsonEncode({for (final e in _best.entries) e.key.name: [e.value.stars, e.value.time, e.value.accuracy]}));

  LevelResult? best(LevelId id) => _best[id];
  int stars(LevelId id) => _best[id]?.stars ?? 0;
  int get totalStars => LevelId.values.fold(0, (n, id) => n + stars(id));

  /// The first level is open; each other one opens when the previous is won.
  bool unlocked(LevelId id) => id.index == 0 || stars(LevelId.values[id.index - 1]) > 0;

  /// The level to play next: the first one not yet won, or the last.
  LevelId get next => LevelId.values.firstWhere((id) => stars(id) == 0, orElse: () => LevelId.values.last);

  static LevelId? after(LevelId id) => id.index + 1 < LevelId.values.length ? LevelId.values[id.index + 1] : null;

  /// Keeps the best stars and the best time of every won game.
  void record(LevelId id, Score score) {
    if (!score.success) return;
    final old = _best[id];
    final better = old == null || score.stars > old.stars || (score.stars == old.stars && score.time < old.time);
    if (!better) return;
    _best[id] = LevelResult(score.stars, score.time, score.accuracy);
    _write();
    notifyListeners();
  }

  void reset() {
    _best.clear();
    _write();
    notifyListeners();
  }
}
