import '../entities/saved_channel.dart';

/// The user's followed (subscribed) channels, persisted locally.
abstract class SubscriptionRepository {
  Future<List<SavedChannel>> loadAll();

  Future<void> save(SavedChannel channel);

  Future<void> remove(String channelId);
}
