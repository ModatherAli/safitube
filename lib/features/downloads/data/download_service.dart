import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'download_paths.dart';
import 'download_store.dart';
import 'models/download_item.dart';

/// Performs HTTP downloads of video/audio files with progress reporting.
///
/// A shared singleton ([instance]) is used so transfers survive screen
/// navigation. In tests, construct a custom instance with an injected
/// [http.Client] and base dir.
class DownloadService {
  DownloadService({http.Client? client}) : _client = client ?? http.Client();

  static final DownloadService instance = DownloadService();

  final http.Client _client;

  final _updates = StreamController<DownloadItem>.broadcast();
  final Map<String, _ActiveDownload> _active = {};

  /// Emits an item whenever its progress/state changes.
  Stream<DownloadItem> get updates => _updates.stream;

  bool isActive(String key) => _active.containsKey(key);

  Set<String> get activeKeys => _active.keys.toSet();

  /// Starts (or resumes) downloading [item]. [item.filePath] is a relative
  /// file name resolved inside the downloads directory.
  Future<void> start(DownloadItem item) async {
    if (_active.containsKey(item.key)) return;
    if (item.status == DownloadStatus.completed) return;

    final active = _ActiveDownload(item);
    _active[item.key] = active;
    _emit(active.item, save: true);

    try {
      final dir = await DownloadsPaths.directory();
      final target = File(p.join(dir.path, item.filePath));
      final partFile = File(p.join(dir.path, '${item.filePath}.part'));
      await target.parent.create(recursive: true);
      if (await partFile.exists()) await partFile.delete();

      final request = http.Request('GET', Uri.parse(item.url));
      request.headers['User-Agent'] = _userAgent;

      final streamed = await _client.send(request);
      if (streamed.statusCode != 200) {
        throw HttpException('HTTP ${streamed.statusCode}', uri: request.url);
      }

      final total = streamed.contentLength != null && streamed.contentLength! > 0
          ? streamed.contentLength!
          : item.totalBytes;

      final sink = partFile.openWrite();
      var received = 0;
      var lastEmit = DateTime.now();

      final sub = streamed.stream.listen(
        (chunk) {
          received += chunk.length;
          sink.add(chunk);

          final now = DateTime.now();
          if (now.difference(lastEmit) > const Duration(milliseconds: 150)) {
            lastEmit = now;
            active.item = active.item.copyWith(receivedBytes: received, totalBytes: total);
            _emit(active.item);
          }
        },
        onError: (Object e) async {
          try {
            await sink.close();
          } catch (_) {}
          await _fail(item, active, '$e');
        },
        onDone: () async {
          try {
            await sink.flush();
            await sink.close();
            received = await partFile.length();
            if (await target.exists()) await target.delete();
            await partFile.rename(target.path);
            _active.remove(item.key);
            active.item = active.item.copyWith(
              receivedBytes: received,
              status: DownloadStatus.completed,
              error: null,
              completedAt: DateTime.now(),
            );
            _emit(active.item, save: true);
          } catch (e) {
            await _fail(item, active, '$e');
          }
        },
        cancelOnError: false,
      );

      active.subscription = sub;
    } catch (e) {
      await _fail(item, active, '$e');
    }
  }

  /// Cancels an active download, deleting the partial file and returning the
  /// item to a pending state so it can be retried.
  Future<void> cancel(String key) async {
    final active = _active.remove(key);
    if (active == null) return;

    await active.subscription?.cancel();
    try {
      final dir = await DownloadsPaths.directory();
      final part = File(p.join(dir.path, '${active.item.filePath}.part'));
      if (await part.exists()) await part.delete();
    } catch (e) {
      debugPrint('[DownloadService] cancel cleanup failed: $e');
    }

    final updated = active.item.copyWith(
      status: DownloadStatus.pending,
      receivedBytes: 0,
      error: null,
    );
    _emit(updated, save: true);
  }

  /// Deletes an item's target file (and any partial file).
  Future<void> deleteFiles(DownloadItem item) async {
    await cancel(item.key);
    try {
      final dir = await DownloadsPaths.directory();
      final target = File(p.join(dir.path, item.filePath));
      if (await target.exists()) await target.delete();
    } catch (e) {
      debugPrint('[DownloadService] delete failed: $e');
    }
  }

  Future<void> _fail(DownloadItem item, _ActiveDownload active, String error) async {
    debugPrint('[DownloadService] Failed ${item.key}: $error');
    _active.remove(item.key);
    active.item = active.item.copyWith(status: DownloadStatus.failed, error: error);
    _emit(active.item, save: true);
  }

  void _emit(DownloadItem item, {bool save = false}) {
    if (!_updates.isClosed) {
      _updates.add(item);
    }
    if (save) {
      unawaited(_persist(item));
    }
  }

  Future<void> _persist(DownloadItem item) async {
    try {
      await DownloadStore().save(item);
    } catch (e) {
      debugPrint('[DownloadService] persist failed: $e');
    }
  }

  void dispose() {
    _updates.close();
    _client.close();
  }
}

const _userAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

class _ActiveDownload {
  _ActiveDownload(this.item);
  DownloadItem item;
  StreamSubscription<List<int>>? subscription;
}
