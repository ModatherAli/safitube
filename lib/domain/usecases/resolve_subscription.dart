import '../repositories/video_repository.dart';
import '../entities/saved_channel.dart';

/// Ensures a subscription candidate carries channel art.
///
/// Subscribing from the player only knows the channel id and name; without
/// this resolution the subscriptions grid would show placeholder avatars.
/// Fetching art is best-effort — saving the channel matters more than its
/// banner, so failures return the candidate unchanged.
class ResolveSubscription {
  ResolveSubscription(this._videoRepository);

  final VideoRepository _videoRepository;

  Future<SavedChannel> call(SavedChannel candidate) async {
    if (candidate.logoUrl.isNotEmpty && candidate.bannerUrl.isNotEmpty) {
      return candidate;
    }
    try {
      final art = await _videoRepository.getChannelArt(candidate.channelId);
      return SavedChannel(
        channelId: candidate.channelId,
        title: candidate.title,
        logoUrl: candidate.logoUrl.isNotEmpty ? candidate.logoUrl : art.logoUrl,
        bannerUrl: candidate.bannerUrl.isNotEmpty
            ? candidate.bannerUrl
            : art.bannerUrl,
        subscriberCount: candidate.subscriberCount,
        savedAt: candidate.savedAt,
      );
    } catch (_) {
      return candidate;
    }
  }
}
