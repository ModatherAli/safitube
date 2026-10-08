import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../../domain/repositories/search_history_repository.dart';

/// Hive-backed recent-search history. Read is tolerant of unexpected record
/// types; writes keep the newest [maxEntries] entries.
class HiveSearchHistoryRepository implements SearchHistoryRepository {
  HiveSearchHistoryRepository({Box<List>? box}) : _box = box ?? _defaultBox();

  static const boxName = 'search_history';
  static const _key = 'queries';
  static const maxEntries = 8;

  final Box<List> _box;

  static Box<List> _defaultBox() => Hive.box<List>(boxName);

  @override
  Future<List<String>> read() async {
    final raw = _box.get(_key);
    if (raw == null) return const [];
    return raw.whereType<String>().toList(growable: false);
  }

  @override
  Future<void> add(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;

    final items = (await read())
        .where((e) => e.toLowerCase() != q.toLowerCase())
        .toList(growable: true);
    items.insert(0, q);
    if (items.length > maxEntries) {
      items.length = maxEntries;
    }
    await _box.put(_key, items);
  }

  @override
  Future<void> remove(String query) async {
    final items = (await read()).toList(growable: true)..remove(query);
    await _box.put(_key, items);
  }

  @override
  Future<void> clear() => _box.delete(_key);
}
