import 'dart:async';
import 'dart:io';

import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/models/video_detail.dart';
import '../data/player_settings_store.dart';

class VideoPlayerWidget extends StatefulWidget {
  const VideoPlayerWidget({
    super.key,
    this.streamUrl = '',
    this.filePath,
    this.formats = const [],
  });

  /// Network stream URL (ignored when [filePath] is set).
  final String streamUrl;

  /// Local file path for offline playback.
  final String? filePath;

  /// Streams available for quality switching (network playback only).
  final List<DownloadFormat> formats;

  @override
  VideoPlayerWidgetState createState() => VideoPlayerWidgetState();
}

/// Public so parents holding [VideoPlayerWidget.playerKey] can call
/// [pause] when the widget is covered by another route.
class VideoPlayerWidgetState extends State<VideoPlayerWidget> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  String? _error;

  late String _currentUrl;

  /// Current quality label shown in the on-screen chip ("Auto" = default).
  String _qualityLabel = 'Auto';

  /// Last seek delta from a double-tap (-10 / 10 seconds) for the overlay.
  int? _seekDelta;
  Timer? _seekTimer;

  bool _ended = false;
  bool _wasFullScreen = false;

  /// Monotonic counter invalidating in-flight initializations: a stale
  /// `_initialize` completion never touches the current controllers.
  int _initGeneration = 0;

  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.streamUrl;
    _initialize();
  }

  @override
  void didUpdateWidget(VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final urlChanged =
        widget.filePath == null &&
        oldWidget.filePath == null &&
        oldWidget.streamUrl != widget.streamUrl;
    final fileChanged = widget.filePath != null && widget.filePath != oldWidget.filePath;
    if (urlChanged || fileChanged) {
      _dispose(keepWakelock: false);
      _currentUrl = widget.streamUrl;
      _qualityLabel = 'Auto';
      _initialize();
    }
  }

  Future<void> _initialize() async {
    final generation = ++_initGeneration;
    setState(() {
      _error = null;
      _ended = false;
    });
    final theme = Theme.of(context);
    try {
      final videoController = widget.filePath != null && widget.filePath!.isNotEmpty
          ? VideoPlayerController.file(File(widget.filePath!))
          : VideoPlayerController.networkUrl(Uri.parse(_currentUrl));
      await videoController.initialize();
      if (generation != _initGeneration || !mounted) {
        await videoController.dispose();
        return;
      }
      videoController.addListener(_onVideoUpdate);

      final chewie = ChewieController(
        videoPlayerController: videoController,
        autoPlay: false,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
        allowPlaybackSpeedChanging: true,
        playbackSpeeds: PlayerSettingsStore.kPlaybackSpeeds,
        additionalOptions: widget.formats.isEmpty ? null : _qualityOptions,
        materialProgressColors: ChewieProgressColors(
          playedColor: theme.colorScheme.primary,
          handleColor: theme.colorScheme.primary,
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
        errorBuilder: (context, message) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, color: Colors.white, size: 36),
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
      chewie.addListener(_onChewieChange);
      if (generation != _initGeneration || !mounted) {
        chewie
          ..removeListener(_onChewieChange)
          ..dispose();
        await videoController.dispose();
        return;
      }
      setState(() {
        _videoController = videoController;
        _chewieController = chewie;
      });

      // Restore the persisted playback speed.
      final speed = PlayerSettingsStore.nearestSupported(PlayerSettingsStore.playbackSpeed());
      await videoController.setPlaybackSpeed(speed);
    } catch (e) {
      debugPrint('[VideoPlayerWidget] Failed to initialize: $e');
      if (!mounted || generation != _initGeneration) return;
      setState(() => _error = e.toString());
    }
  }

  /// Listens for the video reaching its end (used for the replay overlay) and
  /// keeps the wakelock in sync with actual playback.
  void _onVideoUpdate() {
    final v = _videoController?.value;
    if (v == null) return;
    final ended = v.duration > Duration.zero && v.position >= v.duration && !v.isPlaying;
    if (ended != _ended && mounted) {
      setState(() => _ended = ended);
    }
    if (v.isPlaying != _playing) {
      _playing = v.isPlaying;
      // Keep the screen awake only while the video is actually playing.
      if (_playing) {
        WakelockPlus.enable();
      } else {
        WakelockPlus.disable();
      }
    }
  }

  /// Applies an immersive UI mode while Chewie is fullscreen.
  void _onChewieChange() {
    final chewie = _chewieController;
    if (chewie == null) return;
    final fullScreen = chewie.isFullScreen;
    if (fullScreen == _wasFullScreen) return;
    _wasFullScreen = fullScreen;
    if (fullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  void _dispose({bool keepWakelock = false}) {
    _initGeneration++; // invalidate any in-flight _initialize
    _chewieController?.removeListener(_onChewieChange);
    _chewieController?.dispose();
    _videoController?.removeListener(_onVideoUpdate);
    _videoController?.dispose();
    _chewieController = null;
    _videoController = null;
    _seekTimer?.cancel();
    if (!keepWakelock) WakelockPlus.disable();
  }

  /// Pauses playback (e.g. when the screen is covered by a related video or
  /// the app goes to the background).
  void pause() {
    _videoController?.pause();
  }

  @override
  void dispose() {
    // Reset system UI / orientation state if we left a fullscreen session.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Quality switching
  // ─────────────────────────────────────────────────────────────────────────

  List<OptionItem> _qualityOptions(BuildContext context) {
    final formats = widget.formats.where((f) => !f.isAudioOnly).toList();
    return formats.map((f) {
      return OptionItem(
        title: f.qualityLabel,
        iconData: Icons.high_quality_rounded,
        onTap: (ctx) => _switchQuality(f),
      );
    }).toList();
  }

  Future<void> _switchQuality(DownloadFormat format) async {
    if (format.url == _currentUrl) return;

    final video = _videoController;
    final position = video?.value.position;
    final wasPlaying = video?.value.isPlaying ?? false;

    setState(() => _qualityLabel = format.qualityLabel);
    _dispose(keepWakelock: true);
    _currentUrl = format.url;
    await _initialize();
    await _restore(position, wasPlaying);
  }

  /// Restores playback position + playing state after a quality switch.
  Future<void> _restore(Duration? position, bool play) async {
    final video = _videoController;
    if (video == null || !video.value.isInitialized) return;
    if (position != null && position > Duration.zero) {
      await video.seekTo(position);
    }
    if (play) {
      await video.play();
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Double-tap seek (+10s on the right, -10s on the left)
  // ─────────────────────────────────────────────────────────────────────────

  void _onDoubleTapDown(TapDownDetails details, Size size) {
    final video = _videoController;
    if (video == null || !video.value.isInitialized || size.width <= 0) return;

    final forward = details.localPosition.dx > size.width / 2;
    final target =
        video.value.position +
        (forward ? const Duration(seconds: 10) : const Duration(seconds: -10));
    final clamped = target < Duration.zero
        ? Duration.zero
        : target > video.value.duration
        ? video.value.duration
        : target;
    video.seekTo(clamped);
    HapticFeedback.mediumImpact();

    setState(() => _seekDelta = forward ? 10 : -10);
    _seekTimer?.cancel();
    _seekTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _seekDelta = null);
    });
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Replay
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _replay() async {
    final video = _videoController;
    if (video == null) return;
    setState(() => _ended = false);
    await video.seekTo(Duration.zero);
    await video.play();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          color: Colors.black,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline_rounded, color: Colors.white70, size: 36),
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _initialize,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Retry stream'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_chewieController == null || _videoController == null) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: const ColoredBox(
          color: Colors.black,
          child: Center(
            child: SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
        ),
      );
    }

    final aspectRatio = _videoController!.value.aspectRatio == 0
        ? 16 / 9
        : _videoController!.value.aspectRatio;

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: [
              // Player with double-tap seek gestures.
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTapDown: (d) => _onDoubleTapDown(d, size),
                child: Chewie(controller: _chewieController!),
              ),

              // Quality / "HD" chip (top-right).
              Positioned(top: 8, right: 8, child: _QualityChip(label: _qualityLabel)),

              // Double-tap seek indicator.
              if (_seekDelta != null) Center(child: _SeekIndicator(delta: _seekDelta!)),

              // Replay overlay at end of playback.
              if (_ended)
                Positioned.fill(
                  child: Container(
                    color: Colors.black54,
                    child: Center(
                      child: TextButton.icon(
                        onPressed: _replay,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.black38,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        ),
                        icon: const Icon(Icons.replay_rounded, size: 26),
                        label: const Text(
                          'Replay',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Small translucent chip that shows the active quality in the player.
class _QualityChip extends StatelessWidget {
  const _QualityChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Animated seek indicator shown on double-tap (+10s / -10s).
class _SeekIndicator extends StatelessWidget {
  const _SeekIndicator({required this.delta});
  final int delta;

  @override
  Widget build(BuildContext context) {
    final forward = delta > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            forward ? Icons.forward_10_rounded : Icons.replay_10_rounded,
            color: Colors.white,
            size: 26,
          ),
          const SizedBox(width: 6),
          Text(
            '${forward ? '+' : '-'}10s',
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
