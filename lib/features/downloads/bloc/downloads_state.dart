import 'package:equatable/equatable.dart';

import '../../../domain/entities/download.dart';

enum DownloadsStatus { initial, loading, loaded, error }

class DownloadsState extends Equatable {
  const DownloadsState({
    this.status = DownloadsStatus.initial,
    this.items = const [],
    this.errorMessage,
  });

  final DownloadsStatus status;
  final List<DownloadItem> items;
  final String? errorMessage;

  DownloadItem? byKey(String key) {
    for (final i in items) {
      if (i.key == key) return i;
    }
    return null;
  }

  DownloadsState copyWith({
    DownloadsStatus? status,
    List<DownloadItem>? items,
    String? errorMessage,
  }) {
    return DownloadsState(
      status: status ?? this.status,
      items: items ?? this.items,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, items, errorMessage];
}
