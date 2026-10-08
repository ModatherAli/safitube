import 'dart:async';

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../core/errors/app_failure.dart';
import '../../core/youtube/youtube_client.dart';
import '../../core/network/youtube_http.dart';
import '../../core/utils/thumbnails.dart';
import '../../domain/entities/video.dart';
import '../../domain/repositories/video_repository.dart';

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
    if (cached != null && DateTime.now().difference(cached.at) < _cacheTtl) {
      return cached.manifest;
    }
    final manifest = await _yt.videos.streamsClient
        .getManifest(videoId)
        .timeout(_timeout);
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
            : videoThumbnail(videoId),
        isLive: video.isLive,
        keywords: video.keywords,
        availableFormats: await _getFormats(videoId),
      );
      return detail;
    } catch (e, st) {
      // Every failure is surfaced as a real failure — the previous fallback
      // returned a placeholder "Video (id)" detail that masked transient
      // network errors as a working video.
      YoutubeHttp.log('VideoRepository', 'getVideo($videoId): $e');
      throw AppFailure.from(e, cause: st);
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
      YoutubeHttp.log('VideoRepository', 'getFormats($videoId): $e');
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
      YoutubeHttp.log('VideoRepository', 'getWatchUrl manifest: $e');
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
      YoutubeHttp.log('VideoRepository', 'getWatchUrl hls: $e');
    }

    // 3. Fallback: YouTube embed video stream endpoint.
    throw const AppFailure(
      FailureKind.restricted,
      'This video has strict YouTube restrictions (age-restricted or '
      'region-locked) that prevent direct streaming.',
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
      // Related videos are supplementary — an empty list is a graceful
      // degradation, not an error state.
      YoutubeHttp.log('VideoRepository', 'getRelatedVideos($videoId): $e');
      return [];
    }
  }

  @override
  Future<({String logoUrl, String bannerUrl})> getChannelArt(
    String channelId,
  ) async {
    try {
      final channel = await _yt.channels.get(channelId).timeout(_timeout);
      return (
        logoUrl: channel.logoUrl,
        bannerUrl: channel.bannerUrl,
      );
    } catch (e, st) {
      YoutubeHttp.log('VideoRepository', 'getChannelArt($channelId): $e');
      throw AppFailure.from(e, cause: st);
    }
  }
}
