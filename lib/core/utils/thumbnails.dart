/// Thumbnail URL helpers shared by all video surfaces.
library;

/// Primary thumbnail for a video. `hqdefault` is 480x360 — sufficient for
/// list tiles and always present for playable videos.
String videoThumbnail(String videoId) =>
    'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

/// Fallback ladder for a video thumbnail: the preferred URL first (when
/// non-empty), then the deterministic i.ytimg.com variants. Capped at three
/// attempts — the old five-URL ladder paid two extra image requests for
/// essentially zero recovery.
List<String> videoThumbnailCandidates(String videoId, String preferredUrl) {
  final primary = preferredUrl.isNotEmpty ? preferredUrl : videoThumbnail(videoId);
  final hq = videoThumbnail(videoId);
  final candidates = <String>[primary];
  if (primary != hq) candidates.add(hq);
  final mq = 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg';
  if (!candidates.contains(mq)) candidates.add(mq);
  return candidates;
}
