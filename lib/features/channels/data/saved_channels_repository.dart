import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import 'models/saved_channel.dart';

abstract class SavedChannelsRepository {
  Future<List<SavedChannel>> loadAll();
  Future<void> save(SavedChannel channel);
  Future<void> remove(String channelId);
}

class HiveSavedChannelsRepository implements SavedChannelsRepository {
  HiveSavedChannelsRepository({Box<Map>? box}) : _box = box ?? _defaultBox();

  static const _boxName = 'saved_channels';

  final Box<Map> _box;

  static Box<Map> _defaultBox() => Hive.box<Map>(_boxName);

  @override
  Future<List<SavedChannel>> loadAll() async {
    final channels = <SavedChannel>[];
    for (final value in _box.values) {
      channels.add(SavedChannel.fromJson(value));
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
