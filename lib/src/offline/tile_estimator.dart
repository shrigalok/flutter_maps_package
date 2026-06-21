import 'dart:math';

import '../models/bounding_box.dart';
import '../models/coordinates.dart';
import '../models/offline_region.dart';

/// Utility class for estimating tile counts and download sizes for offline
/// map regions.
///
/// All methods use the Web Mercator (EPSG:3857) tile-numbering scheme.
class TileEstimator {
  const TileEstimator();

  /// Returns the number of tiles required to cover [bbox] at a single [zoom]
  /// level using the standard Web Mercator grid.
  int tilesForZoom(BoundingBox bbox, int zoom) {
    final minX = _lngToTileX(bbox.southwest.longitude, zoom);
    final maxX = _lngToTileX(bbox.northeast.longitude, zoom);
    final minY = _latToTileY(bbox.northeast.latitude, zoom); // Y is inverted
    final maxY = _latToTileY(bbox.southwest.latitude, zoom);
    return (maxX - minX + 1) * (maxY - minY + 1);
  }

  /// Returns the total number of tiles required to cover [bbox] for every
  /// zoom level in the inclusive range [[minZoom], [maxZoom]].
  int totalTiles(BoundingBox bbox, int minZoom, int maxZoom) {
    int total = 0;
    for (int z = minZoom; z <= maxZoom; z++) {
      total += tilesForZoom(bbox, z);
    }
    return total;
  }

  /// Returns the estimated download size in bytes for [bbox] across zoom levels
  /// [[minZoom], [maxZoom]], assuming an average of 15 KB (15 360 bytes) per
  /// tile.
  int estimatedBytes(BoundingBox bbox, int minZoom, int maxZoom) {
    return totalTiles(bbox, minZoom, maxZoom) * 15360;
  }

  /// Returns a [BoundingBox] that encloses [trail] with an outward buffer of
  /// [bufferMeters] metres on every side.
  ///
  /// The [trail] must not be empty.
  BoundingBox trailBoundingBox(Trail trail, double bufferMeters) {
    assert(trail.isNotEmpty, 'trail must not be empty');

    final minLat = trail.map((c) => c.latitude).reduce(min);
    final maxLat = trail.map((c) => c.latitude).reduce(max);
    final minLng = trail.map((c) => c.longitude).reduce(min);
    final maxLng = trail.map((c) => c.longitude).reduce(max);

    final latDelta = bufferMeters / 111320.0;
    final lngDelta = bufferMeters / (111320.0 * cos(minLat * pi / 180));

    return BoundingBox(
      southwest: Coordinates(
        (minLat - latDelta).clamp(-90.0, 90.0),
        (minLng - lngDelta).clamp(-180.0, 180.0),
      ),
      northeast: Coordinates(
        (maxLat + latDelta).clamp(-90.0, 90.0),
        (maxLng + lngDelta).clamp(-180.0, 180.0),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  int _lngToTileX(double lng, int zoom) =>
      ((lng + 180.0) / 360.0 * (1 << zoom)).floor();

  int _latToTileY(double lat, int zoom) {
    final latRad = lat * pi / 180.0;
    return ((1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / pi) / 2.0 *
            (1 << zoom))
        .floor();
  }
}
