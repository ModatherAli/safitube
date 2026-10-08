import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:ffmpeg_kit_flutter_new/statistics.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/network/youtube_http.dart';
import 'download_paths.dart';
import 'download_store.dart';
import '../../core/errors/download_errors.dart';
import '../../domain/entities/download.dart';

/// Freshly resolved signed stream URLs for a video.
class ResolvedStreams {
  const ResolvedStreams({required this.videoUrl, required this.audioUrl});

  /// Primary stream URL (muxed, video-only or audio-only).
  final String videoUrl;

  /// Paired audio-only stream URL, or '' when the primary stream carries
  /// its own audio.
  final String audioUrl;
}

/// Re-resolves fresh signed googlevideo URLs by itag. Stored URLs expire
/// within hours, so every (re)start refreshes them when possible.
abstract interface class StreamUrlResolver {
  Future<ResolvedStreams> resolve({
    required String videoId,
    required int videoItag,
    required int audioItag,
  });
}

/// Performs HTTP downloads of video/audio files with progress reporting,
/// byte-level resume, a bounded FIFO queue and optional FFmpeg muxing of a
/// video-only stream with its paired audio stream.
///
/// The app-scoped instance is registered in the DI container so transfers
/// survive screen navigation. In tests, construct a custom instance with an
/// injected [http.Client] and base dir.
class DownloadService {
  DownloadService({
    http.Client? client,
    StreamUrlResolver? urlResolver,
    int maxConcurrent = 2,
    int maxAutoRetries = 2,
  }) : _client = client ?? http.Client(),
       _streamResolver = urlResolver,
       _maxConcurrent = maxConcurrent < 1 ? 1 : maxConcurrent,
       _maxAutoRetries = maxAutoRetries < 0 ? 0 : maxAutoRetries;

  final http.Client _client;
  final StreamUrlResolver? _streamResolver;
  final int _maxConcurrent;
  final int _maxAutoRetries;

  final _updates = StreamController<DownloadItem>.broadcast();
  final Map<String, _ActiveDownload> _active = {};
  final List<DownloadItem> _queue = [];

  /// Emits an item whenever its progress/state changes.
  Stream<DownloadItem> get updates => _updates.stream;

  bool isActive(String key) =>
      _active.containsKey(key) || _queue.any((e) => e.key == key);

  Set<String> get activeKeys =>
      {..._active.keys, ..._queue.map((e) => e.key)};

  /// Number of in-flight (transferring/merging) + queued downloads.
  int get busyCount => _active.length + _queue.length;

  /// Queues [item] for download (resuming its partial files if any).
  /// [item.filePath] is a relative file name resolved inside the downloads
  /// directory.
  Future<void> start(DownloadItem item) async {
    if (_active.containsKey(item.key)) return;
    if (_queue.any((e) => e.key == item.key)) return;
    if (item.status == DownloadStatus.completed) return;
    if (item.status == DownloadStatus.merging) return;

    final queued = item.copyWith(
      status: DownloadStatus.pending,
      clearError: true,
      speedBytesPerSec: 0,
      etaSeconds: null,
    );
    _queue.add(queued);
    _emit(queued, save: true);
    _pump();
  }

  /// Gracefully stops the download for [key], keeping its partial files so
  /// a later [start] resumes from the received bytes.
  Future<void> pause(String key) => _stop(key, deleteParts: false);

  /// Stops the download for [key] and deletes its partial files.
  Future<void> cancel(String key) => _stop(key, deleteParts: true);

  Future<void> _stop(String key, {required bool deleteParts}) async {
    // Queued but not yet started: mark paused so it doesn't stay stuck as
    // "pending" forever.
    DownloadItem? queued;
    for (final e in _queue) {
      if (e.key == key) {
        queued = e;
        break;
      }
    }
    if (queued != null) {
      _queue.remove(queued);
      _pump();
      _emit(
        queued.copyWith(
          status: DownloadStatus.paused,
          speedBytesPerSec: 0,
          etaSeconds: null,
          clearError: true,
        ),
        save: true,
      );
      return;
    }

    final active = _active.remove(key);
    if (active != null) {
      active.cancelRequested = true;
      await active.subscription?.cancel();
      final sink = active.sink;
      active.sink = null;
      try {
        await sink?.flush();
        await sink?.close();
      } catch (_) {}
      final sessionId = active.ffmpegSessionId;
      if (sessionId != null) {
        try {
          await FFmpegKit.cancel(sessionId);
        } catch (e) {
          YoutubeHttp.log('DownloadService', 'ffmpeg cancel failed: $e');
        }
      }
      // Unblock the suspended transfer loop.
      active.transferCompleter?.complete();
    }

    if (active == null) return;

    if (deleteParts) {
      try {
        final dir = await DownloadsPaths.directory();
        for (final suffix in const ['.part', '.v.part', '.a.part']) {
          final part = File(p.join(dir.path, '${active.item.filePath}$suffix'));
          if (await part.exists()) await part.delete();
        }
      } catch (e) {
        YoutubeHttp.log('DownloadService', 'stop cleanup failed: $e');
      }
    }

    final updated = active.item.copyWith(
      status: DownloadStatus.paused,
      speedBytesPerSec: 0,
      etaSeconds: null,
      clearError: true,
    );
    _emit(updated, save: true);
    _pump();
  }

  /// Deletes an item's target file and any partial files.
  Future<void> deleteFiles(DownloadItem item) async {
    await pause(item.key);
    try {
      final dir = await DownloadsPaths.directory();
      for (final name in <String>[
        item.filePath,
        '${item.filePath}.part',
        '${item.filePath}.v.part',
        '${item.filePath}.a.part',
      ]) {
        final file = File(p.join(dir.path, name));
        if (await file.exists()) await file.delete();
      }
    } catch (e) {
      YoutubeHttp.log('DownloadService', 'delete failed: $e');
    }
  }

  void _pump() {
    while (_active.length < _maxConcurrent && _queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      unawaited(_run(next));
    }
  }

  Future<void> _run(DownloadItem startItem) async {
    final active = _ActiveDownload(
      startItem.copyWith(
        status: DownloadStatus.downloading,
        clearError: true,
        speedBytesPerSec: 0,
        etaSeconds: null,
      ),
    );
    _active[startItem.key] = active;
    _emit(active.item, save: true);

    try {
      var attempt = 0;
      while (true) {
        try {
          await _attemptOnce(startItem, active);
          break;
        } catch (e) {
          if (active.cancelRequested) return;
          if (attempt < _maxAutoRetries && _isRetryable(e)) {
            attempt++;
            YoutubeHttp.log(
              'DownloadService',
              'retry $attempt/$_maxAutoRetries for ${startItem.key}: $e',
            );
            await Future.delayed(Duration(seconds: _backoffSeconds(attempt)));
            if (active.cancelRequested) return;
            continue;
          }
          rethrow;
        }
      }
    } catch (e) {
      await _fail(item: startItem, active: active, error: e);
    } finally {
      _pump();
    }
  }

  /// Exponential-ish backoff between automatic retries.
  static int _backoffSeconds(int attempt) => attempt <= 1 ? 2 : 6;

  /// Transient failures worth an automatic retry. 401/403 are included
  /// because the next attempt re-resolves fresh signed URLs first; user
  /// pause/cancel always wins over a retry.
  bool _isRetryable(Object error) {
    if (error is _StalledException) return true;
    if (error is TimeoutException) return true;
    final text = error.toString();
    return text.contains('SocketException') ||
        text.contains('ClientException') ||
        text.contains('Connection reset') ||
        text.contains('Connection closed') ||
        text.contains('HandshakeException') ||
        text.contains('HTTP 5') ||
        text.contains('HTTP 403') ||
        text.contains('HTTP 401');
  }

  Future<void> _attemptOnce(
    DownloadItem startItem,
    _ActiveDownload active,
  ) async {
    final dir = await DownloadsPaths.directory();
    await dir.create(recursive: true);

    final item = await _resolveFreshUrls(startItem, active);
    if (active.cancelRequested) return;
    active.item = item;

    final muxedPart = File(p.join(dir.path, '${item.filePath}.part'));
    final videoPart = File(p.join(dir.path, '${item.filePath}.v.part'));
    final audioPart = File(p.join(dir.path, '${item.filePath}.a.part'));
    final target = File(p.join(dir.path, item.filePath));

    final twoStream = item.audioUrl.isNotEmpty;

    final tracker = _SpeedTracker();
    var baseBytes = 0;

    // Total size across streams; falls back to the persisted estimate.
    var total = item.totalBytes;

    void updateProgress(int received) {
      final speed = tracker.sample(received);
      int? eta;
      if (speed > 0 && total > received) {
        eta = ((total - received) / speed).ceil();
      }
      active.item = active.item.copyWith(
        receivedBytes: received,
        totalBytes: total,
        speedBytesPerSec: speed,
        etaSeconds: eta,
      );
      _emit(active.item);
    }

    Future<void> transfer(String url, File part) async {
      await _transferStream(
        url: url,
        partFile: part,
        active: active,
        onProgress: (streamReceived) =>
            updateProgress(baseBytes + streamReceived),
      );
      baseBytes = await _partLength(part);
    }

    if (twoStream) {
      // Video stream first, then its paired audio stream.
      await transfer(item.url, videoPart);
      if (active.cancelRequested) return;
      await transfer(item.audioUrl, audioPart);
      if (active.cancelRequested) return;
      total = await _partLength(videoPart) + await _partLength(audioPart);
    } else {
      await transfer(item.url, muxedPart);
      if (active.cancelRequested) return;
      total = await _partLength(muxedPart);
    }

    if (twoStream) {
      await _mergeStreams(
        videoPart: videoPart,
        audioPart: audioPart,
        target: target,
        totalBytes: total,
        active: active,
      );
      if (active.cancelRequested) return;
      // Merged successfully; remove the intermediate streams.
      for (final part in [videoPart, audioPart]) {
        if (await part.exists()) await part.delete();
      }
    } else {
      if (await target.exists()) await target.delete();
      await muxedPart.rename(target.path);
    }

    _active.remove(item.key);
    active.item = active.item.copyWith(
      receivedBytes: total > 0 ? total : (await target.length()),
      totalBytes: total > 0 ? total : (await target.length()),
      status: DownloadStatus.completed,
      error: null,
      completedAt: DateTime.now(),
      speedBytesPerSec: 0,
      etaSeconds: null,
    );
    _emit(active.item, save: true);
  }

  /// Transfers [url] into [partFile], resuming from its current length via a
  /// HTTP range request. Returns the number of bytes held by the part file.
  Future<int> _transferStream({
    required String url,
    required File partFile,
    required _ActiveDownload active,
    required void Function(int received) onProgress,
  }) async {
    var startOffset = await _partLength(partFile);

    final request = http.Request('GET', Uri.parse(url))
      ..headers['User-Agent'] = _userAgent;
    if (startOffset > 0) {
      request.headers['Range'] = 'bytes=$startOffset-';
    }

    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 30));

    // 416 = the part already holds the whole resource (e.g. resuming a
    // stream that was fully downloaded before the app was killed).
    if (streamed.statusCode == 416) {
      await streamed.stream.drain<void>();
      return startOffset;
    }

    if (startOffset > 0 && streamed.statusCode != 206) {
      // Server ignored the range request; start over.
      startOffset = 0;
    }
    if (streamed.statusCode != 200 && streamed.statusCode != 206) {
      throw HttpException('HTTP ${streamed.statusCode}', uri: request.url);
    }

    final sink = partFile.openWrite(
      mode: startOffset > 0 ? FileMode.append : FileMode.write,
    );
    active.sink = sink;

    var received = startOffset;
    var lastEmit = DateTime.now();
    final completer = Completer<void>();
    active.transferCompleter = completer;
    // Watchdog: fail when no bytes arrive for 60s (stalled connection).
    Timer? stallTimer;

    late final StreamSubscription<List<int>> sub;
    sub = streamed.stream.listen(
      (chunk) {
        received += chunk.length;
        sink.add(chunk);
        stallTimer?.cancel();
        stallTimer = Timer(const Duration(seconds: 60), () {
          sub.cancel();
          if (!completer.isCompleted) {
            completer.completeError(
              const _StalledException(),
              StackTrace.current,
            );
          }
        });

        final now = DateTime.now();
        if (now.difference(lastEmit) >
            const Duration(milliseconds: 150)) {
          lastEmit = now;
          onProgress(received);
        }
      },
      onError: (Object e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );
    active.subscription = sub;

    try {
      await completer.future;
    } finally {
      stallTimer?.cancel();
      if (identical(active.transferCompleter, completer)) {
        active.transferCompleter = null;
      }
      try {
        await sink.flush();
        await sink.close();
      } catch (_) {}
      if (identical(active.sink, sink)) active.sink = null;
      await active.subscription?.cancel();
      active.subscription = null;
    }

    final length = await _partLength(partFile);
    onProgress(length);
    return length;
  }

  /// Muxes the downloaded video+audio streams into [target] with FFmpeg
  /// (stream copy, no re-encode).
  Future<void> _mergeStreams({
    required File videoPart,
    required File audioPart,
    required File target,
    required int totalBytes,
    required _ActiveDownload active,
  }) async {
    active.item = active.item.copyWith(
      status: DownloadStatus.merging,
      speedBytesPerSec: 0,
      etaSeconds: null,
    );
    _emit(active.item, save: true);

    if (await target.exists()) await target.delete();

    final command =
        '-y -i "${videoPart.path}" -i "${audioPart.path}" '
        '-c copy -movflags +faststart "${target.path}"';

    final completer = Completer<ReturnCode?>();
    final session = await FFmpegKit.executeAsync(
      command,
      (s) => completer.complete(s.getReturnCode()),
      null,
      (Statistics stats) {
        if (totalBytes <= 0) return;
        final merged = stats.getSize();
        if (merged <= 0) return;
        final received = (totalBytes *
                (merged / totalBytes).clamp(0.0, 1.0))
            .round();
        active.item = active.item.copyWith(receivedBytes: received);
        _emit(active.item);
      },
    );
    final sessionId = session.getSessionId();
    if (sessionId != null) active.ffmpegSessionId = sessionId;

    final returnCode = await completer.future;
    active.ffmpegSessionId = null;

    if (active.cancelRequested) return;
    if (!ReturnCode.isSuccess(returnCode)) {
      if (await target.exists()) await target.delete();
      throw Exception(
        ReturnCode.isCancel(returnCode)
            ? 'Merge cancelled'
            : 'FFmpeg merge failed (${returnCode?.getValue()})',
      );
    }
  }

  /// Refreshes the signed stream URLs for [item] when itags are known so
  /// retries never replay an expired URL.
  Future<DownloadItem> _resolveFreshUrls(
    DownloadItem item,
    _ActiveDownload active,
  ) async {
    final resolver = _streamResolver;
    if (resolver == null || item.videoItag == 0) return item;
    try {
      final streams = await resolver
          .resolve(
            videoId: item.videoId,
            videoItag: item.videoItag,
            audioItag: item.audioItag,
          )
          .timeout(const Duration(seconds: 20));
      if (streams.videoUrl.isEmpty) return item;
      return item.copyWith(
        url: streams.videoUrl,
        audioUrl: streams.audioUrl,
      );
    } catch (e) {
      YoutubeHttp.log('DownloadService', 'URL re-resolve failed, using stored: $e');
      return item;
    }
  }

  Future<int> _partLength(File file) async =>
      await file.exists() ? await file.length() : 0;

  Future<void> _fail({
    required DownloadItem item,
    required _ActiveDownload active,
    required Object error,
  }) async {
    if (active.cancelRequested) return; // already paused/cancelled
    YoutubeHttp.log('DownloadService', 'Failed ${item.key}: $error');
    _active.remove(item.key);
    final stalled = error is _StalledException;
    active.item = active.item.copyWith(
      status: DownloadStatus.failed,
      error: stalled
          ? 'Connection stalled — check your network and retry.'
          : friendlyDownloadError(error),
      speedBytesPerSec: 0,
      etaSeconds: null,
    );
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
      YoutubeHttp.log('DownloadService', 'persist failed: $e');
    }
  }

  void dispose() {
    for (final key in _active.keys.toList()) {
      _stop(key, deleteParts: false);
    }
    _queue.clear();
    _updates.close();
    _client.close();
  }
}

class _StalledException implements Exception {
  const _StalledException();

  @override
  String toString() => 'Connection stalled';
}

class _ActiveDownload {
  _ActiveDownload(this.item);
  DownloadItem item;
  StreamSubscription<List<int>>? subscription;
  IOSink? sink;

  /// Completer of the in-flight transfer loop; completed by [_stop] so a
  /// cancelled subscription doesn't leave the loop suspended forever.
  Completer<void>? transferCompleter;
  int? ffmpegSessionId;
  bool cancelRequested = false;
}

class _SpeedTracker {
  DateTime _last = DateTime.now();
  int _lastBytes = 0;
  int _speed = 0;

  int sample(int received) {
    final now = DateTime.now();
    final dt = now.difference(_last).inMilliseconds;
    if (dt >= 500) {
      final bytes = received - _lastBytes;
      _speed = dt > 0 ? (bytes * 1000 / dt).round() : 0;
      _last = now;
      _lastBytes = received;
    }
    return _speed;
  }
}

const _userAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
