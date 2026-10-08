import 'package:equatable/equatable.dart';

import '../../../../domain/entities/watch_progress.dart';

enum WatchProgressStatus { initial, loaded }

class WatchProgressState extends Equatable {
  const WatchProgressState({
    this.status = WatchProgressStatus.initial,
    this.entries = const [],
  });

  final WatchProgressStatus status;

  /// Resumable entries, most recently watched first.
  final List<WatchProgress> entries;

  WatchProgressState copyWith({
    WatchProgressStatus? status,
    List<WatchProgress>? entries,
  }) {
    return WatchProgressState(
      status: status ?? this.status,
      entries: entries ?? this.entries,
    );
  }

  @override
  List<Object?> get props => [status, entries];
}
