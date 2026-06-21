import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../cache/tile_cache.dart';
import '../config/package_config.dart';
import '../interfaces/map_provider_adapter.dart';
import '../models/admin_unit.dart';
import '../models/bounding_box.dart';
import '../models/coordinates.dart';
import '../models/download_task.dart';
import '../models/offline_region.dart';
import 'download_task_impl.dart';
import 'tile_estimator.dart';

/// Manages offline region downloads and SQLite persistence.
///
/// Responsibilities:
/// - Validate and initiate region downloads ([downloadRegion],
///   [downloadAdminRegion]).
/// - Persist completed regions to the `offline_regions` SQLite table.
/// - List and delete persisted regions ([listOfflineRegions],
///   [listTrailRegions], [deleteOfflineRegion]).
///
/// Requirements: 6.1–6.9, 7.1–7.9, 11.14.
///
/// Not exported from the public barrel — internal implementation detail.
class OfflineRegionManager {
  // -------------------------------------------------------------------------
  // Dependencies
  // -------------------------------------------------------------------------

  final MapProviderAdapter _adapter;
  final TileCache _tileCache;
  final TileEstimator _tileEstimator;
  final PackageConfig _config;
  final Database _db;
  final String _tilesDir;

  // -------------------------------------------------------------------------
  // SQLite table / column constants
  // -------------------------------------------------------------------------

  static const String _table = 'offline_regions';
  static const String _colId = 'id';
  static const String _colBbox = 'bounding_box';
  static const String _colMinZoom = 'min_zoom';
  static const String _colMaxZoom = 'max_zoom';
  static const String _colTotalSize = 'total_size_bytes';
  static const String _colTimestamp = 'download_timestamp';
  static const String _colTrail = 'trail';
  static const String _colTrailName = 'trail_name';

  // -------------------------------------------------------------------------
  // Constructor
  // -------------------------------------------------------------------------

  OfflineRegionManager({
    required MapProviderAdapter adapter,
    required TileCache tileCache,
    required TileEstimator tileEstimator,
    required PackageConfig config,
    required Database db,
    required String tilesDir,
  })  : _adapter = adapter,
        _tileCache = tileCache,
        _tileEstimator = tileEstimator,
        _config = config,
        _db = db,
        _tilesDir = tilesDir;

  // -------------------------------------------------------------------------
  // Static helpers
  // -------------------------------------------------------------------------

  /// Creates the `offline_regions` table if it does not already exist.
  ///
  /// Call this once when the database is opened.
  static Future<void> createTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_table (
        $_colId         TEXT    PRIMARY KEY,
        $_colBbox       TEXT    NOT NULL,
        $_colMinZoom    INTEGER NOT NULL,
        $_colMaxZoom    INTEGER NOT NULL,
        $_colTotalSize  INTEGER NOT NULL DEFAULT 0,
        $_colTimestamp  TEXT    NOT NULL,
        $_colTrail      TEXT,
        $_colTrailName  TEXT
      )
    ''');
  }

  // -------------------------------------------------------------------------
  // Public API
  // -------------------------------------------------------------------------

  /// Initiates a tile download for the given [bbox] across zoom levels
  /// [[minZoom], [maxZoom]].
  ///
  /// Optionally associates the region with a [trail] path and [trailName].
  ///
  /// Returns a [DownloadTask] whose [DownloadTask.events] stream emits
  /// [DownloadComplete] on success or [DownloadError] on failure.
  ///
  /// Throws [ArgumentError] if zoom parameters are invalid.
  DownloadTask downloadRegion(
    BoundingBox bbox,
    int minZoom,
    int maxZoom, {
    Trail? trail,
    String? trailName,
  }) {
    _validateZoom(minZoom, maxZoom);

    final estimatedBytes = _tileEstimator.estimatedBytes(bbox, minZoom, maxZoom);

    final impl = DownloadTaskImpl(
      DateTime.now().millisecondsSinceEpoch.toString(),
    );

    Future.microtask(() async {
      // Space check: current cache size + estimated download must not exceed limit.
      final cacheStats = await _tileCache.stats();
      if (estimatedBytes + cacheStats.sizeBytes > _config.cacheMaxSizeBytes) {
        impl.emitError(
          'Estimated download size of $estimatedBytes bytes would exceed '
          'CacheMaxSize of ${_config.cacheMaxSizeBytes} bytes',
        );
        return;
      }

      final tiles = _enumerateTiles(bbox, minZoom, maxZoom).toList();
      final total = tiles.length;
      int downloaded = 0;
      int totalSizeBytes = 0;

      for (final tile in tiles) {
        if (impl.isCancelled) return; // retain already-cached tiles

        final (z, x, y) = tile;
        late final Uint8List bytes;
        try {
          bytes = await _adapter.fetchTile(x, y, z);
        } catch (e) {
          impl.emitError(
            'Network failure fetching tile ($x, $y, $z): $e',
          );
          return;
        }

        await _tileCache.put((z: z, x: x, y: y), bytes);

        totalSizeBytes += bytes.length;
        downloaded++;
        impl.emitProgress(downloaded, total);
      }

      // Persist region to DB with up to 3 retries.
      final region = OfflineRegion(
        id: impl.id,
        boundingBox: bbox,
        minZoom: minZoom,
        maxZoom: maxZoom,
        totalSizeBytes: totalSizeBytes,
        downloadTimestamp: DateTime.now().toUtc(),
        trail: trail,
        trailName: trailName,
      );

      bool persisted = false;
      for (int attempt = 1; attempt <= 3; attempt++) {
        try {
          await _insertRegion(region, trail);
          persisted = true;
          break;
        } catch (_) {
          if (attempt < 3) {
            await Future<void>.delayed(const Duration(seconds: 1));
          }
        }
      }

      if (!persisted) {
        impl.emitError('Failed to persist region after 3 attempts');
        return;
      }

      impl.emitComplete(region);
    });

    return impl.toDownloadTask();
  }

  /// Initiates a tile download for the bounding box of [unit].
  ///
  /// Delegates to [downloadRegion] after validating zoom parameters.
  ///
  /// Throws [ArgumentError] if zoom parameters are invalid.
  DownloadTask downloadAdminRegion(
    AdminUnit unit,
    int minZoom,
    int maxZoom,
  ) {
    _validateZoom(minZoom, maxZoom);
    return downloadRegion(unit.boundingBox, minZoom, maxZoom);
  }

  /// Returns all persisted offline regions.
  Future<List<OfflineRegion>> listOfflineRegions() async {
    final rows = await _db.query(_table);
    return rows.map(_rowToRegion).toList();
  }

  /// Returns only regions that have an associated trail.
  Future<List<OfflineRegion>> listTrailRegions() async {
    final rows = await _db.query(
      _table,
      where: '$_colTrail IS NOT NULL',
    );
    return rows.map(_rowToRegion).toList();
  }

  /// Deletes the region with [regionId], removing its tile files and DB row.
  ///
  /// Returns the number of bytes freed.
  ///
  /// Throws [ArgumentError] if [regionId] is not found.
  Future<int> deleteOfflineRegion(String regionId) async {
    final rows = await _db.query(
      _table,
      where: '$_colId = ?',
      whereArgs: [regionId],
    );

    if (rows.isEmpty) {
      throw ArgumentError('Unknown region: $regionId');
    }

    final region = _rowToRegion(rows.first);

    // Delete tile files for all tiles in this region.
    for (final tile in _enumerateTiles(
      region.boundingBox,
      region.minZoom,
      region.maxZoom,
    )) {
      final (z, x, y) = tile;
      final sep = Platform.pathSeparator;
      final file = File('$_tilesDir$sep${z}$sep${x}$sep${y}.png.lz4');
      if (file.existsSync()) {
        await file.delete();
      }
    }

    await _db.delete(_table, where: '$_colId = ?', whereArgs: [regionId]);

    return region.totalSizeBytes;
  }

  // -------------------------------------------------------------------------
  // Private helpers
  // -------------------------------------------------------------------------

  /// Validates that zoom levels satisfy `0 <= minZoom <= maxZoom <= 22`.
  void _validateZoom(int minZoom, int maxZoom) {
    if (minZoom < 0 || maxZoom > 22 || minZoom > maxZoom) {
      throw ArgumentError(
        'Invalid zoom range: minZoom=$minZoom, maxZoom=$maxZoom. '
        'Must satisfy 0 <= minZoom <= maxZoom <= 22.',
      );
    }
  }

  /// Inserts [region] into the `offline_regions` table.
  Future<void> _insertRegion(OfflineRegion region, Trail? trail) async {
    await _db.insert(
      _table,
      {
        _colId: region.id,
        _colBbox: jsonEncode(region.boundingBox.toJson()),
        _colMinZoom: region.minZoom,
        _colMaxZoom: region.maxZoom,
        _colTotalSize: region.totalSizeBytes,
        _colTimestamp: region.downloadTimestamp.toUtc().toIso8601String(),
        _colTrail: trail != null
            ? jsonEncode(trail.map((c) => c.toJson()).toList())
            : null,
        _colTrailName: region.trailName,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deserializes a SQLite row into an [OfflineRegion].
  OfflineRegion _rowToRegion(Map<String, dynamic> row) {
    final bboxJson =
        jsonDecode(row[_colBbox] as String) as Map<String, dynamic>;
    final trailJson = row[_colTrail] as String?;

    Trail? trail;
    if (trailJson != null) {
      final list = jsonDecode(trailJson) as List<dynamic>;
      trail = list
          .map((e) => Coordinates.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return OfflineRegion(
      id: row[_colId] as String,
      boundingBox: BoundingBox.fromJson(bboxJson),
      minZoom: row[_colMinZoom] as int,
      maxZoom: row[_colMaxZoom] as int,
      totalSizeBytes: row[_colTotalSize] as int,
      downloadTimestamp: DateTime.parse(row[_colTimestamp] as String).toUtc(),
      trail: trail,
      trailName: row[_colTrailName] as String?,
    );
  }

  /// Enumerates all (z, x, y) tile coordinates covering [bbox] from
  /// [minZoom] to [maxZoom] inclusive, using the Web Mercator grid.
  Iterable<(int z, int x, int y)> _enumerateTiles(
    BoundingBox bbox,
    int minZoom,
    int maxZoom,
  ) sync* {
    for (int z = minZoom; z <= maxZoom; z++) {
      final minX = _lngToTileX(bbox.southwest.longitude, z);
      final maxX = _lngToTileX(bbox.northeast.longitude, z);
      final minY = _latToTileY(bbox.northeast.latitude, z); // Y is inverted
      final maxY = _latToTileY(bbox.southwest.latitude, z);
      for (int x = minX; x <= maxX; x++) {
        for (int y = minY; y <= maxY; y++) {
          yield (z, x, y);
        }
      }
    }
  }

  int _lngToTileX(double lng, int zoom) =>
      ((lng + 180.0) / 360.0 * (1 << zoom)).floor();

  int _latToTileY(double lat, int zoom) {
    final latRad = lat * pi / 180.0;
    return ((1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / pi) / 2.0 *
            (1 << zoom))
        .floor();
  }
}
