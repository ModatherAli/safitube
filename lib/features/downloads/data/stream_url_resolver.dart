import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../../core/youtube/youtube_client.dart';
import 'download_service.dart';

/// [StreamUrlResolver] backed by youtube_explode_dart's shared client.
class YoutubeExplodeStreamResolver implements StreamUrlResolver {
  YoutubeExplodeStreamResolver({YoutubeExplode? yt})
    : _yt = yt ?? YoutubeClient.instance;

  final YoutubeExplode _yt;

  @override
  Future<ResolvedStreams> resolve({
    required String videoId,
    required int videoItag,
    required int audioItag,
  }) async {
    final manifest = await _yt.videos.streamsClient.getManifest(videoId);
    StreamInfo? find(int itag) {
      for (final s in manifest.streams) {
        if (s.tag == itag) return s;
      }
      return null;
    }

    final video = find(videoItag);
    if (video == null) {
      throw StateError('Stream itag $videoItag is no longer available');
    }
    final audio = audioItag > 0 ? find(audioItag) : null;
    return ResolvedStreams(
      videoUrl: video.url.toString(),
      audioUrl: audio?.url.toString() ?? '',
    );
  }
}
