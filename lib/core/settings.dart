import 'dart:convert';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quality.dart';

/// Player preferences and parental control, saved on the device only.
class Settings extends ChangeNotifier {
  Settings([this._store]);

  final SharedPreferences? _store;

  static Future<Settings> load() async => Settings(await SharedPreferences.getInstance()).._read();

  Quality quality = Quality.medium;

  /// The game speaks English unless the player picks French.
  bool french = false;
  bool firstPerson = false, invertY = false, aimAssist = true, leftHanded = false, vibration = true, fullHud = false;
  double sensitivity = 1, buttonScale = 1, buttonOpacity = .75;
  double musicVolume = .7, effectsVolume = 1;

  /// Controls moved by the player: id to position inside the safe area, 0..1.
  Map<String, Offset> layout = {};

  // Parental control.
  bool introduced = false;

  /// Softer presentation: no red flashes, no heartbeat, bodies vanish at once.
  bool gentle = true;
  String? pin;

  /// Minutes of play per day, 0 for no limit.
  int dailyMinutes = 0;
  int _playedSeconds = 0;
  String _playedDay = '';

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);

  void _read() {
    final raw = _store?.getString('settings');
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      T get<T>(String k, T or) => m[k] is T ? m[k] as T : or;
      double num01(String k, double or, double min, double max) => ((m[k] as num?)?.toDouble() ?? or).clamp(min, max).toDouble();
      quality = Quality.values.asNameMap()[m['quality']] ?? quality;
      french = get<String>('language', 'en') == 'fr';
      firstPerson = get('firstPerson', firstPerson);
      invertY = get('invertY', invertY);
      aimAssist = get('aimAssist', aimAssist);
      leftHanded = get('leftHanded', leftHanded);
      vibration = get('vibration', vibration);
      fullHud = get('fullHud', fullHud);
      sensitivity = num01('sensitivity', 1, .3, 2.5);
      buttonScale = num01('buttonScale', 1, .7, 1.4);
      buttonOpacity = num01('buttonOpacity', .75, .2, 1);
      musicVolume = num01('musicVolume', .7, 0, 1);
      effectsVolume = num01('effectsVolume', 1, 0, 1);
      introduced = get('introduced', introduced);
      gentle = get('gentle', gentle);
      pin = m['pin'] as String?;
      dailyMinutes = get('dailyMinutes', 0);
      _playedSeconds = get('playedSeconds', 0);
      _playedDay = get('playedDay', '');
      layout = {
        for (final MapEntry(:key, :value) in (get<Map<String, dynamic>>('layout', const {})).entries)
          key: Offset((value[0] as num).toDouble(), (value[1] as num).toDouble()),
      };
    } on Object catch (e) {
      // A damaged file must never stop the game from starting.
      debugPrint('Settings could not be read, defaults are used: $e');
    }
  }

  void _write() => _store?.setString(
        'settings',
        jsonEncode({
          'quality': quality.name, 'language': french ? 'fr' : 'en', 'firstPerson': firstPerson, 'invertY': invertY, 'aimAssist': aimAssist, 'leftHanded': leftHanded, //
          'vibration': vibration, 'fullHud': fullHud, 'sensitivity': sensitivity, 'buttonScale': buttonScale, 'buttonOpacity': buttonOpacity,
          'musicVolume': musicVolume, 'effectsVolume': effectsVolume, 'introduced': introduced, 'gentle': gentle, 'pin': pin,
          'dailyMinutes': dailyMinutes, 'playedSeconds': _playedSeconds, 'playedDay': _playedDay,
          'layout': {for (final e in layout.entries) e.key: [e.value.dx, e.value.dy]},
        }),
      );

  /// Applies [change], saves and tells the listeners.
  void edit(void Function(Settings s) change) {
    change(this);
    _write();
    notifyListeners();
  }

  int get playedSecondsToday => _playedDay == _today() ? _playedSeconds : 0;
  bool get timeIsUp => dailyMinutes > 0 && playedSecondsToday >= dailyMinutes * 60;

  void addPlayTime(int seconds) {
    _playedSeconds = playedSecondsToday + seconds;
    _playedDay = _today();
    _write();
  }

  /// Gives the player another full session today.
  void resetPlayTime() => edit((s) {
        s._playedSeconds = 0;
        s._playedDay = _today();
      });
}
