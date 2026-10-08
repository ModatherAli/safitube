import 'dart:convert';

/// Extracts `ytInitialData` from a YouTube HTML page.
///
/// The previous implementation used a non-greedy regex
/// (`var ytInitialData\s*=\s*(\{.+?\});</script>`), which stops at the first
/// `});</script>` sequence — including ones that occur inside a JSON string —
/// and failed to decode. This extractor instead scans forward from the
/// opening brace with balanced-brace tracking (string- and escape-aware),
/// which survives arbitrary JSON content.
Map<String, dynamic>? extractYtInitialData(String html) {
  const markers = [
    'var ytInitialData = ',
    'var ytInitialData=',
    'window["ytInitialData"] = ',
    'window["ytInitialData"]=',
    "window['ytInitialData'] = ",
    "window['ytInitialData']=",
  ];

  for (final marker in markers) {
    final markerIndex = html.indexOf(marker);
    if (markerIndex == -1) continue;

    final jsonStart = html.indexOf('{', markerIndex + marker.length);
    if (jsonStart == -1) continue;

    final jsonEnd = _matchingBraceEnd(html, jsonStart);
    if (jsonEnd == -1) continue;

    try {
      final decoded = jsonDecode(html.substring(jsonStart, jsonEnd + 1));
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } on FormatException {
      // Try the next marker.
    }
  }
  return null;
}

/// Returns the index of the `}` that balances the `{` at [start], or -1.
int _matchingBraceEnd(String s, int start) {
  var depth = 0;
  var inString = false;
  var escaped = false;
  for (var i = start; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (c == 0x5C) {
        escaped = true;
      } else if (c == 0x22) {
        inString = false;
      }
      continue;
    }
    switch (c) {
      case 0x22: // "
        inString = true;
      case 0x7B: // {
        depth++;
      case 0x7D: // }
        depth--;
        if (depth == 0) return i;
    }
  }
  return -1;
}
