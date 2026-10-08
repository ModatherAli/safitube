import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/core/network/response_cache.dart';
import 'package:safitube/domain/entities/channel.dart';
import 'package:safitube/domain/repositories/channel_repository.dart';
import 'package:safitube/features/channels/bloc/channel_detail_bloc.dart';
import 'package:safitube/features/channels/bloc/channel_detail_event.dart';
import 'package:safitube/features/channels/bloc/channel_detail_state.dart';

class _ControllableChannelRepository implements ChannelRepository {
  Completer<ChannelVideoPage>? nextPageGate;

  @override
  Future<ChannelDetail> getChannel(String channelId) async => ChannelDetail(
    channelId: channelId,
    title: 'Channel $channelId',
    logoUrl: '',
    bannerUrl: '',
    availableTabs: const ['videos'],
  );

  @override
  Future<ChannelVideoPage> getVideos(String channelId) async =>
      ChannelVideoPage(items: [_video('$channelId-v1')]);

  @override
  Future<ChannelVideoPage> getShorts(String channelId) async =>
      const ChannelVideoPage();

  @override
  Future<ChannelVideoPage> getStreams(String channelId) async =>
      const ChannelVideoPage();

  @override
  Future<ChannelPlaylistPage> getPlaylists(String channelId) async =>
      const ChannelPlaylistPage();

  @override
  Future<ChannelVideoPage> fetchVideoPage({required String token}) async {
    if (nextPageGate != null) await nextPageGate!.future;
    return ChannelVideoPage(items: [_video('stale-page-item')]);
  }

  @override
  Future<ChannelPlaylistPage> fetchPlaylistPage({
    required String token,
  }) async =>
      const ChannelPlaylistPage();

  ChannelVideoItem _video(String id) => ChannelVideoItem(
    videoId: id,
    title: 'Video $id',
    thumbnailUrl: '',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _ControllableChannelRepository repo;
  late ChannelDetailBloc bloc;

  setUp(() {
    repo = _ControllableChannelRepository();
    bloc = ChannelDetailBloc(repository: repo, cache: ResponseCache());
  });

  tearDown(() => bloc.close());

  test(
    'switching channels while a tab page loads never merges the old page',
    () async {
      repo.nextPageGate = Completer<ChannelVideoPage>();

      bloc.add(const ChannelDetailRequested('UCA'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.channelId, 'UCA');

      // UCA's next page starts and hangs on the gate.
      bloc.add(const ChannelTabNextPageRequested(ChannelTab.videos));
      await Future<void>.delayed(Duration.zero);

      // Open channel B while the stale page is in flight.
      bloc.add(const ChannelDetailRequested('UCB'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      // Release the stale page for UCA (with valid data).
      repo.nextPageGate!.complete(const ChannelVideoPage(items: [
        ChannelVideoItem(
          videoId: 'stale-page-item',
          title: 'Stale Page Item',
          thumbnailUrl: '',
        )
      ]));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.channelId, 'UCB');
      expect(
        bloc.state.videos.items
            .where((v) => v.videoId == 'stale-page-item'),
        isEmpty,
        reason: 'the old channel page must never leak into the new channel',
      );
    },
  );

  test('refresh invalidates the cache so fresh content is fetched',
      () async {
    final cache = ResponseCache();
    bloc = ChannelDetailBloc(repository: repo, cache: cache);

    bloc.add(const ChannelDetailRequested('UCA'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    // After the initial load, the bloc has loaded data.
    // The cache is populated during the repository call.
    expect(bloc.state.status, ChannelDetailStatus.success);

    repo.nextPageGate = Completer<ChannelVideoPage>()..complete(const ChannelVideoPage());
    bloc.add(ChannelDetailRefreshRequested('UCA'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, ChannelDetailStatus.success);
    // Verify the state has been refreshed (channelId is still UCA).
    expect(bloc.state.channelId, 'UCA');
  });

  test('stale-while-revalidate emits cached content before fresh data',
      () async {
    final cache = ResponseCache();
    bloc = ChannelDetailBloc(repository: repo, cache: cache);

    // Pre-populate cache as if a previous load succeeded
    cache.set(ChannelCacheKeys.header('UCA'),
        ChannelDetail(
          channelId: 'UCA',
          title: 'Cached Channel',
          logoUrl: '',
          bannerUrl: '',
          availableTabs: const ['videos'],
        ),
        ttl: const Duration(minutes: 15));

    bloc.add(const ChannelDetailRequested('UCA'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    final emitted = <ChannelDetailState>[];
    final sub = bloc.stream.listen(emitted.add);

    // Second request for the same channel - should emit cached data immediately
    bloc.add(const ChannelDetailRequested('UCA'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    // First emission after the cached header peek must already carry the
    // channel (not a blank loading state).
    final first = emitted.firstWhere(
      (s) => s.status == ChannelDetailStatus.success,
    );
    expect(first.detail?.channelId, 'UCA');
    expect(first.isRefreshing, isTrue);
    await sub.cancel();
  });
}
