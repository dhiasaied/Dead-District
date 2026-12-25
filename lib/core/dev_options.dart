import 'package:flutter/foundation.dart';

/// Developer switches read from the page address, for automated checks.
/// They only exist in builds made with `--dart-define=DD_DEV=true`.
class DevOptions {
  const DevOptions(this._q);

  static const enabled = bool.fromEnvironment('DD_DEV');
  static final DevOptions current = DevOptions(enabled && kIsWeb ? Uri.base.queryParameters : const {});

  final Map<String, String> _q;

  bool flag(String key) => _q.containsKey(key);
  String? text(String key) => _q[key];
  double? number(String key) => double.tryParse(_q[key] ?? '');
  List<double> numbers(String key) => [for (final s in (_q[key] ?? '').split(',')) ?double.tryParse(s)];

  void log(String message) {
    if (enabled) debugPrint('[dd] $message');
  }
}
