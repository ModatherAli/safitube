import 'package:equatable/equatable.dart';
import '../data/models/search_item.dart';

enum SearchStatus { initial, loading, success, failure }

class SearchState extends Equatable {
  const SearchState({
    this.status = SearchStatus.initial,
    this.query = '',
    this.items = const [],
    this.isLoadingMore = false,
    this.hasMore = true,
    this.errorMessage,
  });

  final SearchStatus status;
  final String query;
  final List<SearchItem> items;

  /// True when we are fetching the next page while already showing results.
  final bool isLoadingMore;

  /// False once the repository says no more pages are available.
  final bool hasMore;

  final String? errorMessage;

  SearchState copyWith({
    SearchStatus? status,
    String? query,
    List<SearchItem>? items,
    bool? isLoadingMore,
    bool? hasMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SearchState(
      status: status ?? this.status,
      query: query ?? this.query,
      items: items ?? this.items,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        query,
        items,
        isLoadingMore,
        hasMore,
        errorMessage,
      ];
}
