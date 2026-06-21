import 'dart:typed_data';

import '../models/bounding_box.dart';
import '../models/coordinates.dart';
import '../models/map_provider.dart';
import '../models/place.dart';
import '../models/route.dart';

/// Adapter that each map provider (Google Maps, OSM, etc.) must implement
/// to expose tile fetching, geocoding, and routing to the package internals.
abstract class MapProviderAdapter {
  /// The [MapProvider] this adapter backs.
  MapProvider get provider;

  /// Fetches the raw PNG/WebP tile bytes for the given tile coordinates.
  ///
  /// [x] and [y] are the tile column and row indices; [zoom] is the zoom level.
  Future<Uint8List> fetchTile(int x, int y, int zoom);

  /// Searches for places matching [query], optionally restricted to
  /// [boundingBox].
  Future<List<Place>> searchPlaces(String query, {BoundingBox? boundingBox});

  /// Returns a [Route] from [origin] to [destination].
  Future<Route> getRoute(Coordinates origin, Coordinates destination);

  /// Returns the turn-by-turn [DirectionStep]s for the given [route].
  Future<List<DirectionStep>> getDirections(Route route);
}
