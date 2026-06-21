import '../models/admin_unit.dart';
import '../models/bounding_box.dart';
import '../models/cache_stats.dart';
import '../models/camera_position.dart';
import '../models/download_task.dart';
import '../models/map_provider.dart';
import '../models/offline_region.dart';

/// Controls a mounted map widget: provider selection, camera movement, tile
/// cache management, offline region downloads, and administrative scoping.
abstract class MapController {
  // ---------------------------------------------------------------------------
  // Provider management
  // ---------------------------------------------------------------------------

  /// The [MapProvider] currently in use.
  MapProvider get activeProvider;

  /// Switches the active map provider to [provider].
  Future<void> setProvider(MapProvider provider);

  // ---------------------------------------------------------------------------
  // Camera
  // ---------------------------------------------------------------------------

  /// The current camera position (centre, zoom, bearing, tilt).
  CameraPosition get cameraPosition;

  /// Animates the camera to [position].
  Future<void> moveTo(CameraPosition position);

  // ---------------------------------------------------------------------------
  // Cache
  // ---------------------------------------------------------------------------

  /// Evicts all cached tiles and returns the number of tiles removed.
  Future<int> clearCache();

  /// Returns statistics about the current tile cache.
  Future<CacheStats> getCacheStats();

  // ---------------------------------------------------------------------------
  // Offline downloads
  // ---------------------------------------------------------------------------

  /// Queues a download of all tiles inside [boundingBox] for zoom levels
  /// [minZoom]–[maxZoom].
  DownloadTask downloadRegion(BoundingBox boundingBox, int minZoom, int maxZoom);

  /// Queues a download of tiles covering [trail] with a [bufferMeters] corridor
  /// on each side, for zoom levels [minZoom]–[maxZoom].
  DownloadTask downloadTrailRegion(
    Trail trail,
    double bufferMeters,
    int minZoom,
    int maxZoom,
  );

  /// Queues a download of tiles for the geographic extent of [unit], for zoom
  /// levels [minZoom]–[maxZoom].
  DownloadTask downloadAdminRegion(AdminUnit unit, int minZoom, int maxZoom);

  /// Returns all previously downloaded bounding-box regions.
  Future<List<OfflineRegion>> listOfflineRegions();

  /// Returns all previously downloaded trail regions.
  Future<List<OfflineRegion>> listTrailRegions();

  /// Deletes the offline region identified by [regionId] and returns the
  /// number of tiles removed.
  Future<int> deleteOfflineRegion(String regionId);

  // ---------------------------------------------------------------------------
  // Scoping
  // ---------------------------------------------------------------------------

  /// Restricts map interactions (search, routing) to the geographic extent of
  /// [unit].  Pass `null` to remove any active filter.
  Future<void> setAdminFilter(AdminUnit? unit);
}
