import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/app_failure.dart';
import '../../../domain/repositories/search_repository.dart';
import 'search_event.dart';
import 'search_state.dart';

/// Search results for one query at a time.
///
/// `SearchRequested` is [restartable]: a newly submitted query cancels the
/// in-flight one instead of being silently dropped (the old `droppable`
/// behavior). The continuation token lives in the state, never in the
/// repository, so a query switch cannot corrupt pagination.
///
/// A generation counter prevents stale next-page results from overwriting
/// a newer query's state after a query switch.
class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({required this.repository}) : super(const SearchState()) {
    on<SearchRequested>(_onSearchRequested, transformer: restartable());
    on<SearchNextPageRequested>(
      _onSearchNextPageRequested,
      transformer: droppable(),
    );
  }

  final SearchRepository repository;

  /// Incremented on every new search query. In-flight next-page handlers
  /// compare against it before emitting so stale results are discarded.
  int _generation = 0;

  int _nextGeneration() => ++_generation;

  Future<void> _onSearchRequested(
    SearchRequested event,
    Emitter<SearchState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty) return;

    final generation = _nextGeneration();
    void stale() {
      if (generation != _generation || isClosed) {
        throw _StaleRequest();
      }
    }

    emit(
      state.copyWith(
        status: SearchStatus.loading,
        query: query,
        items: const [],
        isLoadingMore: false,
        hasMore: false,
        clearToken: true,
        clearError: true,
      ),
    );

    try {
      final page = await repository.search(query);
      stale();
      if (isClosed) return;
      emit(
        state.copyWith(
          status: SearchStatus.success,
          items: page.items,
          hasMore: page.hasMore,
          continuationToken: page.continuationToken,
        ),
      );
    } on _StaleRequest {
      // A newer query superseded this request; silently ignore.
    } on AppFailure catch (e) {
      debugPrint('[SearchBloc] Search failed for "$query": ${e.message}');
      if (isClosed) return;
      emit(
        state.copyWith(status: SearchStatus.failure, errorMessage: e.message),
      );
    } catch (e) {
      debugPrint('[SearchBloc] Search error for "$query": $e');
      if (isClosed) return;
      emit(
        state.copyWith(
          status: SearchStatus.failure,
          errorMessage: AppFailure.from(e).message,
        ),
      );
    }
  }

  Future<void> _onSearchNextPageRequested(
    SearchNextPageRequested event,
    Emitter<SearchState> emit,
  ) async {
    // Skip if already loading more or no more pages.
    final token = state.continuationToken;
    if (state.isLoadingMore ||
        !state.hasMore ||
        token == null ||
        state.query.isEmpty) {
      return;
    }
    if (state.status != SearchStatus.success) return;

    final generation = _generation;

    emit(state.copyWith(isLoadingMore: true));

    try {
      final page = await repository.nextPage(
        query: state.query,
        token: token,
      );
      if (generation != _generation || isClosed) return;

      // YouTube continuations can repeat items across pages.
      final seen = state.items.map((i) => i.key).toSet();
      final merged = [
        ...state.items,
        ...page.items.where((i) => seen.add(i.key)),
      ];

      emit(
        state.copyWith(
          items: merged,
          hasMore: page.hasMore,
          continuationToken: page.continuationToken,
          clearToken: !page.hasMore,
          isLoadingMore: false,
          clearError: true,
        ),
      );
    } catch (e) {
      debugPrint('[SearchBloc] Load more failed: $e');
      if (generation != _generation || isClosed) return;
      // Keep existing items and the token so the user can retry the page.
      emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: AppFailure.from(e).message,
        ),
      );
    }
  }
}

/// Internal signal that a newer search superseded the in-flight one.
class _StaleRequest implements Exception {
  const _StaleRequest();
}
