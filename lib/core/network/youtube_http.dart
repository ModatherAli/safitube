import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../errors/app_failure.dart';

/// Single source of truth for InnerTube constants shared by all scraping
/// repositories. Previously duplicated (and therefore drift-prone) in three
/// repos.
class Innertube {
  const Innertube._();

  /// YouTube's public WEB client key — not a user secret.
  static const webApiKey = 'AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8';
  static const clientVersion = '2.20250620.01.00';
  static const clientName = 'WEB';

  static Map<String, String> browserHeaders() => const {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  static Map<String, dynamic> webContext() => {
    'context': {
      'client': {
        'clientName': clientName,
        'clientVersion': clientVersion,
        'hl': 'en',
        'gl': 'US',
      },
    },
  };
}

/// Shared HTTP access for the YouTube scraping repositories.
///
/// Guarantees for every request: a timeout, status-code checking before any
/// parsing, and failures surfaced as [AppFailure] with user-facing wording.
/// Raw exceptions never escape.
class YoutubeHttp {
  YoutubeHttp({http.Client? client, this.defaultTimeout = const Duration(seconds: 20)})
    : _client = client ?? http.Client();

  final http.Client _client;
  final Duration defaultTimeout;

  Future<http.Response> get(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    try {
      final res = await _client
          .get(uri, headers: headers)
          .timeout(timeout ?? defaultTimeout);
      _checkStatus(res.statusCode);
      return res;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      if (e is TimeoutException) {
        throw AppFailure.from(e, cause: e);
      }
      throw AppFailure.from(e, cause: st);
    }
  }

  Future<http.Response> post(
    Uri uri, {
    Object? body,
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    try {
      final res = await _client
          .post(uri, body: body, headers: headers)
          .timeout(timeout ?? defaultTimeout);
      _checkStatus(res.statusCode);
      return res;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      throw AppFailure.from(e, cause: st);
    }
  }

  /// GET expecting a JSON body; decode failures map to [FailureKind.upstream].
  Future<dynamic> getJson(Uri uri, {Map<String, String>? headers, Duration? timeout}) async {
    final res = await get(uri, headers: headers, timeout: timeout);
    return _decode(res.body);
  }

  /// POST expecting a JSON body (InnerTube browse/search/next endpoints).
  Future<dynamic> postJson(
    Uri uri, {
    Object? body,
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    final res = await post(uri, body: body, headers: headers, timeout: timeout);
    return _decode(res.body);
  }

  void _checkStatus(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) return;
    throw AppFailure.fromStatus(statusCode);
  }

  dynamic _decode(String body) {
    try {
      return jsonDecode(body);
    } on FormatException catch (e) {
      // Usually an HTML bot-check page instead of JSON.
      throw AppFailure(
        FailureKind.upstream,
        AppFailure.upstreamMessage,
        cause: e,
      );
    }
  }

  /// Redacts query parameters (which contain signed/stream URLs with
  /// signatures and IP-bound tokens) before anything reaches the log.
  static String redact(String text) {
    return text.replaceAllMapped(
      RegExp(r'https?://[^\s"\x27]+'),
      (m) {
        final uri = Uri.tryParse(m.group(0)!);
        if (uri == null || uri.queryParameters.isEmpty) return m.group(0)!;
        final scheme = uri.hasScheme ? uri.scheme : 'https';
        return '<$scheme://${uri.host}...redacted>';
      },
    );
  }

  /// Safe debug logging with signed-URL redaction applied.
  static void log(String tag, String message) {
    debugPrint('[$tag] ${redact(message)}');
  }

  void dispose() {
    _client.close();
  }
}
