/// Small in-memory TTL cache for upstream responses.
///
/// Entries record their own TTL so callers can mix lifetimes in one cache.
/// [get] returns only unexpired values; [peek] returns even-expired values
/// together with their age so blocs can implement stale-while-revalidate.
class ResponseCache {
  final int capacity;

  ResponseCache({this.capacity = 64});

  final Map<String, _CacheEntry<Object?>> _entries = {};

  /// Returns the cached value for [key] if present and not expired.
  T? get<T>(String key) {
    final entry = _entries[key];
    if (entry == null) return null;
    if (entry.age > entry.ttl) return null;
    return entry.value as T?;
  }

  /// Returns the value even when expired, plus how long ago it was stored.
  ({T value, Duration age})? peek<T>(String key) {
    final entry = _entries[key];
    if (entry == null) return null;
    return (value: entry.value as T, age: entry.age);
  }

  void set<T>(String key, T value, {required Duration ttl}) {
    if (_entries.length >= capacity) {
      // Evict the oldest entries first.
      final keys = _entries.keys.toList();
      keys.sort((a, b) => _entries[a]!.at.compareTo(_entries[b]!.at));
      for (final k in keys.take(_entries.length ~/ 4 + 1)) {
        _entries.remove(k);
      }
    }
    _entries[key] = _CacheEntry<Object?>(value, ttl, DateTime.now());
  }

  void invalidate(String key) => _entries.remove(key);

  /// Removes every entry whose key starts with [prefix].
  void invalidatePrefix(String prefix) {
    _entries.removeWhere((key, _) => key.startsWith(prefix));
  }

  void clear() => _entries.clear();
}

class _CacheEntry<T> {
  _CacheEntry(this.value, this.ttl, this.at);

  final T value;
  final Duration ttl;
  final DateTime at;

  Duration get age => DateTime.now().difference(at);
}
