import 'package:equatable/equatable.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../../../domain/entities/video.dart';

enum PlayerStatus { initial, loading, success, failure }

class PlayerState extends Equatable {
  const PlayerState({
    this.status = PlayerStatus.initial,
    this.videoId = '',
    this.detail,
    this.streamUrl,
    this.related = const [],
    this.errorMessage,
  });

  final PlayerStatus status;
  final String videoId;
  final VideoDetail? detail;
  final String? streamUrl;
  final List<Video> related;
  final String? errorMessage;

  PlayerState copyWith({
    PlayerStatus? status,
    String? videoId,
    VideoDetail? detail,
    bool clearDetail = false,
    String? streamUrl,
    List<Video>? related,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlayerState(
      status: status ?? this.status,
      videoId: videoId ?? this.videoId,
      detail: clearDetail ? null : (detail ?? this.detail),
      streamUrl: streamUrl ?? this.streamUrl,
      related: related ?? this.related,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    status,
    videoId,
    detail,
    streamUrl,
    related,
    errorMessage,
  ];
}
