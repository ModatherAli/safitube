import 'package:equatable/equatable.dart';

import '../../../domain/entities/download.dart';

/// A request to start a download, produced by the player's download sheet.
class DownloadRequest extends Equatable {
  const DownloadRequest({
    required this.videoId,
    required this.title,
    required this.author,
    required this.thumbnailUrl,
    required this.format,
    required this.type,
    this.audioFormat,
  });

  final String videoId;
  final String title;
  final String author;
  final String thumbnailUrl;

  /// Snapshot of the primary stream (muxed, video-only or audio-only).
  final DownloadFormatSnapshot format;
  final DownloadType type;

  /// Paired audio-only stream for video-only formats. The two streams are
  /// downloaded separately and muxed with FFmpeg after the transfer.
  final DownloadFormatSnapshot? audioFormat;

  @override
  List<Object?> get props => [
    videoId,
    title,
    author,
    thumbnailUrl,
    format,
    type,
    audioFormat,
  ];
}

/// Serializable subset of a stream format used to build a [DownloadItem].
class DownloadFormatSnapshot extends Equatable {
  const DownloadFormatSnapshot({
    required this.qualityLabel,
    required this.fileExtension,
    required this.url,
    required this.sizeBytes,
    this.itag = 0,
  });

  final String qualityLabel;
  final String fileExtension;
  final String url;
  final int sizeBytes;

  /// YouTube itag, used to re-resolve fresh signed URLs on (re)start.
  final int itag;

  @override
  List<Object?> get props => [
    qualityLabel,
    fileExtension,
    url,
    sizeBytes,
    itag,
  ];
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

/// Stops an active/queued download, keeping its partial files so it can be
/// resumed later from the received bytes.
class DownloadsPauseRequested extends DownloadsEvent {
  const DownloadsPauseRequested(this.key);
  final String key;
  @override
  List<Object?> get props => [key];
}

/// Starts (or resumes) an existing paused/failed/pending item.
class DownloadsResumeRequested extends DownloadsEvent {
  const DownloadsResumeRequested(this.key);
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
