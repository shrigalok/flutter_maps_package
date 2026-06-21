import '../models/coordinates.dart';
import '../models/bounding_box.dart';
import '../models/map_provider.dart';

/// Base class for all exceptions thrown by the flutter_maps_package.
///
/// Implements [Exception] so callers can catch either [FlutterMapsException]
/// specifically or the broader [Exception] type.
abstract class FlutterMapsException implements Exception {
  /// A human-readable description of the error.
  String get message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when the package fails to initialise correctly.
///
/// Typically raised when [FlutterMapsPackage.initialize] is called with
/// invalid configuration or when a required native dependency is unavailable.
class InitializationException extends FlutterMapsException {
  /// A human-readable description of the initialisation failure.
  @override
  final String message;

  /// Creates an [InitializationException] with the given [message].
  InitializationException(this.message);

  @override
  String toString() => 'InitializationException: $message';
}

/// Thrown when a map service (geocoding, routing, tile fetch, etc.) returns
/// an error response.
///
/// Carries the HTTP-like [statusCode] returned by the provider and the
/// [provider] that raised the error.
class MapServiceException extends FlutterMapsException {
  /// A human-readable description of the service error.
  @override
  final String message;

  /// The status code returned by the map service (e.g. 401, 404, 429).
  final int statusCode;

  /// The map provider that returned the error.
  final MapProvider provider;

  /// Creates a [MapServiceException] with the given [message], [statusCode],
  /// and [provider].
  MapServiceException({
    required this.message,
    required this.statusCode,
    required this.provider,
  });

  @override
  String toString() =>
      'MapServiceException: $message '
      '(statusCode: $statusCode, provider: ${provider.name})';
}

/// Thrown when the routing service cannot find a valid route between two
/// coordinates.
class NoRouteFoundException extends FlutterMapsException {
  /// A human-readable description of why no route was found.
  @override
  final String message;

  /// The starting point of the requested route.
  final Coordinates origin;

  /// The intended end point of the requested route.
  final Coordinates destination;

  /// Creates a [NoRouteFoundException] for a route between [origin] and
  /// [destination], with the supplied [message].
  NoRouteFoundException({
    required this.message,
    required this.origin,
    required this.destination,
  });

  @override
  String toString() =>
      'NoRouteFoundException: $message '
      '(origin: $origin, destination: $destination)';
}

/// Thrown when an operation would use a coordinate that lies outside the
/// currently active bounding-box scope.
class ScopeViolationException extends FlutterMapsException {
  /// A human-readable description of the scope violation.
  @override
  final String message;

  /// The coordinate that violated the active scope.
  final Coordinates violatingCoordinate;

  /// The bounding box that defines the currently active scope.
  final BoundingBox activeBoundingBox;

  /// Creates a [ScopeViolationException] for the given [violatingCoordinate]
  /// and [activeBoundingBox], with the supplied [message].
  ScopeViolationException({
    required this.message,
    required this.violatingCoordinate,
    required this.activeBoundingBox,
  });

  @override
  String toString() =>
      'ScopeViolationException: $message '
      '(violatingCoordinate: $violatingCoordinate, '
      'activeBoundingBox: $activeBoundingBox)';
}
