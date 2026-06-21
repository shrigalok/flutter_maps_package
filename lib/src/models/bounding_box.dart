import 'dart:math';

import 'coordinates.dart';

/// An axis-aligned geographic bounding box defined by two corners.
///
/// The [southwest] corner has the smaller latitude and longitude values,
/// while the [northeast] corner has the larger values.
class BoundingBox {
  /// The south-west (lower-left) corner of the bounding box.
  final Coordinates southwest;

  /// The north-east (upper-right) corner of the bounding box.
  final Coordinates northeast;

  /// Creates a [BoundingBox] from [southwest] and [northeast] corners.
  const BoundingBox({
    required this.southwest,
    required this.northeast,
  });

  /// Returns `true` if [point] is inside or on the boundary of this box.
  ///
  /// Checks latitude in [southwest.latitude, northeast.latitude] and
  /// longitude in [southwest.longitude, northeast.longitude].
  bool contains(Coordinates point) {
    return point.latitude >= southwest.latitude &&
        point.latitude <= northeast.latitude &&
        point.longitude >= southwest.longitude &&
        point.longitude <= northeast.longitude;
  }

  /// Returns a new [BoundingBox] expanded outward by [meters] in all directions.
  ///
  /// Uses an approximate meter-to-degree conversion:
  /// - latDelta = meters / 111320.0
  /// - lngDelta = meters / (111320.0 * cos(southwest.latitude * π / 180))
  ///
  /// The resulting coordinates are clamped to valid lat/lng ranges.
  BoundingBox expand(double meters) {
    final latDelta = meters / 111320.0;
    final lngDelta =
        meters / (111320.0 * cos(southwest.latitude * pi / 180));

    final newSwLat = (southwest.latitude - latDelta).clamp(-90.0, 90.0);
    final newSwLng = (southwest.longitude - lngDelta).clamp(-180.0, 180.0);
    final newNeLat = (northeast.latitude + latDelta).clamp(-90.0, 90.0);
    final newNeLng = (northeast.longitude + lngDelta).clamp(-180.0, 180.0);

    return BoundingBox(
      southwest: Coordinates(newSwLat, newSwLng),
      northeast: Coordinates(newNeLat, newNeLng),
    );
  }

  /// Returns `true` if this bounding box is geometrically valid, i.e.
  /// [southwest.latitude] ≤ [northeast.latitude] and
  /// [southwest.longitude] ≤ [northeast.longitude].
  bool isValid() {
    return southwest.latitude <= northeast.latitude &&
        southwest.longitude <= northeast.longitude;
  }

  /// Creates a [BoundingBox] from a JSON map.
  factory BoundingBox.fromJson(Map<String, dynamic> json) {
    return BoundingBox(
      southwest:
          Coordinates.fromJson(json['southwest'] as Map<String, dynamic>),
      northeast:
          Coordinates.fromJson(json['northeast'] as Map<String, dynamic>),
    );
  }

  /// Serialises this bounding box to a JSON map.
  Map<String, dynamic> toJson() => {
        'southwest': southwest.toJson(),
        'northeast': northeast.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BoundingBox &&
          runtimeType == other.runtimeType &&
          southwest == other.southwest &&
          northeast == other.northeast;

  @override
  int get hashCode => Object.hash(southwest, northeast);

  @override
  String toString() => 'BoundingBox(sw: $southwest, ne: $northeast)';
}
