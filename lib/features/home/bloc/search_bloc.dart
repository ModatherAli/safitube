import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/youtube_explode_repository.dart';
import '../data/youtube_search_repository.dart';
import 'search_event.dart';
import 'search_state.dart';

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({required this._repository}) : super(const SearchState()) {
    on<SearchRequested>(
      _onSearchRequested,
      // One search at a time; drop requests that arrive while another is
      // in flight so repository continuation state can't be corrupted.
      transformer: droppable(),
    );
    on<SearchNextPageRequested>(
      _onSearchNextPageRequested,
      // Prevent overlapping page-load events.
      transformer: droppable(),
    );
    on<SearchCleared>(_onSearchCleared);
  }

  final YoutubeSearchRepository _repository;

  Future<void> _onSearchRequested(
    SearchRequested event,
    Emitter<SearchState> emit,
  ) async {
    final query = event.query.trim();
    if (query.isEmpty) return;

    emit(
      state.copyWith(
        status: SearchStatus.loading,
        query: query,
        items: const [],
        isLoadingMore: false,
        hasMore: true,
        clearError: true,
      ),
    );

    try {
      final items = await _repository.search(query);
      if (isClosed) return;
      emit(
        state.copyWith(
          status: SearchStatus.success,
          items: items,
          hasMore: _repository.hasMore,
          isLoadingMore: false,
        ),
      );
    } on SearchFailure catch (e) {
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
          errorMessage: friendlySearchError(e),
        ),
      );
    }
  }

  Future<void> _onSearchNextPageRequested(
    SearchNextPageRequested event,
    Emitter<SearchState> emit,
  ) async {
    // Skip if already loading more or no more pages.
    if (state.isLoadingMore || !state.hasMore) return;
    if (state.status != SearchStatus.success) return;

    emit(state.copyWith(isLoadingMore: true));

    try {
      final newItems = await _repository.searchNextPage();
      if (isClosed) return;

      // YouTube continuations can repeat items across pages.
      final seen = state.items
          .map((i) => i.key)
          .toSet();
      final merged = [
        ...state.items,
        ...newItems.where((i) => seen.add(i.key)),
      ];

      emit(
        state.copyWith(
          items: merged,
          hasMore: _repository.hasMore,
          isLoadingMore: false,
        ),
      );
    } catch (e) {
      debugPrint('[SearchBloc] Load more failed: $e');
      if (isClosed) return;
      // Keep existing items and hasMore so the user can retry the page.
      emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: friendlySearchError(e),
        ),
      );
    }
  }

  void _onSearchCleared(SearchCleared event, Emitter<SearchState> emit) {
    emit(const SearchState());
  }

  @override
  Future<void> close() {
    if (_repository case final YoutubeExplodeRepository repo) {
      repo.dispose();
    }
    return super.close();
  }
}
