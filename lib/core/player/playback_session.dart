import 'dart:async';
import 'dart:io';

import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../di/injector.dart';
import '../network/youtube_http.dart';
import '../errors/app_failure.dart';
import '../theme/app_theme.dart';
import '../../domain/entities/video.dart';
import '../../domain/entities/watch_progress.dart';
import '../../domain/repositories/player_settings_repository.dart';
import '../../domain/repositories/watch_progress_repository.dart';
import 'player_overlay.dart';

enum PlaybackStatus { idle, loading, ready, failed }

/// App-scoped playback: one shared pair of video/chewie controllers no
/// matter which screen (or mini-player) is displaying the video.
///
/// Owns quality switching, resume-position persistence, playback-speed
/// persistence and the wakelock. The route lifecycle only affects
/// visibility: popping the player screen calls [minimize] and playback
/// continues; [stop] (mini-player close) is the only full teardown.
class PlaybackSession extends ChangeNotifier with WidgetsBindingObserver {
  PlaybackSession({
    PlayerSettingsRepository? settings,
    WatchProgressRepository? progress,
  }) : _settings = settings ?? getIt<PlayerSettingsRepository>(),
       _progress = progress ?? getIt<WatchProgressRepository>() {
    WidgetsBinding.instance.addObserver(this);
  }

  final PlayerSettingsRepository _settings;
  final WatchProgressRepository _progress;

  VideoPlayerController? _video;
  ChewieController? _chewie;

  /// Monotonic counter invalidating in-flight initializations (quality
  /// switches, rapid video changes).
  int _generation = 0;
  bool _disposed = false;

  PlaybackStatus status = PlaybackStatus.idle;
  String? videoId;
  String? title;
  String? author;
  String? thumbnailUrl;
  String? errorMessage;

  /// True when the player route is closed but playback continues in the
  /// mini-player.
  bool minimized = false;

  /// Quality label of the current stream ("Auto" = default pick).
  String qualityLabel = 'Auto';

  /// True when playback reached the end (drives the replay overlay).
  bool ended = false;

  // Load parameters of the current (or last attempted) item.
  String? _streamUrl;
  String? _filePath;
  List<DownloadFormat> _formats = const [];
  bool _autoPlay = true;

  // Progress persistence bookkeeping.
  DateTime _lastProgressWrite = DateTime.fromMillisecondsSinceEpoch(0);
  double _lastSpeed = 1.0;

  // Double-tap seek indicator state.
  int? seekDelta;
  Timer? _seekTimer;

  ChewieController? get chewie => _chewie;
  VideoPlayerController? get videoController => _video;
  List<DownloadFormat> get formats => _formats;

  bool get isActive => status != PlaybackStatus.idle;

  Duration get position => _video?.value.position ?? Duration.zero;

  // ─────────────────────────────────────────────────────────────────────────
  // Load / teardown
  // ─────────────────────────────────────────────────────────────────────────

  /// Loads the video with [id] for playback. Calling it again for a video
  /// that is already loaded is a no-op (the route rebinds to the running
  /// session — e.g. expanding the mini-player).
  Future<void> load({
    required String id,
    String? streamUrl,
    String? filePath,
    List<DownloadFormat> formats = const [],
    String? title,
    String? author,
    String? thumbnailUrl,
    bool autoPlay = true,
  }) async {
    assert(streamUrl != null || filePath != null,
        'Either a stream URL or a file path is required');
    if (videoId == id && status == PlaybackStatus.ready && _video != null) {
      minimized = false;
      notifyListeners();
      return;
    }

    await _persistProgress(force: true);
    videoId = id;
    this.title = title;
    this.author = author;
    this.thumbnailUrl = thumbnailUrl;
    _streamUrl = streamUrl;
    _filePath = filePath;
    _formats = formats;
    _autoPlay = autoPlay;
    qualityLabel = 'Auto';
    minimized = false;
    await _initialize();
  }

  Future<void> _initialize() async {
    final generation = ++_generation;
    status = PlaybackStatus.loading;
    ended = false;
    errorMessage = null;
    notifyListeners();

    try {
      final videoController = _filePath != null && _filePath!.isNotEmpty
          ? VideoPlayerController.file(File(_filePath!))
          : VideoPlayerController.networkUrl(Uri.parse(_streamUrl!));
      await videoController.initialize();
      if (generation != _generation || _disposed) {
        await videoController.dispose();
        return;
      }

      // Resume where the user left off (network playback only; local files
      // come from downloads the user manages explicitly).
      if (_filePath == null && videoId != null) {
        final saved = await _progress.get(videoId!);
        if (generation != _generation || _disposed) {
          await videoController.dispose();
          return;
        }
        if (saved != null && saved.isResumable) {
          await videoController.seekTo(saved.position);
        }
      }

      videoController.addListener(_onVideoUpdate);
      await videoController.setPlaybackSpeed(
        nearestSupportedPlaybackSpeed(_settings.playbackSpeed),
      );

      final chewie = ChewieController(
        videoPlayerController: videoController,
        autoPlay: _autoPlay,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
        allowPlaybackSpeedChanging: true,
        playbackSpeeds: kPlaybackSpeeds,
        additionalOptions:
            _formats.isEmpty ? null : (context) => _qualityOptions,
        materialProgressColors: ChewieProgressColors(
          playedColor: AppTheme.primary,
          handleColor: AppTheme.primary,
          bufferedColor: Colors.white30,
          backgroundColor: Colors.white12,
        ),
        aspectRatio: videoController.value.aspectRatio == 0
            ? 16 / 9
            : videoController.value.aspectRatio,
        // Auto-rotate to landscape in fullscreen, back to portrait after.
        deviceOrientationsOnEnterFullScreen: const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ],
        deviceOrientationsAfterFullScreen: const [DeviceOrientation.portraitUp],
        systemOverlaysAfterFullScreen: SystemUiOverlay.values,
        // Renders above the controls in normal AND fullscreen, giving the
        // double-tap seek and replay overlay parity in both modes.
        overlay: PlaybackOverlay(session: this),
        errorBuilder: (context, message) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 36,
                ),
                const SizedBox(height: 8),
                Text(
                  'Playback error: $message',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );

      _video = videoController;
      _chewie = chewie;
      _lastSpeed = videoController.value.playbackSpeed;
      status = PlaybackStatus.ready;
      notifyListeners();
    } catch (e) {
      YoutubeHttp.log('PlaybackSession', 'initialize($videoId): $e');
      if (generation != _generation || _disposed) return;
      status = PlaybackStatus.failed;
      errorMessage = AppFailure.from(e).message;
      notifyListeners();
    }
  }

  /// Re-runs initialization with the stored load parameters (retry button).
  Future<void> retry() => _initialize();

  /// Full teardown: persists progress and releases the players. Called from
  /// the mini-player close button (never on route pop).
  Future<void> stop() async {
    await _persistProgress(force: true);
    _teardown();
    status = PlaybackStatus.idle;
    videoId = null;
    title = null;
    author = null;
    thumbnailUrl = null;
    _streamUrl = null;
    _filePath = null;
    _formats = const [];
    minimized = false;
    notifyListeners();
  }

  void _teardown() {
    _generation++; // invalidate in-flight init
    _chewie?.dispose();
    _video?.removeListener(_onVideoUpdate);
    _video?.dispose();
    _chewie = null;
    _video = null;
    _seekTimer?.cancel();
    seekDelta = null;
    WakelockPlus.disable();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _teardown();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Playback controls
  // ─────────────────────────────────────────────────────────────────────────

  void pause() => _video?.pause();

  void play() => _video?.play();

  void togglePlayPause() {
    final video = _video;
    if (video == null) return;
    video.value.isPlaying ? video.pause() : video.play();
    notifyListeners();
  }

  Future<void> replay() async {
    final video = _video;
    if (video == null) return;
    ended = false;
    notifyListeners();
    await video.seekTo(Duration.zero);
    await video.play();
  }

  /// Seeks by [delta], clamped to the stream duration (double-tap seek).
  void seekBy(int seconds) {
    final video = _video;
    if (video == null || !video.value.isInitialized) return;

    final target = video.value.position + Duration(seconds: seconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : target > video.value.duration
        ? video.value.duration
        : target;
    video.seekTo(clamped);
    HapticFeedback.mediumImpact();

    seekDelta = seconds;
    notifyListeners();
    _seekTimer?.cancel();
    _seekTimer = Timer(const Duration(milliseconds: 800), () {
      seekDelta = null;
      notifyListeners();
    });
  }

  /// Called when the player route pops: playback keeps running in the
  /// mini-player.
  void minimize() {
    if (status != PlaybackStatus.ready) return;
    minimized = true;
    unawaited(_persistProgress(force: true));
    notifyListeners();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Quality switching
  // ─────────────────────────────────────────────────────────────────────────

  List<OptionItem> get _qualityOptions {
    return _formats.where((f) => !f.isAudioOnly).map((f) {
      return OptionItem(
        title: f.qualityLabel,
        iconData: Icons.high_quality_rounded,
        onTap: (ctx) => switchQuality(f),
      );
    }).toList();
  }

  Future<void> switchQuality(DownloadFormat format) async {
    if (format.url == _streamUrl) return;

    final video = _video;
    final position = video?.value.position;
    final wasPlaying = video?.value.isPlaying ?? false;

    qualityLabel = format.qualityLabel;
    _teardown();
    _streamUrl = format.url;
    _autoPlay = wasPlaying;

    status = PlaybackStatus.loading;
    notifyListeners();

    final generation = ++_generation;
    try {
      await _reinitWithPosition(position);
    } catch (e) {
      if (generation != _generation) return;
      status = PlaybackStatus.failed;
      errorMessage = AppFailure.from(e).message;
      notifyListeners();
      return;
    }
  }

  Future<void> _reinitWithPosition(Duration? position) async {
    // Re-run init, then seek to the captured position.
    await _initialize();
    final video = _video;
    if (video == null || !video.value.isInitialized) return;
    if (position != null && position > Duration.zero) {
      await video.seekTo(position);
    }
    if (_autoPlay) {
      await video.play();
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Video value listener: ended detection, wakelock, speed + progress persist
  // ─────────────────────────────────────────────────────────────────────────

  void _onVideoUpdate() {
    final v = _video?.value;
    if (v == null) return;

    final endedNow =
        v.duration > Duration.zero && v.position >= v.duration && !v.isPlaying;
    if (endedNow != ended) {
      ended = endedNow;
      if (endedNow && videoId != null && _filePath == null) {
        // Watched to the end — clear the resume position.
        unawaited(_progress.remove(videoId!));
      }
      notifyListeners();
    }

    // Keep the screen awake only while actually playing.
    WakelockPlus.toggle(enable: v.isPlaying);

    // Persist user-chosen playback speed (the previous implementation never
    // wrote the store, so speeds reset on every navigation).
    if (v.playbackSpeed != _lastSpeed) {
      _lastSpeed = v.playbackSpeed;
      unawaited(_settings.setPlaybackSpeed(v.playbackSpeed));
    }

    // Throttled watch-progress persistence.
    if (_filePath == null &&
        videoId != null &&
        v.position.inSeconds >= 5 &&
        DateTime.now().difference(_lastProgressWrite) >
            const Duration(seconds: 5)) {
      _lastProgressWrite = DateTime.now();
      unawaited(_persistProgress());
    }
  }

  Future<void> _persistProgress({bool force = false}) async {
    final video = _video;
    final id = videoId;
    if (video == null || id == null || _filePath != null) return;
    if (!force && !video.value.isInitialized) return;
    final position = video.value.position;
    final duration = video.value.duration;
    if (position.inSeconds < 5) return;
    if (duration > Duration.zero && position >= duration) return;

    try {
      await _progress.put(
        WatchProgress(
          videoId: id,
          position: position,
          duration: duration > Duration.zero ? duration : null,
          title: title ?? '',
          author: author ?? '',
          thumbnailUrl: thumbnailUrl ?? '',
          updatedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      YoutubeHttp.log('PlaybackSession', 'persistProgress: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // App lifecycle
  // ─────────────────────────────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pause when the app leaves the foreground. Note this also fires for
    // system dialogs; playback resumes with one tap.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      pause();
    }
  }
}

/// Helper so callers can schedule session work after the current frame
/// (used when binding bloc state to the session during build).
void schedulePlayback(VoidCallback fn) {
  WidgetsBinding.instance.addPostFrameCallback((_) => fn());
}
