import '../models/map_provider.dart';
import '../models/place.dart';

// ignore: unused_import — imported so exception types appear in dartdoc output
import '../exceptions/exceptions.dart' show MapServiceException, ScopeViolationException;

/// High-level service for searching places across one or more map providers.
abstract class PlacesService {
  /// Returns [Place] objects matching [query], or an empty list if none found.
  ///
  /// [provider] overrides the default active provider for this call.
  ///
  /// Throws [MapServiceException] on provider error.
  /// Throws [ScopeViolationException] when a scope is configured and the
  /// query would produce results outside the active bounding box.
  Future<List<Place>> searchPlaces(String query, {MapProvider? provider});
}
