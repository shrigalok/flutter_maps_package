import '../models/coordinates.dart';
import '../models/map_provider.dart';
import '../models/route.dart';

// ignore: unused_import — imported so exception types appear in dartdoc output
import '../exceptions/exceptions.dart'
    show MapServiceException, NoRouteFoundException, ScopeViolationException;

/// High-level service for computing routes and turn-by-turn directions.
abstract class RoutingService {
  /// Returns a [Route] between [origin] and [destination].
  ///
  /// [provider] overrides the default active provider for this call.
  ///
  /// Throws [NoRouteFoundException] when no route exists between the two
  /// coordinates.
  /// Throws [ScopeViolationException] when a coordinate is outside the active
  /// scope.
  /// Throws [MapServiceException] on provider error or timeout.
  Future<Route> getRoute(
    Coordinates origin,
    Coordinates destination, {
    MapProvider? provider,
  });

  /// Returns turn-by-turn [DirectionStep]s for [route].
  ///
  /// [provider] overrides the default active provider for this call.
  ///
  /// Throws [MapServiceException] on provider error or timeout.
  Future<List<DirectionStep>> getDirections(
    Route route, {
    MapProvider? provider,
  });
}
