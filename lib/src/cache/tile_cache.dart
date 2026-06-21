import 'dart:io';
import 'dart:typed_data';

import 'package:dart_lz4/dart_lz4.dart' show lz4FrameEncode, lz4FrameDecode;
import 'package:sqflite/sqflite.dart';

import '../config/package_config.dart';
import '../models/cache_stats.dart';
import 'tile_key.dart';

// ---------------------------------------------------------------------------
// Abstract interface
// ---------------------------------------------------------------------------

/// A persistent, LRU-evicting on-disk tile cache.
///
/// Implementations store tile bytes compressed on disk and maintain a SQLite
/// index for size accounting and LRU eviction.
///
/// Requirements: 5.1–5.7.
abstract class TileCache {
  /// Returns the decompressed bytes for [key], or `null` if the tile is not
  /// cached.
  ///
  /// Updates `last_accessed_at` on a hit.
  /// If the tile age exceeds TTL and [PackageConfig.cacheStaleCallback] is
  /// non-null, the callback is invoked before returning the stale bytes.
  Future<Uint8List?> get(TileKey key);

  /// Stores [bytes] for [key], evicting least-recently-used tiles first if the
  /// cache would exceed [PackageConfig.cacheMaxSizeBytes].
  Future<void> put(TileKey key, Uint8List bytes);

  /// Frees at least [bytesNeeded] bytes by evicting the least-recently-used
  /// tiles.
  ///
  /// Returns the total number of bytes freed.
  Future<int> evictLru(int bytesNeeded);

  /// Deletes all cached tiles and clears the index.
  ///
  /// Returns the number of bytes freed.
  Future<int> clear();

  /// Returns a snapshot of current cache statistics.
  Future<CacheStats> stats();
}

// ---------------------------------------------------------------------------
// Implementation
// ---------------------------------------------------------------------------

/// Concrete [TileCache] backed by LZ4-compressed files and a SQLite index.
///
/// Tile files are stored at `{tilesDir}/{z}/{x}/{y}.png.lz4`.
/// The SQLite [db] must already be open and have the `tile_index` table
/// created (see [TileCacheImpl.createTable]).
///
/// Not exported from the public barrel — use the [TileCache] abstract type.
class TileCacheImpl implements TileCache {
  /// Creates a [TileCacheImpl].
  ///
  /// - [config]: package-level configuration supplying TTL and size limits.
  /// - [db]: open sqflite [Database] with the `tile_index` table present.
  /// - [tilesDir]: path to the directory where tile files are stored.
  TileCacheImpl({
    required PackageConfig config,
    required Database db,
    required String tilesDir,
  })  : _config = config,
        _db = db,
        _tilesDir = tilesDir;

  final PackageConfig _config;
  final Database _db;
  final String _tilesDir;

  // Minimum TTL enforced regardless of config value (requirement 5.4).
  static const Duration _minTtl = Duration(seconds: 60);

  // SQLite table/column names.
  static const String _table = 'tile_index';
  static const String _colKey = 'tile_key';
  static const String _colSize = 'size_bytes';
  static const String _colFetched = 'fetched_at';
  static const String _colAccessed = 'last_accessed_at';

  // -------------------------------------------------------------------------
  // Static helpers
  // -------------------------------------------------------------------------

  /// Creates the `tile_index` table in [db] if it does not already exist.
  ///
  /// Call this once when opening the database (e.g. inside `onCreate`).
  static Future<void> createTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_table (
        $_colKey      TEXT    PRIMARY KEY,
        $_colSize     INTEGER NOT NULL,
        $_colFetched  INTEGER NOT NULL,
        $_colAccessed INTEGER NOT NULL
      )
    ''');
  }

  // -------------------------------------------------------------------------
  // Private helpers
  // -------------------------------------------------------------------------

  String _keyString(TileKey key) => '${key.z}/${key.x}/${key.y}';

  File _tileFile(TileKey key) {
    final sep = Platform.pathSeparator;
    return File('$_tilesDir$sep${key.z}$sep${key.x}$sep${key.y}.png.lz4');
  }

  /// Returns the effective TTL, enforcing the 60-second minimum.
  Duration get _effectiveTtl {
    final ttl = _config.cacheTtl;
    return ttl < _minTtl ? _minTtl : ttl;
  }

  // -------------------------------------------------------------------------
  // TileCache interface
  // -------------------------------------------------------------------------

  @override
  Future<Uint8List?> get(TileKey key) async {
    final keyStr = _keyString(key);

    final rows = await _db.query(
      _table,
      columns: [_colSize, _colFetched, _colAccessed],
      where: '$_colKey = ?',
      whereArgs: [keyStr],
    );

    if (rows.isEmpty) return null;

    final row = rows.first;
    final fetchedAtMs = row[_colFetched] as int;
    final fetchedAt =
        DateTime.fromMillisecondsSinceEpoch(fetchedAtMs, isUtc: true);
    final nowUtc = DateTime.now().toUtc();
    final ageSeconds = nowUtc.difference(fetchedAt).inSeconds;

    final file = _tileFile(key);
    if (!file.existsSync()) {
      // Index entry exists but file is gone — clean up index and return null.
      await _db.delete(_table, where: '$_colKey = ?', whereArgs: [keyStr]);
      return null;
    }

    // Decompress and read bytes.
    final compressed = await file.readAsBytes();
    final bytes = Uint8List.fromList(lz4FrameDecode(compressed));

    // Update last_accessed_at.
    final nowMs = nowUtc.millisecondsSinceEpoch;
    await _db.update(
      _table,
      {_colAccessed: nowMs},
      where: '$_colKey = ?',
      whereArgs: [keyStr],
    );

    // Check staleness and invoke callback if tile is past TTL.
    final ttlSeconds = _effectiveTtl.inSeconds;
    if (ageSeconds > ttlSeconds) {
      _config.cacheStaleCallback?.call(key, ageSeconds);
    }

    return bytes;
  }

  @override
  Future<void> put(TileKey key, Uint8List bytes) async {
    // Evict if needed before writing.
    await _evictIfNeeded(bytes.length);

    // LZ4-compress and write file.
    final compressed = lz4FrameEncode(bytes);
    final file = _tileFile(key);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(compressed, flush: true);

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await _db.insert(
      _table,
      {
        _colKey: _keyString(key),
        _colSize: compressed.length,
        _colFetched: nowMs,
        _colAccessed: nowMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<int> evictLru(int bytesNeeded) async {
    int freed = 0;

    while (freed < bytesNeeded) {
      final rows = await _db.rawQuery(
        'SELECT $_colKey, $_colSize FROM $_table '
        'ORDER BY $_colAccessed ASC LIMIT 1',
      );
      if (rows.isEmpty) break;

      final row = rows.first;
      final keyStr = row[_colKey] as String;
      final sizeBytes = row[_colSize] as int;

      // Delete the tile file.
      final parts = keyStr.split('/');
      if (parts.length == 3) {
        final z = int.tryParse(parts[0]);
        final x = int.tryParse(parts[1]);
        final y = int.tryParse(parts[2]);
        if (z != null && x != null && y != null) {
          final file = _tileFile((z: z, x: x, y: y));
          if (file.existsSync()) {
            await file.delete();
          }
        }
      }

      // Remove from index.
      await _db.delete(_table, where: '$_colKey = ?', whereArgs: [keyStr]);

      freed += sizeBytes;
    }

    return freed;
  }

  @override
  Future<int> clear() async {
    // Sum all sizes before deleting.
    final sumRows = await _db.rawQuery(
      'SELECT SUM($_colSize) as total FROM $_table',
    );
    final total = (sumRows.first['total'] as int?) ?? 0;

    // Delete all tile files inside tilesDir.
    final dir = Directory(_tilesDir);
    if (dir.existsSync()) {
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) {
          await entity.delete();
        }
      }
    }

    // Clear the index.
    await _db.delete(_table);

    return total;
  }

  @override
  Future<CacheStats> stats() async {
    final rows = await _db.rawQuery(
      'SELECT SUM($_colSize) as total_size, '
      'COUNT(*) as tile_count, '
      'MIN($_colFetched) as oldest_fetched '
      'FROM $_table',
    );

    if (rows.isEmpty) {
      return const CacheStats(
        sizeBytes: 0,
        tileCount: 0,
        oldestTileTimestamp: '',
      );
    }

    final row = rows.first;
    final totalSize = (row['total_size'] as int?) ?? 0;
    final tileCount = (row['tile_count'] as int?) ?? 0;
    final oldestFetchedMs = row['oldest_fetched'] as int?;

    String oldestTimestamp = '';
    if (oldestFetchedMs != null && tileCount > 0) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        oldestFetchedMs,
        isUtc: true,
      );
      oldestTimestamp = dt.toIso8601String();
    }

    return CacheStats(
      sizeBytes: totalSize,
      tileCount: tileCount,
      oldestTileTimestamp: oldestTimestamp,
    );
  }

  // -------------------------------------------------------------------------
  // Private helpers
  // -------------------------------------------------------------------------

  /// Evicts LRU tiles until the cache has enough headroom for [incomingBytes].
  Future<void> _evictIfNeeded(int incomingBytes) async {
    final sumRows = await _db.rawQuery(
      'SELECT SUM($_colSize) as total FROM $_table',
    );
    int currentSize = (sumRows.first['total'] as int?) ?? 0;
    final limit = _config.cacheMaxSizeBytes;

    while (currentSize + incomingBytes > limit) {
      final rows = await _db.rawQuery(
        'SELECT $_colKey, $_colSize FROM $_table '
        'ORDER BY $_colAccessed ASC LIMIT 1',
      );
      if (rows.isEmpty) break;

      final row = rows.first;
      final keyStr = row[_colKey] as String;
      final sizeBytes = row[_colSize] as int;

      // Delete the tile file.
      final parts = keyStr.split('/');
      if (parts.length == 3) {
        final z = int.tryParse(parts[0]);
        final x = int.tryParse(parts[1]);
        final y = int.tryParse(parts[2]);
        if (z != null && x != null && y != null) {
          final file = _tileFile((z: z, x: x, y: y));
          if (file.existsSync()) {
            await file.delete();
          }
        }
      }

      // Remove from index.
      await _db.delete(_table, where: '$_colKey = ?', whereArgs: [keyStr]);

      currentSize -= sizeBytes;
    }
  }
}
