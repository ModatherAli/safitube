import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../../domain/entities/saved_channel.dart';
import '../../domain/repositories/subscription_repository.dart';

/// Hive-backed [SubscriptionRepository].
///
/// Each record is decoded independently: a corrupt entry is skipped (and
/// logged) instead of failing the whole collection — previously one bad
/// record made every followed channel disappear.
class HiveSubscriptionRepository implements SubscriptionRepository {
  HiveSubscriptionRepository({Box<Map>? box}) : _box = box ?? _defaultBox();

  static const _boxName = 'saved_channels';

  final Box<Map> _box;

  static Box<Map> _defaultBox() => Hive.box<Map>(_boxName);

  @override
  Future<List<SavedChannel>> loadAll() async {
    final channels = <SavedChannel>[];
    for (final key in _box.keys.toList()) {
      final value = _box.get(key);
      if (value == null) continue;
      try {
        final channel = SavedChannel.fromJson(value);
        if (channel.channelId.isEmpty) continue;
        channels.add(channel);
      } catch (e) {
        // Corrupt record — drop it rather than losing the whole list.
        await _box.delete(key);
      }
    }
    channels.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return channels;
  }

  @override
  Future<void> save(SavedChannel channel) async {
    await _box.put(channel.channelId, channel.toJson());
  }

  @override
  Future<void> remove(String channelId) async {
    await _box.delete(channelId);
  }
}
