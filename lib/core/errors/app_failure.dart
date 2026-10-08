/// Unified, user-facing failure type for the whole app.
///
/// Every repository and bloc throws/catches [AppFailure]; the UI only ever
/// renders [message], never raw exception text. The original error travels in
/// [cause] for logging only and must not be shown to users.
library;

import 'dart:async';
enum FailureKind {
  /// Socket / connection / DNS problems on the device side.
  network,

  /// A request exceeded its deadline.
  timeout,

  /// YouTube is throttling or blocking requests (429, bot-check 403).
  rateLimited,

  /// YouTube returned a bad status or an unexpected/changed payload.
  upstream,

  /// The requested video/channel/playlist no longer exists or is private.
  unavailable,

  /// Content exists but cannot be played here (age/region/purchase).
  restricted,

  /// Local persistence or file IO failed.
  storage,

  /// Anything not covered above.
  unknown,
}

class AppFailure implements Exception {
  const AppFailure(this.kind, this.message, {this.cause});

  final FailureKind kind;
  final String message;
  final Object? cause;

  @override
  String toString() => 'AppFailure($kind): $message';

  // ---------------------------------------------------------------------------
  // Shared user-facing messages.
  // ---------------------------------------------------------------------------

  static const offlineMessage =
      'Network error — check your connection and try again.';
  static const timeoutMessage =
      'The request timed out. Check your connection and try again.';
  static const rateLimitedMessage =
      'YouTube is temporarily limiting requests. Please try again in a moment.';
  static const upstreamMessage =
      'YouTube returned an unexpected response. Please try again.';
  static const unknownMessage = 'Something went wrong. Please try again.';

  /// Maps a low-level error (SocketException, TimeoutException, http errors,
  /// youtube_explode exceptions) to an [AppFailure] with friendly wording.
  factory AppFailure.from(Object error, {Object? cause}) {
    if (error is AppFailure) return error;
    final text = error.toString();
    if (error is TimeoutException) {
      return AppFailure(FailureKind.timeout, timeoutMessage, cause: error);
    }
    if (text.contains('SocketException') ||
        text.contains('ClientException') ||
        text.contains('Connection closed') ||
        text.contains('Network is unreachable') ||
        text.contains('Failed host lookup')) {
      return AppFailure(FailureKind.network, offlineMessage, cause: error);
    }
    if (text.contains('VideoUnavailableException') ||
        text.contains('ChannelUnavailableException') ||
        text.contains('PlaylistUnavailableException')) {
      return AppFailure(
        FailureKind.unavailable,
        'This content is unavailable. It may have been removed or made private.',
        cause: error,
      );
    }
    if (text.contains('VideoUnplayableException')) {
      return AppFailure(
        FailureKind.restricted,
        'This video cannot be played. It may be age-restricted, '
        'region-locked or require purchase.',
        cause: error,
      );
    }
    return AppFailure(FailureKind.unknown, unknownMessage, cause: error);
  }

  /// Maps an HTTP status code from YouTube endpoints to an [AppFailure].
  factory AppFailure.fromStatus(int statusCode, {Object? cause}) {
    switch (statusCode) {
      case 429:
        return AppFailure(
          FailureKind.rateLimited,
          rateLimitedMessage,
          cause: cause,
        );
      case 403:
        // InnerTube endpoints answer 403 for bot checks as well as auth.
        return AppFailure(
          FailureKind.rateLimited,
          rateLimitedMessage,
          cause: cause,
        );
      case 404:
        return AppFailure(
          FailureKind.unavailable,
          'This content is unavailable. It may have been removed or made private.',
          cause: cause,
        );
      default:
        if (statusCode >= 500) {
          return AppFailure(
            FailureKind.upstream,
            'YouTube is having trouble right now. Please try again shortly.',
            cause: cause,
          );
        }
        return AppFailure(
          FailureKind.upstream,
          upstreamMessage,
          cause: cause,
        );
    }
  }
}
