import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:safitube/data/downloads/download_store.dart';
import 'package:safitube/domain/entities/download.dart';

class FakeBox<T> extends Fake implements Box<T> {
  final Map<dynamic, T> _map = {};

  @override
  Iterable<dynamic> get keys => _map.keys;

  @override
  Iterable<T> get values => _map.values;

  @override
  Future<void> put(dynamic key, T value) async {
    _map[key] = value;
  }

  @override
  Future<void> delete(dynamic key) async {
    _map.remove(key);
  }

  @override
  T? get(dynamic key, {T? defaultValue}) => _map[key] ?? defaultValue;

  @override
  bool containsKey(dynamic key) => _map.containsKey(key);
}

void main() {
  late FakeBox<Map> fakeBox;
  late DownloadStore store;

  setUp(() {
    fakeBox = FakeBox<Map>();
    store = DownloadStore(box: fakeBox);
  });

  DownloadItem makeItem(
    String id, {
    DownloadStatus status = DownloadStatus.completed,
    DateTime? completedAt,
  }) {
    return DownloadItem(
      key: '$id|video|720p',
      videoId: id,
      title: 'Video $id',
      author: 'Author $id',
      thumbnailUrl: 'https://example.com/$id.jpg',
      type: DownloadType.video,
      formatLabel: '720p',
      fileExtension: 'mp4',
      filePath: '$id.mp4',
      totalBytes: 1000,
      receivedBytes: status == DownloadStatus.completed ? 1000 : 500,
      status: status,
      completedAt: completedAt,
    );
  }

  test('save and byKey retrieves item correctly', () async {
    final item = makeItem('v1');
    await store.save(item);

    final retrieved = store.byKey('v1|video|720p');
    expect(retrieved, isNotNull);
    expect(retrieved!.videoId, 'v1');
    expect(retrieved.status, DownloadStatus.completed);
  });

  test('remove deletes item from store', () async {
    final item = makeItem('v1');
    await store.save(item);
    expect(store.byKey('v1|video|720p'), isNotNull);

    await store.remove('v1|video|720p');
    expect(store.byKey('v1|video|720p'), isNull);
  });

  test('loadAll sorts active items first, then completed by completedAt desc', () async {
    final active1 = makeItem('active1', status: DownloadStatus.downloading);
    final active2 = makeItem('active2', status: DownloadStatus.pending);
    final completedOld = makeItem(
      'comp_old',
      status: DownloadStatus.completed,
      completedAt: DateTime(2026, 1, 1),
    );
    final completedNew = makeItem(
      'comp_new',
      status: DownloadStatus.completed,
      completedAt: DateTime(2026, 8, 31),
    );

    await store.save(completedOld);
    await store.save(active1);
    await store.save(completedNew);
    await store.save(active2);

    final all = await store.loadAll();
    final ids = all.map((i) => i.videoId).toList();

    // Active items should be at the front
    expect(ids.sublist(0, 2), containsAll(['active1', 'active2']));
    // Completed items should follow, with newest completed first
    expect(ids.sublist(2), ['comp_new', 'comp_old']);
  });
}
