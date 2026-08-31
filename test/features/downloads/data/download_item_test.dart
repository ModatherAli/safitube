import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/features/downloads/data/models/download_item.dart';

void main() {
  group('downloadKey helper', () {
    test('formats key correctly', () {
      final key = downloadKey(videoId: 'abc1234', type: DownloadType.video, formatLabel: '720p');
      expect(key, 'abc1234|video|720p');

      final audioKey = downloadKey(
        videoId: 'xyz987',
        type: DownloadType.audio,
        formatLabel: '128kbps',
      );
      expect(audioKey, 'xyz987|audio|128kbps');
    });
  });

  group('downloadFileName helper', () {
    test('sanitizes illegal filename characters and replaces spaces', () {
      final filename = downloadFileName(
        title: 'Learn Flutter: Part <1> / "Best" Guide * 2026?|',
        videoId: 'vid123',
        type: DownloadType.video,
        formatLabel: '1080p',
        fileExtension: 'mp4',
      );
      expect(filename, contains('vid123-video-1080p.mp4'));
      expect(filename, isNot(contains(':')));
      expect(filename, isNot(contains('<')));
      expect(filename, isNot(contains('>')));
      expect(filename, isNot(contains('"')));
      expect(filename, isNot(contains('/')));
      expect(filename, isNot(contains('?')));
      expect(filename, isNot(contains('|')));
      expect(filename, isNot(contains('*')));
    });

    test('truncates extremely long titles to 40 characters', () {
      final longTitle = 'A' * 100;
      final filename = downloadFileName(
        title: longTitle,
        videoId: 'v1',
        type: DownloadType.audio,
        formatLabel: '128kbps',
        fileExtension: 'm4a',
      );
      expect(filename.startsWith('A' * 40), isTrue);
      expect(filename.endsWith('-v1-audio-128kbps.m4a'), isTrue);
    });
  });

  group('DownloadType & DownloadStatus extensions', () {
    test('DownloadType fromName and name', () {
      expect(DownloadType.video.name, 'video');
      expect(DownloadType.audio.name, 'audio');
      expect(DownloadTypeX.fromName('video'), DownloadType.video);
      expect(DownloadTypeX.fromName('audio'), DownloadType.audio);
      expect(DownloadTypeX.fromName('unknown'), DownloadType.video);
      expect(DownloadTypeX.fromName(null), DownloadType.video);
    });

    test('DownloadStatus fromName and name', () {
      expect(DownloadStatusX.name(DownloadStatus.pending), 'pending');
      expect(DownloadStatusX.name(DownloadStatus.downloading), 'downloading');
      expect(DownloadStatusX.name(DownloadStatus.completed), 'completed');
      expect(DownloadStatusX.name(DownloadStatus.failed), 'failed');

      expect(DownloadStatusX.fromName('downloading'), DownloadStatus.downloading);
      expect(DownloadStatusX.fromName('completed'), DownloadStatus.completed);
      expect(DownloadStatusX.fromName('failed'), DownloadStatus.failed);
      expect(DownloadStatusX.fromName('unknown'), DownloadStatus.pending);
      expect(DownloadStatusX.fromName(null), DownloadStatus.pending);
    });
  });

  group('DownloadItem serialization and helpers', () {
    const item = DownloadItem(
      key: 'vid1|video|720p',
      videoId: 'vid1',
      title: 'Sample Video',
      author: 'Sample Author',
      thumbnailUrl: 'https://example.com/thumb.jpg',
      type: DownloadType.video,
      formatLabel: '720p',
      fileExtension: 'mp4',
      filePath: 'sample-vid1-video-720p.mp4',
      totalBytes: 1000,
      receivedBytes: 500,
      status: DownloadStatus.downloading,
      url: 'https://example.com/stream',
    );

    test('progress calculates correctly', () {
      expect(item.progress, 0.5);

      final zeroTotal = item.copyWith(totalBytes: 0, receivedBytes: 50);
      expect(zeroTotal.progress, 0.0);

      final clamped = item.copyWith(totalBytes: 100, receivedBytes: 200);
      expect(clamped.progress, 1.0);
    });

    test('isActive and isCompleted flags', () {
      expect(item.isActive, isTrue);
      expect(item.isCompleted, isFalse);

      final pending = item.copyWith(status: DownloadStatus.pending);
      expect(pending.isActive, isTrue);
      expect(pending.isCompleted, isFalse);

      final completed = item.copyWith(status: DownloadStatus.completed);
      expect(completed.isActive, isFalse);
      expect(completed.isCompleted, isTrue);

      final failed = item.copyWith(status: DownloadStatus.failed);
      expect(failed.isActive, isFalse);
      expect(failed.isCompleted, isFalse);
    });

    test('toJson and fromJson round-trip', () {
      final json = item.toJson();
      final fromJson = DownloadItem.fromJson(json);

      expect(fromJson.key, item.key);
      expect(fromJson.videoId, item.videoId);
      expect(fromJson.title, item.title);
      expect(fromJson.author, item.author);
      expect(fromJson.thumbnailUrl, item.thumbnailUrl);
      expect(fromJson.type, item.type);
      expect(fromJson.formatLabel, item.formatLabel);
      expect(fromJson.fileExtension, item.fileExtension);
      expect(fromJson.filePath, item.filePath);
      expect(fromJson.totalBytes, item.totalBytes);
      expect(fromJson.receivedBytes, item.receivedBytes);
      expect(fromJson.status, item.status);
      expect(fromJson.url, item.url);
    });

    test('copyWith updates properties properly', () {
      final completedTime = DateTime(2026, 8, 31);
      final updated = item.copyWith(
        receivedBytes: 1000,
        status: DownloadStatus.completed,
        completedAt: completedTime,
      );

      expect(updated.receivedBytes, 1000);
      expect(updated.status, DownloadStatus.completed);
      expect(updated.completedAt, completedTime);
      expect(updated.key, item.key);
    });
  });
}
