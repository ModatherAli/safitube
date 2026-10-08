import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:safitube/features/downloads/bloc/downloads_bloc.dart';
import 'package:safitube/features/downloads/bloc/downloads_event.dart';
import 'package:safitube/features/downloads/bloc/downloads_state.dart';
import 'package:safitube/data/downloads/download_service.dart';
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

class FakeDownloadService extends Fake implements DownloadService {
  final _controller = StreamController<DownloadItem>.broadcast();
  @override
  final Set<String> activeKeys = {};
  final List<DownloadItem> startedItems = [];
  final List<String> pausedKeys = [];
  final List<DownloadItem> deletedItems = [];

  @override
  Stream<DownloadItem> get updates => _controller.stream;

  @override
  bool isActive(String key) => activeKeys.contains(key);

  @override
  Future<void> start(DownloadItem item) async {
    startedItems.add(item);
    activeKeys.add(item.key);
  }

  @override
  Future<void> pause(String key) async {
    pausedKeys.add(key);
    activeKeys.remove(key);
  }

  @override
  Future<void> deleteFiles(DownloadItem item) async {
    deletedItems.add(item);
    activeKeys.remove(item.key);
  }

  void emitUpdate(DownloadItem item) {
    _controller.add(item);
  }

  @override
  void dispose() {
    _controller.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBox<Map> fakeBox;
  late DownloadStore store;
  late FakeDownloadService service;
  late DownloadsBloc bloc;

  setUp(() {
    fakeBox = FakeBox<Map>();
    store = DownloadStore(box: fakeBox);
    service = FakeDownloadService();
    bloc = DownloadsBloc(store: store, service: service);
  });

  tearDown(() {
    bloc.close();
    service.dispose();
  });

  DownloadItem makeItem(String id, {DownloadStatus status = DownloadStatus.completed}) {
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
      receivedBytes: status == DownloadStatus.completed ? 1000 : 0,
      status: status,
      url: 'https://example.com/stream/$id',
    );
  }

  test('loads empty state initially and emits loaded state', () async {
    bloc.add(const DownloadsLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(bloc.state.status, DownloadsStatus.loaded);
    expect(bloc.state.items, isEmpty);
  });

  test('reconciles stuck downloading items to pending on load and auto-resumes', () async {
    final stuckItem = makeItem('stuck1', status: DownloadStatus.downloading);
    await store.save(stuckItem);

    bloc.add(const DownloadsLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(bloc.state.status, DownloadsStatus.loaded);
    expect(bloc.state.items.length, 1);
    expect(bloc.state.items.first.status, DownloadStatus.pending);
    expect(bloc.state.items.first.receivedBytes, 0);
    expect(service.startedItems.map((i) => i.key), contains(stuckItem.key));
  });

  test('dispatches download item request and starts service', () async {
    const request = DownloadRequest(
      videoId: 'v123',
      title: 'New Video',
      author: 'Creator',
      thumbnailUrl: 'https://example.com/v123.jpg',
      type: DownloadType.video,
      format: DownloadFormatSnapshot(
        qualityLabel: '1080p',
        fileExtension: 'mp4',
        url: 'https://example.com/stream/v123',
        sizeBytes: 5000,
        itag: 137,
      ),
      audioFormat: DownloadFormatSnapshot(
        qualityLabel: '128kbps',
        fileExtension: 'm4a',
        url: 'https://example.com/audio/v123',
        sizeBytes: 500,
        itag: 140,
      ),
    );

    bloc.add(const DownloadsItemRequested(request));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(bloc.state.items.length, 1);
    expect(bloc.state.items.first.videoId, 'v123');
    expect(bloc.state.items.first.status, DownloadStatus.pending);
    expect(bloc.state.items.first.totalBytes, 5500);
    expect(bloc.state.items.first.needsMux, isTrue);
    expect(bloc.state.items.first.audioItag, 140);
    expect(service.startedItems.length, 1);
    expect(service.startedItems.first.videoId, 'v123');
  });

  test('ignores duplicate download request when already downloading or completed', () async {
    const request = DownloadRequest(
      videoId: 'v123',
      title: 'New Video',
      author: 'Creator',
      thumbnailUrl: 'https://example.com/v123.jpg',
      type: DownloadType.video,
      format: DownloadFormatSnapshot(
        qualityLabel: '1080p',
        fileExtension: 'mp4',
        url: 'https://example.com/stream/v123',
        sizeBytes: 5000,
      ),
    );

    bloc.add(const DownloadsItemRequested(request));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state.items.length, 1);

    // Re-request same format
    bloc.add(const DownloadsItemRequested(request));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state.items.length, 1);
    expect(service.startedItems.length, 1);
  });

  test('restarting a failed download replaces the entry instead of duplicating', () async {
    final failed = makeItem('v1', status: DownloadStatus.failed);
    await store.save(failed);
    bloc.add(const DownloadsLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state.items.length, 1);

    const request = DownloadRequest(
      videoId: 'v1',
      title: 'Video v1',
      author: 'Author v1',
      thumbnailUrl: 'https://example.com/v1.jpg',
      type: DownloadType.video,
      format: DownloadFormatSnapshot(
        qualityLabel: '720p',
        fileExtension: 'mp4',
        url: 'https://example.com/stream/v1',
        sizeBytes: 1000,
      ),
    );
    bloc.add(const DownloadsItemRequested(request));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(bloc.state.items.length, 1);
    expect(bloc.state.items.first.status, DownloadStatus.pending);
    expect(service.startedItems.length, 1);
  });

  test('updates state when service emits download progress', () async {
    final item = makeItem('v1', status: DownloadStatus.pending);
    await store.save(item);
    bloc.add(const DownloadsLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final updated = item.copyWith(receivedBytes: 500, status: DownloadStatus.downloading);
    service.emitUpdate(updated);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(bloc.state.items.first.receivedBytes, 500);
    expect(bloc.state.items.first.status, DownloadStatus.downloading);
  });

  test('pauses download and forwards to service', () async {
    final item = makeItem('v1', status: DownloadStatus.downloading);
    await store.save(item);
    bloc.add(const DownloadsLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    bloc.add(DownloadsPauseRequested(item.key));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(service.pausedKeys, contains(item.key));
  });

  test('resumes a paused download via DownloadsResumeRequested', () async {
    final paused = makeItem('v1', status: DownloadStatus.paused);
    await store.save(paused);
    bloc.add(const DownloadsLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 50));

    bloc.add(DownloadsResumeRequested(paused.key));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(bloc.state.items.first.status, DownloadStatus.pending);
    expect(service.startedItems.map((i) => i.key), contains(paused.key));
  });

  test('deletes download and removes from store and state', () async {
    final item = makeItem('v1', status: DownloadStatus.completed);
    await store.save(item);
    bloc.add(const DownloadsLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state.items.length, 1);

    bloc.add(DownloadsDeleteRequested(item.key));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(bloc.state.items, isEmpty);
    expect(store.byKey(item.key), isNull);
    expect(service.deletedItems.map((i) => i.key), contains(item.key));
  });
}
