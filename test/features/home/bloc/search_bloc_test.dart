import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/core/errors/app_failure.dart';
import 'package:safitube/domain/entities/search_item.dart';
import 'package:safitube/domain/repositories/search_repository.dart';
import 'package:safitube/features/home/bloc/search_bloc.dart';
import 'package:safitube/features/home/bloc/search_event.dart';
import 'package:safitube/features/home/bloc/search_state.dart';

class _ControllableSearchRepository implements SearchRepository {
  final List<(String query, String? token)> calls = [];

  @override
  Future<SearchPage> search(String query) async {
    calls.add((query, null));
    if (query == 'empty') return const SearchPage(items: []);
    if (query == 'broken') {
      throw const AppFailure(FailureKind.rateLimited, 'limited');
    }
    return SearchPage(
      items: [VideoSearchItem(videoId: 'v-$query', title: 't', author: 'a', channelId: 'c', viewCount: 1, durationLabel: '1:00', thumbnailUrl: '')],
      continuationToken: 'token-$query',
    );
  }

  @override
  Future<SearchPage> nextPage({
    required String query,
    required String token,
  }) async {
    calls.add((query, token));
    // Blocked until the test releases it — used for race scenarios.
    await gate!.future;
    return SearchPage(
      items: [VideoSearchItem(videoId: 'v-$query-page2', title: 't2', author: 'a', channelId: 'c', viewCount: 1, durationLabel: '1:00', thumbnailUrl: '')],
      continuationToken: null,
    );
  }

  Completer<void>? gate;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _ControllableSearchRepository repo;
  late SearchBloc bloc;

  setUp(() {
    repo = _ControllableSearchRepository();
    bloc = SearchBloc(repository: repo);
  });

  tearDown(() => bloc.close());

  test('emits success with items and token from the first page', () async {
    bloc.add(const SearchRequested('cats'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, SearchStatus.success);
    expect(bloc.state.query, 'cats');
    expect(bloc.state.items.first.key, 'v-cats');
    expect(bloc.state.continuationToken, 'token-cats');
    expect(bloc.state.hasMore, isTrue);
  });

  test('a newly submitted query restarts instead of being dropped', () async {
    // Start query A; the next-page gate is unused here, but search is fast.
    bloc.add(const SearchRequested('first'));
    await Future<void>.delayed(Duration.zero);
    bloc.add(const SearchRequested('second'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.query, 'second');
    expect(bloc.state.items.first.key, 'v-second');
  });

  test('query switch never merges pages of the previous query', () async {
    repo.gate = Completer<void>();
    bloc.add(const SearchRequested('a'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    // Start a page-2 load for query A (hangs on the gate).
    bloc.add(const SearchNextPageRequested());
    await Future<void>.delayed(Duration.zero);

    // Switch to query B while A's page-2 is in flight.
    bloc.add(const SearchRequested('b'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    // Release A's page-2 and let any stale handler finish.
    repo.gate!.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.query, 'b');
    expect(
      bloc.state.items.where((i) => i.key.contains('page2')),
      isEmpty,
      reason: 'a stale page of query A must not leak into query B',
    );
  });

  test('next page appends de-duplicated items and clears token at end',
      () async {
    bloc.add(const SearchRequested('cats'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    repo.gate = Completer<void>()..complete();
    bloc.add(const SearchNextPageRequested());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, SearchStatus.success);
    expect(bloc.state.items.length, 2);
    expect(bloc.state.hasMore, isFalse);
    expect(bloc.state.continuationToken, isNull);
  });

  test('next page failure keeps items and lets the user retry', () async {
    bloc.add(const SearchRequested('cats'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    // Make nextPage throw by never completing the old gate; simulate an
    // error via a throwing gate.
    repo.gate = Completer<void>();
    bloc.add(const SearchNextPageRequested());
    await Future<void>.delayed(Duration.zero);
    repo.gate!.completeError(const AppFailure(FailureKind.network, 'offline'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, SearchStatus.success);
    expect(bloc.state.items, isNotEmpty);
    expect(bloc.state.isLoadingMore, isFalse);
    expect(bloc.state.errorMessage, 'offline');
    expect(bloc.state.continuationToken, 'token-cats',
        reason: 'token must survive so the page can be retried');
  });

  test('failure surfaces a user-facing message', () async {
    bloc.add(const SearchRequested('broken'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, SearchStatus.failure);
    expect(bloc.state.errorMessage, 'limited');
  });

  test('empty result set is a success state, not an error', () async {
    bloc.add(const SearchRequested('empty'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.status, SearchStatus.success);
    expect(bloc.state.items, isEmpty);
  });
}
