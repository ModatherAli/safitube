import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../../domain/repositories/player_settings_repository.dart';

/// Hive-backed player preferences.
class HivePlayerSettingsRepository implements PlayerSettingsRepository {
  HivePlayerSettingsRepository({Box? box}) : _box = box ?? _defaultBox();

  static const boxName = 'player_settings';
  static const _speedKey = 'playback_speed';


  final Box _box;

  static Box _defaultBox() => Hive.box(boxName);

  @override
  double get playbackSpeed {
    final stored = _box.get(_speedKey);
    return stored is num ? stored.toDouble() : 1.0;
  }

  @override
  Future<void> setPlaybackSpeed(double speed) => _box.put(_speedKey, speed);

}
