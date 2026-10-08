import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/core/errors/app_failure.dart';
import 'package:safitube/core/errors/download_errors.dart';

void main() {
  group('AppFailure.from', () {
    test('passes AppFailure through unchanged', () {
      const original = AppFailure(FailureKind.rateLimited, 'limited');
      final mapped = AppFailure.from(original);
      expect(identical(original, mapped), isTrue);
    });

    test('maps TimeoutException to a timeout message', () {
      final failure = AppFailure.from(TimeoutException('t'));
      expect(failure.kind, FailureKind.timeout);
      expect(failure.message, contains('timed out'));
    });

    test('maps socket errors to a network message', () {
      final failure = AppFailure.from(Exception('SocketException: Connection failed'));
      expect(failure.kind, FailureKind.network);
      expect(failure.message, AppFailure.offlineMessage);
    });

    test('maps VideoUnplayableException to restricted', () {
      final failure = AppFailure.from(Exception('VideoUnplayableException'));
      expect(failure.kind, FailureKind.restricted);
    });

    test('never leaks raw exception text into the message', () {
      final failure = AppFailure.from(
        Exception('https://r1.googlevideo.com/videoplayback?signature=SECRET'),
      );
      expect(failure.message.contains('signature'), isFalse);
      expect(failure.message.contains('googlevideo'), isFalse);
    });
  });

  group('AppFailure.fromStatus', () {
    test('429 maps to rate limited', () {
      final f = AppFailure.fromStatus(429);
      expect(f.kind, FailureKind.rateLimited);
    });

    test('403 maps to rate limited (bot checks)', () {
      final f = AppFailure.fromStatus(403);
      expect(f.kind, FailureKind.rateLimited);
    });

    test('404 maps to unavailable', () {
      final f = AppFailure.fromStatus(404);
      expect(f.kind, FailureKind.unavailable);
    });

    test('5xx maps to upstream', () {
      final f = AppFailure.fromStatus(503);
      expect(f.kind, FailureKind.upstream);
    });
  });

  group('friendlyDownloadError', () {
    test('maps expired-link errors', () {
      final message = friendlyDownloadError(
        Exception('HttpException: HTTP 403'),
      );
      expect(message, contains('expired'));
    });

    test('maps network errors', () {
      final message = friendlyDownloadError(Exception('SocketException'));
      expect(message, contains('Network'));
    });

    test('falls back to a generic message instead of raw text', () {
      final message = friendlyDownloadError(
        Exception('https://r1.googlevideo.com/videoplayback?signature=SECRET'),
      );
      expect(message.contains('signature'), isFalse);
      expect(message.contains('googlevideo'), isFalse);
    });
  });
}