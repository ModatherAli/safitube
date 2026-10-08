import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/core/errors/app_failure.dart';
import 'package:safitube/domain/entities/playlist.dart';
import 'package:safitube/domain/repositories/playlist_repository.dart';
import 'package:safitube/features/playlists/bloc/playlist_bloc.dart';
import 'package:safitube/features/playlists/bloc/playlist_event.dart';
import 'package:safitube/features/playlists/bloc/playlist_state.dart';

PlaylistVideoItem _item(String id) => PlaylistVideoItem(
  videoId: id,
  title: 'Video $id',
  author: 'Author',
  thumbnailUrl: '',
);

class _ControllablePlaylistRepository implements PlaylistRepository {
  final Map<String, PlaylistDetail> playlists = {};

  @override
  Future<PlaylistDetail> getPlaylist(String playlistId) async {
    return playlists[playlistId] ??
        PlaylistDetail(
          playlistId: playlistId,
          title: 'Playlist $playlistId',
          videos: [_item('$playlistId-1'), _item('$playlistId-2')],
          continuationToken: 'token-$playlistId',
        );
  }

  Completer<void>? nextPageGate;
  Object? nextPageError;

  @override
  Future<PlaylistPage> fetchNextPage({required String playlistId}) async {
    if (nextPageGate != null) await nextPageGate!.future;
    if (nextPageError != null) throw nextPageError!;
    return PlaylistPage(
      items: [_item('$playlistId-3')],
      continuationToken: 'token-$playlistId-2',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _ControllablePlaylistRepository repo;
  late PlaylistBloc bloc;

  setUp(() {
    repo = _ControllablePlaylistRepository();
    bloc = PlaylistBloc(repository: repo);
  });

  tearDown(() => bloc.close());

  test('loads the first page with videos and token', () async {
    bloc.add(const PlaylistRequested('PL1'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, PlaylistStatus.success);
    expect(bloc.state.videos.length, 2);
    expect(bloc.state.continuationToken, 'token-PL1');
    expect(bloc.state.hasMore, isTrue);
  });

  test('next page appends de-duplicated videos', () async {
    bloc.add(const PlaylistRequested('PL1'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    bloc.add(const PlaylistNextPageRequested());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.videos.length, 3);
    expect(bloc.state.continuationToken, 'token-PL1-2');
  });

  test(
    'opening another playlist while a page loads never merges stale videos',
    () async {
      repo.nextPageGate = Completer<void>();

      bloc.add(const PlaylistRequested('PLA'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      // Start PLA's page-2 (hangs on the gate).
      bloc.add(const PlaylistNextPageRequested());
      await Future<void>.delayed(Duration.zero);

      // Switch to PLB while PLA's page-2 is still in flight.
      bloc.add(const PlaylistRequested('PLB'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      // Release PLA's stale page-2.
      repo.nextPageGate!.complete();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.playlistId, 'PLB');
      expect(
        bloc.state.videos.where((v) => v.videoId.contains('PLA-3')),
        isEmpty,
        reason: 'stale page of PLA must not be merged into PLB',
      );
      expect(
        bloc.state.continuationToken,
        'token-PLB',
        reason: 'stale page must not overwrite the new playlist token',
      );
    },
  );

  test('next page failure keeps the token so it can be retried', () async {
    bloc.add(const PlaylistRequested('PL1'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    repo.nextPageGate = Completer<void>();
    repo.nextPageError = const AppFailure(FailureKind.network, 'offline');
    bloc.add(const PlaylistNextPageRequested());
    await Future<void>.delayed(Duration.zero);
    repo.nextPageGate!.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.isLoadingMore, isFalse);
    expect(bloc.state.errorMessage, 'offline');
    expect(bloc.state.continuationToken, 'token-PL1');
  });
}
