import 'package:equatable/equatable.dart';
import '../data/models/search_item.dart';

enum SearchStatus { initial, loading, success, failure }

class SearchState extends Equatable {
  const SearchState({
    this.status = SearchStatus.initial,
    this.query = '',
    this.items = const [],
    this.errorMessage,
  });

  final SearchStatus status;
  final String query;
  final List<SearchItem> items;
  final String? errorMessage;

  SearchState copyWith({
    SearchStatus? status,
    String? query,
    List<SearchItem>? items,
    String? errorMessage,
  }) {
    return SearchState(
      status: status ?? this.status,
      query: query ?? this.query,
      items: items ?? this.items,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, query, items, errorMessage];
}
