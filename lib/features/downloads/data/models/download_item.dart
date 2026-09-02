import 'package:equatable/equatable.dart';

/// Builds the unique store key for a download.
String downloadKey({
  required String videoId,
  required DownloadType type,
  required String formatLabel,
}) =>
    '$videoId|${type.name}|$formatLabel';

/// Builds a filesystem-safe relative file name for a download.
String downloadFileName({
  required String title,
  required String videoId,
  required DownloadType type,
  required String formatLabel,
  required String fileExtension,
}) {
  final slug = title
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), '_');
  final short = slug.length > 40 ? slug.substring(0, 40) : slug;
  return '$short-$videoId-${type.name}-$formatLabel.$fileExtension';
}

enum DownloadType { video, audio }

extension DownloadTypeX on DownloadType {
  String get name => switch (this) {
    DownloadType.video => 'video',
    DownloadType.audio => 'audio',
  };

  static DownloadType fromName(String? value) => switch (value) {
    'audio' => DownloadType.audio,
    _ => DownloadType.video,
  };
}

/// Lifecycle of a download item.
///
/// - [pending]: queued, waiting for a transfer slot.
/// - [downloading]: bytes are flowing.
/// - [paused]: stopped by the user or the app lifecycle; the partial file is
///   kept so the transfer can resume via HTTP range requests.
/// - [merging]: streams are fully downloaded and FFmpeg is muxing them.
/// - [completed] / [failed]: terminal states.
enum DownloadStatus { pending, downloading, paused, merging, completed, failed }

abstract final class DownloadStatusX {
  static String name(DownloadStatus status) => switch (status) {
    DownloadStatus.pending => 'pending',
    DownloadStatus.downloading => 'downloading',
    DownloadStatus.paused => 'paused',
    DownloadStatus.merging => 'merging',
    DownloadStatus.completed => 'completed',
    DownloadStatus.failed => 'failed',
  };

  static DownloadStatus fromName(String? value) => switch (value) {
    'downloading' => DownloadStatus.downloading,
    'paused' => DownloadStatus.paused,
    'merging' => DownloadStatus.merging,
    'completed' => DownloadStatus.completed,
    'failed' => DownloadStatus.failed,
    _ => DownloadStatus.pending,
  };
}

/// A row in the downloads list. Persisted as a Map in a Hive box.
class DownloadItem extends Equatable {
  const DownloadItem({
    required this.key,
    required this.videoId,
    required this.title,
    required this.author,
    required this.thumbnailUrl,
    required this.type,
    required this.formatLabel,
    required this.fileExtension,
    required this.filePath,
    required this.totalBytes,
    required this.receivedBytes,
    required this.status,
    this.error,
    this.completedAt,
    this.url = '',
    this.audioUrl = '',
    this.videoItag = 0,
    this.audioItag = 0,
    this.speedBytesPerSec = 0,
    this.etaSeconds,
  });

  /// Unique key: `videoId|type|formatLabel`.
  final String key;
  final String videoId;
  final String title;
  final String author;
  final String thumbnailUrl;
  final DownloadType type;
  final String formatLabel;
  final String fileExtension;
  final String filePath;
  final int totalBytes;
  final int receivedBytes;
  final DownloadStatus status;
  final String? error;
  final DateTime? completedAt;

  /// Source stream URL used to restart/resume a download.
  final String url;

  /// Paired audio-only stream URL for video-only formats that need muxing.
  /// Empty for muxed and audio-only downloads.
  final String audioUrl;

  /// Itags of the chosen streams, used to re-resolve fresh signed URLs when
  /// the stored ones expire (googlevideo URLs typically live a few hours).
  final int videoItag;
  final int audioItag;

  /// Current transfer speed in bytes/sec. Transient – never persisted.
  final int speedBytesPerSec;

  /// Estimated seconds remaining. Transient – never persisted.
  final int? etaSeconds;

  bool get isCompleted => status == DownloadStatus.completed;

  /// In flight: queued, transferring or merging. Blocks duplicate requests.
  bool get isActive =>
      status == DownloadStatus.pending ||
      status == DownloadStatus.downloading ||
      status == DownloadStatus.merging;

  /// Can be (re)started without creating a new item.
  bool get isRetryable =>
      status == DownloadStatus.pending ||
      status == DownloadStatus.paused ||
      status == DownloadStatus.failed;

  /// True when this item needs an FFmpeg mux after the streams are fetched.
  bool get needsMux => audioUrl.isNotEmpty;

  double get progress {
    if (totalBytes <= 0) return 0;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  DownloadItem copyWith({
    int? totalBytes,
    int? receivedBytes,
    DownloadStatus? status,
    String? error,
    bool clearError = false,
    DateTime? completedAt,
    String? url,
    String? audioUrl,
    int? videoItag,
    int? audioItag,
    int? speedBytesPerSec,
    int? etaSeconds,
    String? fileExtension,
    String? filePath,
  }) {
    return DownloadItem(
      key: key,
      videoId: videoId,
      title: title,
      author: author,
      thumbnailUrl: thumbnailUrl,
      type: type,
      formatLabel: formatLabel,
      fileExtension: fileExtension ?? this.fileExtension,
      filePath: filePath ?? this.filePath,
      totalBytes: totalBytes ?? this.totalBytes,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
      completedAt: completedAt ?? this.completedAt,
      url: url ?? this.url,
      audioUrl: audioUrl ?? this.audioUrl,
      videoItag: videoItag ?? this.videoItag,
      audioItag: audioItag ?? this.audioItag,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      etaSeconds: etaSeconds ?? this.etaSeconds,
    );
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'videoId': videoId,
    'title': title,
    'author': author,
    'thumbnailUrl': thumbnailUrl,
    'type': type.name,
    'formatLabel': formatLabel,
    'fileExtension': fileExtension,
    'filePath': filePath,
    'totalBytes': totalBytes,
    'receivedBytes': receivedBytes,
    'status': DownloadStatusX.name(status),
    'error': error,
    'completedAt': completedAt?.millisecondsSinceEpoch,
    'url': url,
    'audioUrl': audioUrl,
    'videoItag': videoItag,
    'audioItag': audioItag,
  };

  factory DownloadItem.fromJson(Map<dynamic, dynamic> json) => DownloadItem(
    key: json['key'] as String,
    videoId: json['videoId'] as String,
    title: json['title'] as String? ?? '',
    author: json['author'] as String? ?? '',
    thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
    type: DownloadTypeX.fromName(json['type'] as String?),
    formatLabel: json['formatLabel'] as String? ?? '',
    fileExtension: json['fileExtension'] as String? ?? 'mp4',
    filePath: json['filePath'] as String? ?? '',
    totalBytes: json['totalBytes'] as int? ?? 0,
    receivedBytes: json['receivedBytes'] as int? ?? 0,
    status: DownloadStatusX.fromName(json['status'] as String?),
    error: json['error'] as String?,
    completedAt: json['completedAt'] != null
        ? DateTime.fromMillisecondsSinceEpoch(json['completedAt'] as int)
        : null,
    url: json['url'] as String? ?? '',
    audioUrl: json['audioUrl'] as String? ?? '',
    videoItag: json['videoItag'] as int? ?? 0,
    audioItag: json['audioItag'] as int? ?? 0,
  );

  @override
  List<Object?> get props => [
    key,
    videoId,
    title,
    author,
    thumbnailUrl,
    type,
    formatLabel,
    fileExtension,
    filePath,
    totalBytes,
    receivedBytes,
    status,
    error,
    completedAt,
    url,
    audioUrl,
    videoItag,
    audioItag,
  ];
}

/// Maps low-level transfer errors to user-facing messages.
String friendlyDownloadError(Object error) {
  final text = error.toString();
  if (text.contains('HttpException: HTTP 403') ||
      text.contains('HttpException: HTTP 401')) {
    return 'Download link expired — tap retry to fetch a fresh one.';
  }
  if (text.contains('HttpException: HTTP 4')) {
    return 'The download was rejected by YouTube (HTTP error).';
  }
  if (text.contains('HttpException: HTTP 5')) {
    return 'YouTube server error. Try again in a moment.';
  }
  if (text.contains('SocketException') || text.contains('ClientException')) {
    return 'Network error — check your connection and retry.';
  }
  if (text.contains('HandshakeException')) {
    return 'Secure connection failed. Check your network and retry.';
  }
  return text;
}
