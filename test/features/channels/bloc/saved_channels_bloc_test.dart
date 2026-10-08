import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/features/channels/bloc/saved_channels_bloc.dart';
import 'package:safitube/features/channels/bloc/saved_channels_event.dart';
import 'package:safitube/features/channels/bloc/saved_channels_state.dart';
import 'package:safitube/domain/entities/saved_channel.dart';
import 'package:safitube/domain/entities/video.dart';
import 'package:safitube/domain/repositories/subscription_repository.dart';
import 'package:safitube/domain/repositories/video_repository.dart';
import 'package:safitube/domain/usecases/resolve_subscription.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class InMemorySavedChannelsRepository implements SubscriptionRepository {
  final Map<String, SavedChannel> store = {};

  @override
  Future<List<SavedChannel>> loadAll() async {
    final list = store.values.toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  @override
  Future<void> save(SavedChannel channel) async {
    store[channel.channelId] = channel;
  }

  @override
  Future<void> remove(String channelId) async {
    store.remove(channelId);
  }
}

SavedChannel channel(String id, {DateTime? savedAt}) => SavedChannel(
      channelId: id,
      title: 'Channel $id',
      logoUrl: 'https://example.com/$id.png',
      bannerUrl: '',
      subscriberCount: 1000,
      savedAt: savedAt ?? DateTime(2026, 1, 1),
    );

void main() {
  late InMemorySavedChannelsRepository repository;
  late SavedChannelsBloc bloc;

  setUp(() {
    repository = InMemorySavedChannelsRepository();
    bloc = SavedChannelsBloc(
      repository: repository,
      resolveSubscription: ResolveSubscription(_NoopVideoRepository()),
    );
  });

  tearDown(() => bloc.close());

  test('loads empty list on start', () async {
    bloc.add(const SavedChannelsLoadRequested());
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.status, SavedChannelsStatus.success);
    expect(bloc.state.channels, isEmpty);
  });

  test('save adds channel and keeps it sorted by savedAt desc', () async {
    bloc.add(SaveChannelRequested(channel('a', savedAt: DateTime(2026, 1, 1))));
    await Future<void>.delayed(Duration.zero);
    bloc.add(SaveChannelRequested(channel('b', savedAt: DateTime(2026, 2, 1))));
    await Future<void>.delayed(Duration.zero);

    expect(
      bloc.state.channels.map((c) => c.channelId).toList(),
      ['b', 'a'],
    );
    expect(repository.store.length, 2);
  });

  test('saving an already saved channel is a no-op', () async {
    bloc.add(SaveChannelRequested(channel('a')));
    await Future<void>.delayed(Duration.zero);
    bloc.add(SaveChannelRequested(channel('a')));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.channels.length, 1);
    expect(repository.store.length, 1);
  });

  test('remove deletes channel from state and store', () async {
    final ch = channel('a');
    repository.save(ch);
    bloc.add(const SavedChannelsLoadRequested());
    await Future<void>.delayed(Duration.zero);

    bloc.add(const RemoveChannelRequested('a'));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.channels, isEmpty);
    expect(repository.store, isEmpty);
  });

  test('removing a non-saved channel is a no-op', () async {
    bloc.add(SaveChannelRequested(channel('a')));
    await Future<void>.delayed(Duration.zero);

    bloc.add(const RemoveChannelRequested('b'));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.channels.length, 1);
  });
}

class _NoopVideoRepository implements VideoRepository {
  @override
  Future<VideoDetail> getVideo(String videoId) => throw UnimplementedError();

  @override
  Future<({String logoUrl, String bannerUrl})> getChannelArt(
    String channelId,
  ) async => (logoUrl: '', bannerUrl: '');

  @override
  Future<List<Video>> getRelatedVideos(String videoId) async => const [];

  @override
  Future<String> getWatchUrl(String videoId) => throw UnimplementedError();
}
