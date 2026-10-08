import 'package:equatable/equatable.dart';

sealed class FollowedFeedEvent extends Equatable {
  const FollowedFeedEvent();
  @override
  List<Object?> get props => [];
}

class FollowedFeedRequested extends FollowedFeedEvent {
  const FollowedFeedRequested();
}

/// Pull-to-refresh: bypasses the response cache for this fetch.
class FollowedFeedRefreshRequested extends FollowedFeedEvent {
  const FollowedFeedRefreshRequested();
}
