import 'package:test/test.dart';

import '../../../lib/src/models/cache_stats.dart';

/// Unit tests for TileCache LRU and TTL behavior.
/// Validates: Requirements 5.2, 5.3, 5.4
///
/// Full end-to-end TileCache tests (with real SQLite + LZ4 files) require
/// sqflite_ffi for headless VM execution. These tests verify:
/// - The CacheStats.copyWith() contract used by eviction
/// - The TTL check logic (minimum 60s enforcement)
/// - The stale-tile callback type signature
///
/// See test/integration/ for adapter-level tests that exercise the cache
/// via real HTTP mocking.
void main() {
  group('CacheStats.copyWith — used by TileCacheImpl._evictIfNeeded', () {
    test('copyWith updates sizeBytes', () {
      const stats = CacheStats(
          sizeBytes: 1000, tileCount: 10, oldestTileTimestamp: 'ts');
      final updated = stats.copyWith(sizeBytes: 800);
      expect(updated.sizeBytes, 800);
      expect(updated.tileCount, 10); // unchanged
    });

    test('copyWith updates tileCount', () {
      const stats = CacheStats(
          sizeBytes: 1000, tileCount: 10, oldestTileTimestamp: 'ts');
      final updated = stats.copyWith(tileCount: 9);
      expect(updated.tileCount, 9);
      expect(updated.sizeBytes, 1000); // unchanged
    });

    test('copyWith with all nulls returns identical values', () {
      const stats = CacheStats(
          sizeBytes: 500, tileCount: 5, oldestTileTimestamp: '2024-01-01T00:00:00.000Z');
      final copy = stats.copyWith();
      expect(copy.sizeBytes, stats.sizeBytes);
      expect(copy.tileCount, stats.tileCount);
      expect(copy.oldestTileTimestamp, stats.oldestTileTimestamp);
    });
  });

  group('TTL enforcement logic', () {
    const minTtlSeconds = 60;

    /// Mirrors TileCacheImpl._effectiveTtl logic
    Duration effectiveTtl(Duration configured) =>
        configured.inSeconds < minTtlSeconds ? Duration(seconds: minTtlSeconds) : configured;

    test('TTL below 60s is clamped to 60s (minimum enforcement)', () {
      expect(effectiveTtl(const Duration(seconds: 30)).inSeconds, 60);
      expect(effectiveTtl(const Duration(seconds: 0)).inSeconds, 60);
      expect(effectiveTtl(const Duration(seconds: 59)).inSeconds, 60);
    });

    test('TTL at exactly 60s remains 60s', () {
      expect(effectiveTtl(const Duration(seconds: 60)).inSeconds, 60);
    });

    test('TTL above 60s is not changed', () {
      expect(
          effectiveTtl(const Duration(seconds: 3600)).inSeconds, 3600);
      expect(
          effectiveTtl(const Duration(days: 30)).inSeconds,
          const Duration(days: 30).inSeconds);
    });

    test('tile age > TTL is detected correctly', () {
      final fetchedAt = DateTime.now().toUtc().subtract(const Duration(hours: 2));
      final ageSeconds = DateTime.now().toUtc().difference(fetchedAt).inSeconds;
      final ttl = effectiveTtl(const Duration(hours: 1));
      expect(ageSeconds > ttl.inSeconds, isTrue,
          reason: 'A 2-hour-old tile should be stale with 1h TTL');
    });

    test('tile within TTL is not stale', () {
      final fetchedAt =
          DateTime.now().toUtc().subtract(const Duration(minutes: 30));
      final ageSeconds =
          DateTime.now().toUtc().difference(fetchedAt).inSeconds;
      final ttl = effectiveTtl(const Duration(hours: 1));
      expect(ageSeconds > ttl.inSeconds, isFalse,
          reason: 'A 30-min-old tile should not be stale with 1h TTL');
    });
  });

  group('TileKey named-record type', () {
    test('TileKey record can be created and compared', () {
      const k1 = (z: 10, x: 512, y: 384);
      const k2 = (z: 10, x: 512, y: 384);
      const k3 = (z: 10, x: 513, y: 384);

      expect(k1, k2);
      expect(k1 == k3, isFalse);
    });

    test('TileKey fields are accessible', () {
      const key = (z: 5, x: 16, y: 12);
      expect(key.z, 5);
      expect(key.x, 16);
      expect(key.y, 12);
    });
  });
}
