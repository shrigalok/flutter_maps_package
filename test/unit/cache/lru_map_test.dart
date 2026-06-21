import 'package:test/test.dart';

import '../../../lib/src/cache/lru_map.dart';

void main() {
  group('LruMap', () {
    late LruMap<String, int> map;

    setUp(() => map = LruMap<String, int>());

    test('starts empty', () {
      expect(map.length, 0);
      expect(map.keys, isEmpty);
    });

    test('put and get basic key', () {
      map.put('a', 1);
      expect(map.get('a'), 1);
      expect(map.length, 1);
    });

    test('get on missing key returns null', () {
      expect(map.get('missing'), isNull);
    });

    test('evictLru on empty map returns null', () {
      expect(map.evictLru(), isNull);
    });

    test('evictLru removes the least-recently-used (first-inserted) key', () {
      map.put('a', 1);
      map.put('b', 2);
      map.put('c', 3);

      // Evict should remove 'a' (oldest, least recently used)
      final evicted = map.evictLru();
      expect(evicted?.key, 'a');
      expect(evicted?.value, 1);
      expect(map.length, 2);
      expect(map.get('a'), isNull);
    });

    test('get promotes accessed key to most-recently-used', () {
      map.put('a', 1);
      map.put('b', 2);
      map.put('c', 3);

      // Access 'a' — it should move to end, making 'b' the LRU
      map.get('a');

      final evicted = map.evictLru();
      expect(evicted?.key, 'b',
          reason: "'b' should now be LRU after 'a' was accessed");
    });

    test('put on existing key promotes it to MRU', () {
      map.put('a', 1);
      map.put('b', 2);

      // Re-put 'a' — moves to end, making 'b' the LRU
      map.put('a', 10);

      final evicted = map.evictLru();
      expect(evicted?.key, 'b');
      expect(map.get('a'), 10);
    });

    test('remove deletes the key without affecting others', () {
      map.put('a', 1);
      map.put('b', 2);

      map.remove('a');

      expect(map.get('a'), isNull);
      expect(map.get('b'), 2);
      expect(map.length, 1);
    });

    test('keys returns all keys in LRU order (oldest first)', () {
      map.put('x', 10);
      map.put('y', 20);
      map.put('z', 30);

      expect(map.keys.toList(), ['x', 'y', 'z']);
    });

    test('successive evictions drain map in LRU order', () {
      map.put('a', 1);
      map.put('b', 2);
      map.put('c', 3);

      expect(map.evictLru()?.key, 'a');
      expect(map.evictLru()?.key, 'b');
      expect(map.evictLru()?.key, 'c');
      expect(map.evictLru(), isNull);
      expect(map.length, 0);
    });
  });
}
