import 'tile_key.dart';

/// An entry in the tile cache index, representing metadata for a single cached
/// tile.
///
/// All timestamps are UTC.
class TileCacheEntry {
  /// The tile this entry describes.
  final TileKey key;

  /// The size of the stored (compressed) tile data, in bytes.
  final int sizeBytes;

  /// The UTC time at which the tile was first fetched from the network.
  final DateTime fetchedAt;

  /// The UTC time at which the tile was last accessed (read from cache).
  final DateTime lastAccessedAt;

  const TileCacheEntry({
    required this.key,
    required this.sizeBytes,
    required this.fetchedAt,
    required this.lastAccessedAt,
  });

  @override
  String toString() =>
      'TileCacheEntry(key: ${key.z}/${key.x}/${key.y}, '
      'sizeBytes: $sizeBytes, fetchedAt: $fetchedAt, '
      'lastAccessedAt: $lastAccessedAt)';
}
