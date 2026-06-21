/// A geographic coordinate with latitude and longitude values.
class Coordinates {
  /// The latitude in degrees, ranging from -90.0 (south) to 90.0 (north).
  final double latitude;

  /// The longitude in degrees, ranging from -180.0 (west) to 180.0 (east).
  final double longitude;

  /// Creates a [Coordinates] instance with validated [latitude] and [longitude].
  ///
  /// Throws [ArgumentError] if [latitude] is outside [-90, 90] or
  /// [longitude] is outside [-180, 180].
  factory Coordinates(double latitude, double longitude) {
    if (latitude < -90 || latitude > 90) {
      throw ArgumentError.value(
        latitude,
        'latitude',
        'Latitude must be between -90 and 90, got $latitude',
      );
    }
    if (longitude < -180 || longitude > 180) {
      throw ArgumentError.value(
        longitude,
        'longitude',
        'Longitude must be between -180 and 180, got $longitude',
      );
    }
    return Coordinates._internal(latitude, longitude);
  }

  const Coordinates._internal(this.latitude, this.longitude);

  /// Creates a [Coordinates] instance from a JSON map.
  ///
  /// Expects keys `'latitude'` and `'longitude'` with numeric values.
  /// Throws [ArgumentError] if values are out of range.
  factory Coordinates.fromJson(Map<String, dynamic> json) {
    return Coordinates(
      (json['latitude'] as num).toDouble(),
      (json['longitude'] as num).toDouble(),
    );
  }

  /// Converts this [Coordinates] instance to a JSON map.
  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Coordinates &&
          runtimeType == other.runtimeType &&
          latitude == other.latitude &&
          longitude == other.longitude;

  @override
  int get hashCode => latitude.hashCode ^ longitude.hashCode;

  @override
  String toString() => 'Coordinates(latitude: $latitude, longitude: $longitude)';
}
