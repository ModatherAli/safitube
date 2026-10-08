/// Small helpers for reading InnerTube JSON payloads, shared by the search
/// and channel parsers. Previously copy-pasted between repositories.
library;

/// Concatenates a `runs` list into a single string.
String innertubeRunsText(dynamic node) {
  if (node == null) return '';
  if (node['runs'] case final List runs?) {
    return runs.map((r) => r['text'] ?? '').join();
  }
  return node['simpleText'] as String? ?? '';
}

/// Returns `simpleText` if present, otherwise the concatenated runs text.
String? innertubeSimpleText(dynamic node) {
  if (node == null) return null;
  return node['simpleText'] as String? ?? innertubeRunsText(node);
}

/// Best-effort text read: `simpleText`, then `runs`, then `content`.
String? innertubeText(dynamic node) {
  if (node == null) return null;
  return node['simpleText'] as String? ??
      (node['runs'] != null ? innertubeRunsText(node) : null) ??
      node['content'] as String?;
}

/// Walks a decoded InnerTube payload looking up a slash-delimited key path,
/// e.g. `'contents/twoColumnBrowseResultsRenderer/tabs'`. Returns null when
/// any segment is missing. Array indices are addressed as numeric segments.
dynamic innertubeGet(dynamic root, String path) {
  dynamic node = root;
  for (final segment in path.split('/')) {
    if (node is List) {
      final index = int.tryParse(segment);
      if (index == null || index >= node.length) return null;
      node = node[index];
    } else if (node is Map) {
      node = node[segment];
    } else {
      return null;
    }
    if (node == null) return null;
  }
  return node;
}

/// Recursively collects the first `continuationItemRenderer` token found in
/// [node]. InnerTube nests continuation items at varying depths depending on
/// layout, so a bounded depth-first walk is the reliable extraction.
String? findContinuationToken(dynamic node, {int depth = 0, int maxDepth = 14}) {
  if (depth > maxDepth) return null;
  if (node is Map<String, dynamic>) {
    final token = node['continuationItemRenderer']?['continuationEndpoint']?['continuationCommand']?['token']
        as String?;
    if (token != null && token.isNotEmpty) return token;
    for (final child in node.values) {
      final found = findContinuationToken(child, depth: depth + 1, maxDepth: maxDepth);
      if (found != null) return found;
    }
  } else if (node is List) {
    for (final child in node) {
      final found = findContinuationToken(child, depth: depth + 1, maxDepth: maxDepth);
      if (found != null) return found;
    }
  }
  return null;
}
