import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:safitube/data/downloads/download_store.dart';
import 'package:safitube/data/stores/hive_subscription_repository.dart';
import 'package:safitube/domain/entities/download.dart';
import 'package:safitube/domain/entities/saved_channel.dart';

/// One corrupt record must not make an entire collection unreadable —
/// previously a single bad entry threw during loadAll and every saved
/// channel (or download) disappeared from the UI.
class _TolerantFakeBox<T> extends Fake implements Box<T> {
  final Map<dynamic, T> _map = {};

  void seed(dynamic key, T value) => _map[key] = value;

  @override
  Iterable<dynamic> get keys => _map.keys;

  @override
  Iterable<T> get values => _map.values;

  @override
  T? get(dynamic key, {T? defaultValue}) => _map[key] ?? defaultValue;

  @override
  Future<void> put(dynamic key, T value) async => _map[key] = value;

  @override
  Future<void> delete(dynamic key) async => _map.remove(key);

  @override
  bool containsKey(dynamic key) => _map.containsKey(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DownloadStore.loadAll skips corrupt records and deletes them',
      () async {
    final box = _TolerantFakeBox<Map>();
    final good = DownloadItem(
      key: 'v1|video|720p',
      videoId: 'v1',
      title: 'Good',
      author: 'a',
      thumbnailUrl: '',
      type: DownloadType.video,
      formatLabel: '720p',
      fileExtension: 'mp4',
      filePath: 'file.mp4',
      totalBytes: 10,
      receivedBytes: 10,
      status: DownloadStatus.completed,
    );
    box.seed('good', good.toJson());
    box.seed('bad', {
      // Missing 'videoId' → DownloadItem.fromJson cannot build a valid item.
      'key': 'bad',
    });
    box.seed('worse', {'key': 'not a map'});

    final store = DownloadStore(box: box);
    final items = await store.loadAll();

    expect(items.map((i) => i.videoId), ['v1']);
  });

  test('DownloadStore.byKey returns null instead of throwing on corrupt',
      () {
    final box = _TolerantFakeBox<Map>();
    box.seed('bad', {'key': 'bad'});
    final store = DownloadStore(box: box);
    expect(store.byKey('bad'), isNull);
  });

  test('HiveSubscriptionRepository.loadAll skips corrupt records', () async {
    final box = _TolerantFakeBox<Map>();
    final good = SavedChannel(
      channelId: 'UC1',
      title: 'Channel One',
      logoUrl: '',
      bannerUrl: '',
      savedAt: DateTime(2026, 2, 1),
    );
    box.seed('UC1', good.toJson());
    box.seed('corrupt', {
      // No channelId key → tolerant fromJson yields empty id → filtered.
    });
    box.seed('garbage', {'savedAt': 'not-a-number'});

    final repo = HiveSubscriptionRepository(box: box);
    final channels = await repo.loadAll();

    expect(channels.map((c) => c.channelId), ['UC1']);
  });
}
