/// Statistics about the current state of the tile cache.
class CacheStats {
  /// The total size of all cached tiles, in bytes.
  final int sizeBytes;

  /// The number of tiles currently in the cache.
  final int tileCount;

  /// The UTC ISO 8601 timestamp of the oldest cached tile.
  final String oldestTileTimestamp;

  const CacheStats({
    required this.sizeBytes,
    required this.tileCount,
    required this.oldestTileTimestamp,
  });

  /// Returns a copy of this [CacheStats] with the specified fields replaced.
  CacheStats copyWith({
    int? sizeBytes,
    int? tileCount,
    String? oldestTileTimestamp,
  }) {
    return CacheStats(
      sizeBytes: sizeBytes ?? this.sizeBytes,
      tileCount: tileCount ?? this.tileCount,
      oldestTileTimestamp: oldestTileTimestamp ?? this.oldestTileTimestamp,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CacheStats &&
          runtimeType == other.runtimeType &&
          sizeBytes == other.sizeBytes &&
          tileCount == other.tileCount &&
          oldestTileTimestamp == other.oldestTileTimestamp;

  @override
  int get hashCode => Object.hash(sizeBytes, tileCount, oldestTileTimestamp);

  @override
  String toString() =>
      'CacheStats(sizeBytes: $sizeBytes, tileCount: $tileCount, '
      'oldestTileTimestamp: $oldestTileTimestamp)';
}
