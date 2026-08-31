import 'package:equatable/equatable.dart';

import '../data/models/download_item.dart';

/// A request to start a download, produced by the player's download sheet.
class DownloadRequest extends Equatable {
  const DownloadRequest({
    required this.videoId,
    required this.title,
    required this.author,
    required this.thumbnailUrl,
    required this.format,
    required this.type,
  });

  final String videoId;
  final String title;
  final String author;
  final String thumbnailUrl;

  /// A DownloadFormat-like snapshot (quality label, extension, url, size).
  final DownloadFormatSnapshot format;
  final DownloadType type;

  @override
  List<Object?> get props => [videoId, title, author, thumbnailUrl, format, type];
}

/// Serializable subset of a stream format used to build a [DownloadItem].
class DownloadFormatSnapshot extends Equatable {
  const DownloadFormatSnapshot({
    required this.qualityLabel,
    required this.fileExtension,
    required this.url,
    required this.sizeBytes,
  });

  final String qualityLabel;
  final String fileExtension;
  final String url;
  final int sizeBytes;

  @override
  List<Object?> get props => [qualityLabel, fileExtension, url, sizeBytes];
}

sealed class DownloadsEvent extends Equatable {
  const DownloadsEvent();
  @override
  List<Object?> get props => [];
}

class DownloadsLoadRequested extends DownloadsEvent {
  const DownloadsLoadRequested();
}

class DownloadsItemRequested extends DownloadsEvent {
  const DownloadsItemRequested(this.request);
  final DownloadRequest request;
  @override
  List<Object?> get props => [request];
}

/// Internal: forwarded from the [DownloadService] progress stream.
class DownloadsItemUpdated extends DownloadsEvent {
  const DownloadsItemUpdated(this.item);
  final DownloadItem item;
  @override
  List<Object?> get props => [item];
}

class DownloadsCancelRequested extends DownloadsEvent {
  const DownloadsCancelRequested(this.key);
  final String key;
  @override
  List<Object?> get props => [key];
}

class DownloadsDeleteRequested extends DownloadsEvent {
  const DownloadsDeleteRequested(this.key);
  final String key;
  @override
  List<Object?> get props => [key];
}