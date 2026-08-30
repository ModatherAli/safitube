import 'package:equatable/equatable.dart';

sealed class SearchEvent extends Equatable {
  const SearchEvent();
  @override
  List<Object?> get props => [];
}

class SearchRequested extends SearchEvent {
  const SearchRequested(this.query);
  final String query;
  @override
  List<Object?> get props => [query];
}

class SearchNextPageRequested extends SearchEvent {
  const SearchNextPageRequested();
}

class SearchCleared extends SearchEvent {
  const SearchCleared();
}
