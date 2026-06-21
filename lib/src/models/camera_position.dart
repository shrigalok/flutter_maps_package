import 'coordinates.dart';

/// Represents the camera's position over the map.
class CameraPosition {
  /// The geographic center of the camera's view.
  final Coordinates center;

  /// The zoom level, in the range [0, 22].
  final double zoom;

  /// The bearing (rotation) in degrees clockwise from north, in [0, 360).
  final double bearing;

  /// The tilt (pitch) of the camera in degrees from vertical, in [0, 90].
  final double tilt;

  const CameraPosition({
    required this.center,
    required this.zoom,
    this.bearing = 0.0,
    this.tilt = 0.0,
  });

  /// Creates a [CameraPosition] from a JSON map.
  factory CameraPosition.fromJson(Map<String, dynamic> json) {
    return CameraPosition(
      center: Coordinates.fromJson(json['center'] as Map<String, dynamic>),
      zoom: (json['zoom'] as num).toDouble(),
      bearing: (json['bearing'] as num? ?? 0.0).toDouble(),
      tilt: (json['tilt'] as num? ?? 0.0).toDouble(),
    );
  }

  /// Converts this [CameraPosition] to a JSON map.
  Map<String, dynamic> toJson() => {
        'center': center.toJson(),
        'zoom': zoom,
        'bearing': bearing,
        'tilt': tilt,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CameraPosition &&
          runtimeType == other.runtimeType &&
          center == other.center &&
          zoom == other.zoom &&
          bearing == other.bearing &&
          tilt == other.tilt;

  @override
  int get hashCode => Object.hash(center, zoom, bearing, tilt);

  @override
  String toString() =>
      'CameraPosition(center: $center, zoom: $zoom, '
      'bearing: $bearing, tilt: $tilt)';
}
