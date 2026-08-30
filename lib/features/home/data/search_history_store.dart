import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// Persists the most recent search queries in a Hive box.
class SearchHistoryStore {
  SearchHistoryStore._();

  static const String boxName = 'search_history';
  static const String _key = 'queries';
  static const int maxEntries = 8;

  static Box<List> get _box => Hive.box<List>(boxName);

  static List<String> read() {
    final raw = _box.get(_key);
    if (raw == null) return const [];
    return raw.whereType<String>().toList(growable: false);
  }

  static Future<void> add(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;

    final items = read()
        .where((e) => e.toLowerCase() != q.toLowerCase())
        .toList(growable: true);
    items.insert(0, q);
    if (items.length > maxEntries) {
      items.length = maxEntries;
    }
    await _box.put(_key, items);
  }

  static Future<void> remove(String query) async {
    final items = read().toList(growable: true)..remove(query);
    await _box.put(_key, items);
  }

  static Future<void> clear() => _box.delete(_key);
}
