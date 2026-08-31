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

enum DownloadStatus { pending, downloading, completed, failed }

abstract final class DownloadStatusX {
  static String name(DownloadStatus status) => switch (status) {
    DownloadStatus.pending => 'pending',
    DownloadStatus.downloading => 'downloading',
    DownloadStatus.completed => 'completed',
    DownloadStatus.failed => 'failed',
  };

  static DownloadStatus fromName(String? value) => switch (value) {
    'downloading' => DownloadStatus.downloading,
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

  bool get isCompleted => status == DownloadStatus.completed;

  bool get isActive =>
      status == DownloadStatus.pending || status == DownloadStatus.downloading;

  double get progress {
    if (totalBytes <= 0) return 0;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  DownloadItem copyWith({
    int? totalBytes,
    int? receivedBytes,
    DownloadStatus? status,
    String? error,
    DateTime? completedAt,
    String? url,
  }) {
    return DownloadItem(
      key: key,
      videoId: videoId,
      title: title,
      author: author,
      thumbnailUrl: thumbnailUrl,
      type: type,
      formatLabel: formatLabel,
      fileExtension: fileExtension,
      filePath: filePath,
      totalBytes: totalBytes ?? this.totalBytes,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      status: status ?? this.status,
      error: error,
      completedAt: completedAt ?? this.completedAt,
      url: url ?? this.url,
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
  ];
}