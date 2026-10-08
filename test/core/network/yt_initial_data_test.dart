import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/core/network/yt_initial_data.dart';

void main() {
  group('extractYtInitialData', () {
    test('parses a standard var ytInitialData payload', () {
      const html = '<html><script>'
          'var ytInitialData = {"a": 1, "b": {"c": "x"}};'
          '</script></html>';
      final data = extractYtInitialData(html);
      expect(data, isNotNull);
      expect(data!['a'], 1);
      expect(data['b']['c'], 'x');
    });

    test('parses the window["ytInitialData"] variant', () {
      const html = 'window["ytInitialData"] = {"ok": true};</script>';
      final data = extractYtInitialData(html);
      expect(data, isNotNull);
      expect(data!['ok'], true);
    });

    test('survives a closing-brace sequence inside a JSON string', () {
      // The old non-greedy regex stopped at the first '});</script>' even
      // when it appeared inside a string literal.
      const html =
          'var ytInitialData = {"text": "code });</script> end", "n": 2};'
          '</script>';
      final data = extractYtInitialData(html);
      expect(data, isNotNull);
      expect(data!['text'], 'code });</script> end');
      expect(data['n'], 2);
    });

    test('survives braces inside strings while balancing', () {
      const html = 'var ytInitialData = {"a": "{ } {", "b": [1, {"c": 2}]};';
      final data = extractYtInitialData(html);
      expect(data, isNotNull);
      expect(data!['b'], isA<List<dynamic>>());
      expect(data['b'][1]['c'], 2);
    });

    test('handles escaped quotes in strings', () {
      const html =
          r'var ytInitialData = {"a": "quote \" inside", "b": {"deep": 1}};';
      final data = extractYtInitialData(html);
      expect(data, isNotNull);
      expect(data!['b']['deep'], 1);
    });

    test('returns null when no payload is present', () {
      expect(extractYtInitialData('<html>nothing here</html>'), isNull);
    });

    test('returns null for truncated JSON', () {
      const html = 'var ytInitialData = {"a": 1;';
      expect(extractYtInitialData(html), isNull);
    });
  });
}
