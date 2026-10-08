import 'package:equatable/equatable.dart';

import '../../../domain/entities/saved_channel.dart';

enum SavedChannelsStatus { initial, loading, success, failure }

class SavedChannelsState extends Equatable {
  const SavedChannelsState({
    this.status = SavedChannelsStatus.initial,
    this.channels = const [],
    this.errorMessage,
  });

  final SavedChannelsStatus status;
  final List<SavedChannel> channels;
  final String? errorMessage;

  bool isSaved(String channelId) =>
      channels.any((c) => c.channelId == channelId);

  SavedChannelsState copyWith({
    SavedChannelsStatus? status,
    List<SavedChannel>? channels,
    String? errorMessage,
  }) {
    return SavedChannelsState(
      status: status ?? this.status,
      channels: channels ?? this.channels,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, channels, errorMessage];
}
