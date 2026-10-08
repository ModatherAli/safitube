/// Number/date/duration formatting shared across the app.
///
/// Consolidates the previously-duplicated `_formatBytes` (4 copies),
/// `_formatViews`/`_fmtViews` (3 copies) and `_parseCompactNumber` (2 copies).
library;

/// '0 B', '12.3 KB', '4.5 MB', '1.2 GB'.
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes >= 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '$bytes B';
}

/// Compact view label: '7M views', '932K views', '812 views'.
String compactViews(int views) => '${compactCount(views)} views';

/// Bare compact number: '7M', '932K', '812'. No trailing ".0".
String compactCount(int value) {
  String compact(double n, String suffix) {
    var s = n.toStringAsFixed(1);
    if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
    return '$s$suffix';
  }

  if (value >= 1000000000) return compact(value / 1000000000, 'B');
  if (value >= 1000000) return compact(value / 1000000, 'M');
  if (value >= 1000) return compact(value / 1000, 'K');
  return '$value';
}

/// Parses count labels into an absolute number.
///
/// Handles compact formats ("932K views", "7M", "1.2B") and comma-grouped
/// full numbers ("932,000"). Returns null when no number is found
/// (e.g. "No views"), or [fallback] when given.
int? parseCompactCount(String? text, {int? fallback}) {
  if (text == null) return fallback;
  final normalized = text.replaceAll(',', '');
  final match = RegExp(r'([\d.]+)\s*([KMB])?').firstMatch(normalized);
  if (match == null) return fallback;
  final numVal = double.tryParse(match.group(1) ?? '');
  if (numVal == null) return fallback;
  switch (match.group(2)?.toUpperCase()) {
    case 'K':
      return (numVal * 1000).toInt();
    case 'M':
      return (numVal * 1000000).toInt();
    case 'B':
      return (numVal * 1000000000).toInt();
    default:
      return numVal.toInt();
  }
}

/// 'h:mm:ss' for an hour or more, otherwise 'm:ss'.
String formatDuration(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (d.inHours > 0) return '${d.inHours}:$m:$s';
  return '${d.inMinutes}:$s';
}

/// Parses a YouTube duration label ('1:23:45', '12:34') to a [Duration].
/// Returns null for unparsable input.
Duration? parseDurationLabel(String? text) {
  if (text == null || text.isEmpty) return null;
  final parts = text.split(':');
  if (parts.length > 3 || parts.isEmpty) return null;
  var seconds = 0;
  for (final part in parts) {
    final v = int.tryParse(part);
    if (v == null) return null;
    seconds = seconds * 60 + v;
  }
  return Duration(seconds: seconds);
}

/// 'd/M/yyyy' — the app-wide short date style.
String formatDate(DateTime d) => '${d.day}/${d.month}/${d.year}';
