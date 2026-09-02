import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../core/youtube/youtube_client.dart';
import 'models/video_detail.dart';

abstract class VideoRepository {
  Future<VideoDetail> getVideo(String videoId);
  Future<String> getWatchUrl(String videoId);
  Future<List<Video>> getRelatedVideos(String videoId);
}

class VideoFailure implements Exception {
  const VideoFailure(this.message);
  final String message;
  @override
  String toString() => 'VideoFailure: $message';
}

/// Maps low-level errors (youtube_explode exceptions, timeouts, socket
/// failures) to user-facing messages.
String friendlyVideoError(Object error) {
  if (error is VideoFailure) return error.message;
  if (error is TimeoutException) {
    return 'The request timed out. Check your connection and try again.';
  }
  final text = error.toString();
  if (text.contains('VideoUnavailableException')) {
    return 'This video is unavailable. It may have been removed or made private.';
  }
  if (text.contains('VideoUnplayableException')) {
    return 'This video cannot be played. It may be age-restricted, '
        'region-locked or require purchase.';
  }
  if (text.contains('SocketException') || text.contains('ClientException')) {
    return 'Network error — check your connection and try again.';
  }
  return 'Something went wrong while loading this video. Please try again.';
}

class YoutubeExplodeVideoRepository implements VideoRepository {
  YoutubeExplodeVideoRepository({YoutubeExplode? yt})
    : _yt = yt ?? YoutubeClient.instance;

  final YoutubeExplode _yt;

  static const _timeout = Duration(seconds: 20);
  static const _cacheTtl = Duration(hours: 4);
  static const _cacheCapacity = 30;

  /// Stream manifests keyed by videoId — reused between format listing and
  /// watch-URL resolution so the manifest is fetched once per video.
  final Map<String, ({StreamManifest manifest, DateTime at})> _manifests = {};

  /// Video metadata keyed by videoId — reused for related-video lookups.
  final Map<String, ({Video video, DateTime at})> _videos = {};

  Future<StreamManifest> _manifest(String videoId) async {
    final cached = _manifests[videoId];
    if (cached != null &&
        DateTime.now().difference(cached.at) < _cacheTtl) {
      return cached.manifest;
    }
    final manifest =
        await _yt.videos.streamsClient.getManifest(videoId).timeout(_timeout);
    if (_manifests.length >= _cacheCapacity) _manifests.clear();
    _manifests[videoId] = (manifest: manifest, at: DateTime.now());
    return manifest;
  }

  Future<Video> _video(String videoId) async {
    final cached = _videos[videoId];
    if (cached != null && DateTime.now().difference(cached.at) < _cacheTtl) {
      return cached.video;
    }
    final video = await _yt.videos.get(videoId).timeout(_timeout);
    if (_videos.length >= _cacheCapacity) _videos.clear();
    _videos[videoId] = (video: video, at: DateTime.now());
    return video;
  }

  @override
  Future<VideoDetail> getVideo(String videoId) async {
    try {
      final video = await _video(videoId);
      final detail = VideoDetail(
        videoId: video.id.value,
        title: video.title,
        author: video.author,
        channelId: video.channelId.value,
        channelTitle: video.author,
        description: video.description,
        viewCount: video.engagement.viewCount,
        likeCount: video.engagement.likeCount,
        publishDate: video.publishDate,
        uploadDate: video.uploadDate,
        duration: video.duration,
        thumbnailUrl: video.thumbnails.highResUrl.isNotEmpty
            ? video.thumbnails.highResUrl
            : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
        isLive: video.isLive,
        keywords: video.keywords,
        availableFormats: await _getFormats(videoId),
      );
      return detail;
    } catch (e) {
      debugPrint('[VideoRepository.getVideo] Failed for $videoId: $e');
      // Unavailable/deleted videos are surfaced as real failures instead of
      // a placeholder detail that looks like a working video.
      final text = e.toString();
      if (text.contains('VideoUnavailableException') ||
          text.contains('VideoUnplayableException')) {
        throw VideoFailure(friendlyVideoError(e));
      }
      // If full video details fail for other reasons (transient parsing or
      // network hiccups after partial success), return a graceful fallback.
      return VideoDetail(
        videoId: videoId,
        title: 'Video ($videoId)',
        author: 'YouTube',
        channelId: '',
        channelTitle: 'YouTube',
        description: '',
        viewCount: 0,
        likeCount: 0,
        publishDate: null,
        uploadDate: null,
        duration: null,
        thumbnailUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
        isLive: false,
        keywords: const [],
        availableFormats: await _getFormats(videoId),
      );
    }
  }

  /// Fetches the stream manifest and maps it to a flat list of
  /// [DownloadFormat]s (muxed + adaptive video + audio-only). Falls back to
  /// an empty list when the manifest can't be fetched.
  Future<List<DownloadFormat>> _getFormats(String videoId) async {
    try {
      final manifest = await _manifest(videoId);
      final formats = <DownloadFormat>[];

      for (final stream in manifest.muxed) {
        formats.add(_mapFormat(stream, hasAudio: true, isAudioOnly: false));
      }
      for (final stream in manifest.videoOnly) {
        formats.add(_mapFormat(stream, hasAudio: false, isAudioOnly: false));
      }
      for (final stream in manifest.audioOnly) {
        formats.add(_mapFormat(stream, hasAudio: true, isAudioOnly: true));
      }

      return formats;
    } catch (e) {
      debugPrint('[VideoRepository.getFormats] Failed for $videoId: $e');
      return const [];
    }
  }

  DownloadFormat _mapFormat(
    StreamInfo stream, {
    required bool hasAudio,
    required bool isAudioOnly,
  }) {
    int? width;
    int? height;
    int? framerate;
    String qualityLabel = isAudioOnly ? _audioLabel(stream) : '';

    if (stream is VideoStreamInfo) {
      width = stream.videoResolution.width;
      height = stream.videoResolution.height;
      framerate = stream.framerate.framesPerSecond.round();
      final base = stream.videoQuality.qualityString;
      qualityLabel = framerate > 30 ? '${base}p$framerate' : base;
    }

    final size = stream.size.totalBytes;
    return DownloadFormat(
      itag: stream.tag,
      mimeType: stream.codec.mimeType,
      qualityLabel: qualityLabel,
      fileExtension: stream.container.name,
      isAudioOnly: isAudioOnly,
      hasAudio: hasAudio,
      url: stream.url.toString(),
      width: width,
      height: height,
      framerate: framerate,
      bitrate: stream.bitrate.bitsPerSecond,
      sizeBytes: size,
    );
  }

  /// Audio-only quality label, e.g. "128kbps".
  String _audioLabel(StreamInfo stream) {
    final kbps = (stream.bitrate.bitsPerSecond / 1000).round();
    if (stream.qualityLabel.isNotEmpty) {
      // youtube_explode gives something like "128kbps"
      return stream.qualityLabel;
    }
    return kbps > 0 ? '${kbps}kbps' : 'audio';
  }

  @override
  Future<String> getWatchUrl(String videoId) async {
    // 1. Try standard getManifest (reuses the manifest cached by getVideo).
    try {
      final manifest = await _manifest(videoId);
      if (manifest.hls.isNotEmpty) {
        return manifest.hls.first.url.toString();
      }
      if (manifest.muxed.isNotEmpty) {
        final muxed = manifest.muxed.withHighestBitrate();
        return muxed.url.toString();
      }
    } catch (e) {
      debugPrint('[VideoRepository.getWatchUrl] Standard manifest failed for $videoId: $e');
    }

    // 2. Try getHttpLiveStreamUrl (HLS direct bypass).
    try {
      final hlsUrl = await _yt.videos.streamsClient
          .getHttpLiveStreamUrl(VideoId(videoId))
          .timeout(_timeout);
      if (hlsUrl.isNotEmpty) {
        return hlsUrl;
      }
    } catch (e) {
      debugPrint('[VideoRepository.getWatchUrl] getHttpLiveStreamUrl failed for $videoId: $e');
    }

    // 3. Fallback: YouTube embed video stream endpoint.
    throw const VideoFailure(
      'This video has strict YouTube restrictions (age-restricted or region-locked) that prevent direct streaming.',
    );
  }

  @override
  Future<List<Video>> getRelatedVideos(String videoId) async {
    try {
      final video = await _video(videoId);
      final related = await _yt.videos
          .getRelatedVideos(video)
          .timeout(_timeout);
      return related?.toList() ?? [];
    } catch (e) {
      debugPrint('[VideoRepository.getRelatedVideos] Failed for $videoId: $e');
      return [];
    }
  }
}
