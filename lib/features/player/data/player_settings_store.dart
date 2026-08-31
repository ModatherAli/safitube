import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// Persists player preferences (e.g. preferred playback speed) in Hive.
class PlayerSettingsStore {
  PlayerSettingsStore._();

  static const String boxName = 'player_settings';
  static const String _speedKey = 'playback_speed';
  static const List<double> kPlaybackSpeeds = [
    0.25,
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    1.75,
    2.0,
  ];

  static Box get _box => Hive.box(boxName);

  static double playbackSpeed() {
    final stored = _box.get(_speedKey);
    return stored is num ? stored.toDouble() : 1.0;
  }

  static Future<void> setPlaybackSpeed(double speed) =>
      _box.put(_speedKey, speed);

  /// Rounds a rate to the nearest supported [kPlaybackSpeeds] value.
  static double nearestSupported(double rate) {
    var best = kPlaybackSpeeds.first;
    var bestDiff = double.infinity;
    for (final s in kPlaybackSpeeds) {
      final diff = (s - rate).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        best = s;
      }
    }
    return best;
  }
}