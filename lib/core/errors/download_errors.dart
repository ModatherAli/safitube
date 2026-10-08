/// Download-specific error wording. Transfer errors are matched on text
/// because googlevideo failures arrive as generic HttpExceptions.
library;

import 'app_failure.dart';

/// Maps low-level transfer errors to user-facing messages. Never leaks raw
/// exception text — the previous fallback returned `error.toString()`, which
/// could expose signed URLs.
String friendlyDownloadError(Object error) {
  if (error is AppFailure) return error.message;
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
  return 'The download failed. Please try again.';
}
