import 'package:collection/collection.dart';

import 'coordinates.dart';
import 'map_provider.dart';

/// A single segment of a [Route], representing a polyline path with associated
/// distance and duration.
class RouteSegment {
  /// The ordered list of coordinates that make up this segment's path.
  final List<Coordinates> path;

  /// The length of this segment in meters.
  final double distanceMeters;

  /// The estimated travel time for this segment in seconds.
  final double durationSeconds;

  const RouteSegment({
    required this.path,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  /// Creates a [RouteSegment] from a JSON map.
  factory RouteSegment.fromJson(Map<String, dynamic> json) {
    return RouteSegment(
      path: (json['path'] as List<dynamic>)
          .map((e) => Coordinates.fromJson(e as Map<String, dynamic>))
          .toList(),
      distanceMeters: (json['distanceMeters'] as num).toDouble(),
      durationSeconds: (json['durationSeconds'] as num).toDouble(),
    );
  }

  /// Converts this [RouteSegment] to a JSON map.
  Map<String, dynamic> toJson() => {
        'path': path.map((c) => c.toJson()).toList(),
        'distanceMeters': distanceMeters,
        'durationSeconds': durationSeconds,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RouteSegment &&
          runtimeType == other.runtimeType &&
          const ListEquality<Coordinates>().equals(path, other.path) &&
          distanceMeters == other.distanceMeters &&
          durationSeconds == other.durationSeconds;

  @override
  int get hashCode => Object.hash(
        const ListEquality<Coordinates>().hash(path),
        distanceMeters,
        durationSeconds,
      );

  @override
  String toString() =>
      'RouteSegment(distanceMeters: $distanceMeters, '
      'durationSeconds: $durationSeconds, path: ${path.length} points)';
}

/// A single navigation instruction step within a [RouteSegment].
class DirectionStep {
  /// Human-readable navigation instruction (e.g. "Turn left onto Main St").
  final String instruction;

  /// The length of this step in meters.
  final double distanceMeters;

  /// The estimated travel time for this step in seconds.
  final double durationSeconds;

  const DirectionStep({
    required this.instruction,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  /// Creates a [DirectionStep] from a JSON map.
  factory DirectionStep.fromJson(Map<String, dynamic> json) {
    return DirectionStep(
      instruction: json['instruction'] as String,
      distanceMeters: (json['distanceMeters'] as num).toDouble(),
      durationSeconds: (json['durationSeconds'] as num).toDouble(),
    );
  }

  /// Converts this [DirectionStep] to a JSON map.
  Map<String, dynamic> toJson() => {
        'instruction': instruction,
        'distanceMeters': distanceMeters,
        'durationSeconds': durationSeconds,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DirectionStep &&
          runtimeType == other.runtimeType &&
          instruction == other.instruction &&
          distanceMeters == other.distanceMeters &&
          durationSeconds == other.durationSeconds;

  @override
  int get hashCode => Object.hash(instruction, distanceMeters, durationSeconds);

  @override
  String toString() =>
      'DirectionStep(instruction: $instruction, '
      'distanceMeters: $distanceMeters, durationSeconds: $durationSeconds)';
}

/// A navigable route between two or more points, composed of [RouteSegment]s.
class Route {
  /// A provider-specific identifier for this route.
  final String id;

  /// The ordered list of segments that make up this route.
  final List<RouteSegment> segments;

  /// The total route length in meters. 0 if unavailable.
  final double totalDistanceMeters;

  /// The total estimated travel time in seconds. 0 if unavailable.
  final double totalDurationSeconds;

  /// The map provider that computed this route.
  final MapProvider provider;

  const Route({
    required this.id,
    required this.segments,
    required this.totalDistanceMeters,
    required this.totalDurationSeconds,
    required this.provider,
  });

  /// Creates a [Route] from a JSON map.
  factory Route.fromJson(Map<String, dynamic> json) {
    return Route(
      id: json['id'] as String,
      segments: (json['segments'] as List<dynamic>)
          .map((e) => RouteSegment.fromJson(e as Map<String, dynamic>))
          .toList(),
      totalDistanceMeters: (json['totalDistanceMeters'] as num).toDouble(),
      totalDurationSeconds: (json['totalDurationSeconds'] as num).toDouble(),
      provider: MapProvider.values.byName(json['provider'] as String),
    );
  }

  /// Converts this [Route] to a JSON map.
  Map<String, dynamic> toJson() => {
        'id': id,
        'segments': segments.map((s) => s.toJson()).toList(),
        'totalDistanceMeters': totalDistanceMeters,
        'totalDurationSeconds': totalDurationSeconds,
        'provider': provider.name,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Route &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          const ListEquality<RouteSegment>().equals(segments, other.segments) &&
          totalDistanceMeters == other.totalDistanceMeters &&
          totalDurationSeconds == other.totalDurationSeconds &&
          provider == other.provider;

  @override
  int get hashCode => Object.hash(
        id,
        const ListEquality<RouteSegment>().hash(segments),
        totalDistanceMeters,
        totalDurationSeconds,
        provider,
      );

  @override
  String toString() =>
      'Route(id: $id, segments: ${segments.length}, '
      'totalDistanceMeters: $totalDistanceMeters, '
      'totalDurationSeconds: $totalDurationSeconds, provider: $provider)';
}
