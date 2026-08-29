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

class YoutubeExplodeVideoRepository implements VideoRepository {
  YoutubeExplodeVideoRepository({YoutubeExplode? yt})
      : _yt = yt ?? YoutubeClient.instance;

  final YoutubeExplode _yt;

  @override
  Future<VideoDetail> getVideo(String videoId) async {
    try {
      final video = await _yt.videos.get(videoId);
      return VideoDetail(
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
        thumbnailUrl: video.thumbnails.highResUrl,
        isLive: video.isLive,
        keywords: video.keywords,
      );
    } catch (e) {
      debugPrint('[VideoRepository.getVideo] Failed for $videoId: $e');
      throw VideoFailure(e.toString());
    }
  }

  @override
  Future<String> getWatchUrl(String videoId) async {
    try {
      final manifest = await _yt.videos.streamsClient.getManifest(videoId);
      // Prefer HLS (adaptive, higher quality) if available – video_player plays HLS via ExoPlayer/AVPlayer.
      if (manifest.hls.isNotEmpty) {
        return manifest.hls.first.url.toString();
      }
      // Fallback to muxed (360p max, contains audio+video).
      if (manifest.muxed.isNotEmpty) {
        final muxed = manifest.muxed.withHighestBitrate();
        return muxed.url.toString();
      }

      throw const VideoFailure(
        'No playable streams available (only DASH).',
      );
    } catch (e) {
      if (e is VideoFailure) {
        debugPrint('[VideoRepository.getWatchUrl] Failed for $videoId: $e');
        rethrow;
      }
      debugPrint('[VideoRepository.getWatchUrl] Failed for $videoId: $e');
      throw VideoFailure(e.toString());
    }
  }

  @override
  Future<List<Video>> getRelatedVideos(String videoId) async {
    try {
      final video = await _yt.videos.get(videoId);
      final related = await _yt.videos.getRelatedVideos(video);
      return related?.toList() ?? [];
    } catch (e) {
      // Non-critical: return empty
      debugPrint('[VideoRepository.getRelatedVideos] Failed for $videoId: $e');
      return [];
    }
  }
}
