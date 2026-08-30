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
        thumbnailUrl: video.thumbnails.highResUrl.isNotEmpty
            ? video.thumbnails.highResUrl
            : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
        isLive: video.isLive,
        keywords: video.keywords,
      );
    } catch (e) {
      debugPrint('[VideoRepository.getVideo] Failed for $videoId: $e');
      // If full video details fail (e.g. age check on video metadata), return graceful fallback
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
      );
    }
  }

  @override
  Future<String> getWatchUrl(String videoId) async {
    // 1. Try standard getManifest
    try {
      final manifest = await _yt.videos.streamsClient.getManifest(videoId);
      if (manifest.hls.isNotEmpty) {
        return manifest.hls.first.url.toString();
      }
      if (manifest.muxed.isNotEmpty) {
        final muxed = manifest.muxed.withHighestBitrate();
        return muxed.url.toString();
      }
    } catch (e) {
      debugPrint(
        '[VideoRepository.getWatchUrl] Standard manifest failed for $videoId: $e',
      );
    }

    // 2. Try getHttpLiveStreamUrl (HLS direct bypass)
    try {
      final hlsUrl = await _yt.videos.streamsClient.getHttpLiveStreamUrl(
        VideoId(videoId),
      );
      if (hlsUrl.isNotEmpty) {
        return hlsUrl;
      }
    } catch (e) {
      debugPrint(
        '[VideoRepository.getWatchUrl] getHttpLiveStreamUrl failed for $videoId: $e',
      );
    }

    // 3. Fallback: YouTube embed video stream endpoint
    throw const VideoFailure(
      'This video has strict YouTube restrictions (age-restricted or region-locked) that prevent direct streaming.',
    );
  }

  @override
  Future<List<Video>> getRelatedVideos(String videoId) async {
    try {
      final video = await _yt.videos.get(videoId);
      final related = await _yt.videos.getRelatedVideos(video);
      return related?.toList() ?? [];
    } catch (e) {
      debugPrint('[VideoRepository.getRelatedVideos] Failed for $videoId: $e');
      return [];
    }
  }
}
