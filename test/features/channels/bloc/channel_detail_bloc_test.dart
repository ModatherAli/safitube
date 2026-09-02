import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/features/channels/bloc/channel_detail_bloc.dart';
import 'package:safitube/features/channels/bloc/channel_detail_event.dart';
import 'package:safitube/features/channels/bloc/channel_detail_state.dart';
import 'package:safitube/features/channels/data/channel_repository.dart';
import 'package:safitube/features/channels/data/models/channel_detail.dart';

class _FakeChannelRepository implements ChannelRepository {
  _FakeChannelRepository({this.availableTabs = const ['videos']});

  List<String> availableTabs;
  ChannelVideoPage videos = const ChannelVideoPage();
  ChannelVideoPage shorts = const ChannelVideoPage();
  ChannelVideoPage streams = const ChannelVideoPage();
  ChannelPlaylistPage playlists = const ChannelPlaylistPage();

  /// Behavior for fetchVideoPage / fetchPlaylistPage: token -> page.
  ChannelVideoPage Function(String token)? onFetchVideoPage;
  ChannelPlaylistPage Function(String token)? onFetchPlaylistPage;

  final fetchedVideoTokens = <String>[];
  final fetchedPlaylistTokens = <String>[];

  @override
  void dispose() {}

  @override
  Future<ChannelDetail> getChannel(String channelId) async => ChannelDetail(
    channelId: channelId,
    title: 'Test',
    logoUrl: '',
    bannerUrl: '',
    availableTabs: availableTabs,
  );

  @override
  Future<ChannelVideoPage> getVideos(String channelId) async => videos;

  @override
  Future<ChannelVideoPage> getShorts(String channelId) async => shorts;

  @override
  Future<ChannelVideoPage> getStreams(String channelId) async => streams;

  @override
  Future<ChannelPlaylistPage> getPlaylists(String channelId) async => playlists;

  @override
  Future<ChannelVideoPage> fetchVideoPage({required String token}) async {
    fetchedVideoTokens.add(token);
    return onFetchVideoPage?.call(token) ?? const ChannelVideoPage();
  }

  @override
  Future<ChannelPlaylistPage> fetchPlaylistPage({required String token}) async {
    fetchedPlaylistTokens.add(token);
    return onFetchPlaylistPage?.call(token) ?? const ChannelPlaylistPage();
  }
}

ChannelVideoItem _video(
  String id, {
  int? views,
  DateTime? published,
  String dateLabel = '',
}) => ChannelVideoItem(
  videoId: id,
  title: 'Video $id',
  thumbnailUrl: '',
  viewCount: views,
  viewCountLabel: views != null ? '$views views' : '',
  publishedAt: published,
  uploadDateLabel: dateLabel,
);

void main() {
  Future<void> pump() => Future<void>.delayed(const Duration(milliseconds: 20));

  test('loads channel detail and first page of every tab', () async {
    final repo =
        _FakeChannelRepository(
            availableTabs: ['videos', 'shorts', 'streams', 'playlists'],
          )
          ..videos = const ChannelVideoPage(
            items: [
              ChannelVideoItem(videoId: 'v1', title: 'a', thumbnailUrl: ''),
              ChannelVideoItem(videoId: 'v2', title: 'b', thumbnailUrl: ''),
            ],
            continuationToken: 'v-token',
          )
          // Advertised tabs whose first page came back empty must still appear.
          ..shorts = const ChannelVideoPage()
          ..streams = const ChannelVideoPage()
          ..playlists = const ChannelPlaylistPage();

    final bloc = ChannelDetailBloc(repository: repo);
    bloc.add(const ChannelDetailRequested('ch-1'));
    await pump();

    expect(bloc.state.status, ChannelDetailStatus.success);
    expect(bloc.state.videos.items, hasLength(2));
    expect(bloc.state.videos.continuationToken, 'v-token');
    expect(bloc.state.availableTabs(), hasLength(4));

    await bloc.close();
  });

  test('server-side sort uses the matching YouTube chip token', () async {
    final repo = _FakeChannelRepository()
      ..videos = const ChannelVideoPage(
        items: [ChannelVideoItem(videoId: 'v1', title: 'a', thumbnailUrl: '')],
        sortChips: [
          ChannelSortChip(label: 'Latest', token: 'tok-latest'),
          ChannelSortChip(label: 'Popular', token: 'tok-popular'),
        ],
        continuationToken: 'tok-page',
      )
      ..onFetchVideoPage = (token) => ChannelVideoPage(
        items: [_video('top', views: 999999), _video('low', views: 2)],
        continuationToken: 'tok-pop-page',
      );

    final bloc = ChannelDetailBloc(repository: repo);
    bloc.add(const ChannelDetailRequested('ch-1'));
    await pump();

    bloc.add(
      const ChannelTabSortChanged(ChannelTab.videos, ChannelSortOption.popular),
    );
    await pump();

    expect(repo.fetchedVideoTokens, ['tok-popular']);
    expect(bloc.state.videos.items.first.videoId, 'top');
    expect(bloc.state.videos.continuationToken, 'tok-pop-page');
    expect(bloc.state.videos.selectedSort, ChannelSortOption.popular);
    expect(bloc.state.videos.isLoading, isFalse);

    await bloc.close();
  });

  test('client-side fallback sorts by views when no chips exist', () async {
    final repo = _FakeChannelRepository()
      ..videos = const ChannelVideoPage(
        items: [
          ChannelVideoItem(
            videoId: 'low',
            title: 'low',
            thumbnailUrl: '',
            viewCount: 100,
          ),
          ChannelVideoItem(
            videoId: 'high',
            title: 'high',
            thumbnailUrl: '',
            viewCount: 5000,
          ),
        ],
      );

    final bloc = ChannelDetailBloc(repository: repo);
    bloc.add(const ChannelDetailRequested('ch-1'));
    await pump();

    bloc.add(
      const ChannelTabSortChanged(ChannelTab.videos, ChannelSortOption.popular),
    );
    await pump();

    expect(bloc.state.videos.items.map((v) => v.videoId).toList(), [
      'high',
      'low',
    ]);
    expect(bloc.state.videos.selectedSort, ChannelSortOption.popular);

    await bloc.close();
  });

  test('client-side fallback sorts by date (oldest first)', () async {
    final repo = _FakeChannelRepository()
      ..videos = ChannelVideoPage(
        items: [
          _video('newer', dateLabel: '2 days ago', published: DateTime.now()),
          _video(
            'older',
            dateLabel: '1 year ago',
            published: DateTime.now().subtract(const Duration(days: 365)),
          ),
        ],
      );

    final bloc = ChannelDetailBloc(repository: repo);
    bloc.add(const ChannelDetailRequested('ch-1'));
    await pump();

    bloc.add(
      const ChannelTabSortChanged(ChannelTab.videos, ChannelSortOption.oldest),
    );
    await pump();

    expect(bloc.state.videos.items.map((v) => v.videoId).toList(), [
      'older',
      'newer',
    ]);

    await bloc.close();
  });

  test('loads next page of videos and de-duplicates items', () async {
    final repo = _FakeChannelRepository()
      ..videos = const ChannelVideoPage(
        items: [
          ChannelVideoItem(videoId: 'v1', title: 'a', thumbnailUrl: ''),
          ChannelVideoItem(videoId: 'v2', title: 'b', thumbnailUrl: ''),
        ],
        continuationToken: 'token-1',
      )
      ..onFetchVideoPage = (token) => const ChannelVideoPage(
        items: [
          ChannelVideoItem(videoId: 'v3', title: 'c', thumbnailUrl: ''),
          ChannelVideoItem(videoId: 'v1', title: 'a', thumbnailUrl: ''), // dup
        ],
      );

    final bloc = ChannelDetailBloc(repository: repo);
    bloc.add(const ChannelDetailRequested('ch-1'));
    await pump();

    bloc.add(const ChannelTabNextPageRequested(ChannelTab.videos));
    await pump();

    final items = bloc.state.videos.items;
    expect(items, hasLength(3));
    expect(items.map((v) => v.videoId), ['v1', 'v2', 'v3']);
    expect(repo.fetchedVideoTokens, ['token-1']);
    expect(bloc.state.videos.hasMore, isFalse);

    // Once there is no token, further requests must be no-ops.
    bloc.add(const ChannelTabNextPageRequested(ChannelTab.videos));
    await pump();
    expect(repo.fetchedVideoTokens, hasLength(1));

    await bloc.close();
  });

  test('loads next page of playlists with de-duplication', () async {
    final repo = _FakeChannelRepository(availableTabs: ['playlists'])
      ..playlists = const ChannelPlaylistPage(
        items: [
          ChannelPlaylistItem(playlistId: 'p1', title: 'a', thumbnailUrl: ''),
        ],
        continuationToken: 'pl-token',
      )
      ..onFetchPlaylistPage = (token) => const ChannelPlaylistPage(
        items: [
          ChannelPlaylistItem(playlistId: 'p2', title: 'b', thumbnailUrl: ''),
          ChannelPlaylistItem(
            playlistId: 'p1',
            title: 'a',
            thumbnailUrl: '',
          ), // dup
        ],
      );

    final bloc = ChannelDetailBloc(repository: repo);
    bloc.add(const ChannelDetailRequested('ch-1'));
    await pump();

    bloc.add(const ChannelTabNextPageRequested(ChannelTab.playlists));
    await pump();

    expect(bloc.state.playlists.items, hasLength(2));
    expect(repo.fetchedPlaylistTokens, ['pl-token']);
    expect(bloc.state.playlists.hasMore, isFalse);

    await bloc.close();
  });
}
