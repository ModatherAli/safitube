import 'package:equatable/equatable.dart';
import '../../../domain/entities/search_item.dart';

enum SearchStatus { initial, loading, success, failure }

class SearchState extends Equatable {
  const SearchState({
    this.status = SearchStatus.initial,
    this.query = '',
    this.items = const [],
    this.isLoadingMore = false,
    this.hasMore = false,
    this.continuationToken,
    this.errorMessage,
  });

  final SearchStatus status;
  final String query;
  final List<SearchItem> items;

  /// True when we are fetching the next page while already showing results.
  final bool isLoadingMore;

  /// False once the repository says no more pages are available.
  final bool hasMore;

  /// Token of the next page. Owned by the state (not the repository) so a
  /// query switch can never mix continuations between queries.
  final String? continuationToken;

  final String? errorMessage;

  SearchState copyWith({
    SearchStatus? status,
    String? query,
    List<SearchItem>? items,
    bool? isLoadingMore,
    bool? hasMore,
    String? continuationToken,
    bool clearToken = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SearchState(
      status: status ?? this.status,
      query: query ?? this.query,
      items: items ?? this.items,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      continuationToken: clearToken
          ? null
          : (continuationToken ?? this.continuationToken),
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
    continuationToken,
    errorMessage,
  ];
}
