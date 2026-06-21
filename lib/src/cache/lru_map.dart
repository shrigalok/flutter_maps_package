import 'dart:collection';

/// A generic Least-Recently-Used (LRU) map backed by a [LinkedHashMap].
///
/// [LinkedHashMap] maintains insertion order. LRU promotion is achieved by
/// removing and re-inserting a key on [get], moving it to the end (most
/// recently used). The first key is therefore always the least recently used.
///
/// This is an internal data structure — it is not part of the public API.
class LruMap<K, V> {
  final LinkedHashMap<K, V> _map = LinkedHashMap<K, V>();

  /// Returns the number of entries currently in the map.
  int get length => _map.length;

  /// Returns an iterable of all keys in LRU order (least-recently-used first).
  Iterable<K> get keys => _map.keys;

  /// Retrieves the value associated with [key], or `null` if absent.
  ///
  /// On a hit, the entry is promoted to most-recently-used by removing and
  /// re-inserting it at the end of the insertion-order sequence.
  V? get(K key) {
    if (!_map.containsKey(key)) return null;
    final value = _map.remove(key) as V;
    _map[key] = value;
    return value;
  }

  /// Inserts or updates the entry for [key] with [value].
  ///
  /// If [key] already exists it is first removed so the re-insertion places it
  /// at the most-recently-used end.
  void put(K key, V value) {
    _map.remove(key);
    _map[key] = value;
  }

  /// Removes the entry for [key] from the map.
  void remove(K key) {
    _map.remove(key);
  }

  /// Removes and returns the least-recently-used entry (the oldest key).
  ///
  /// Returns `null` if the map is empty.
  MapEntry<K, V>? evictLru() {
    if (_map.isEmpty) return null;
    final lruKey = _map.keys.first;
    final lruValue = _map.remove(lruKey) as V;
    return MapEntry<K, V>(lruKey, lruValue);
  }
}
