import 'coordinates.dart';
import 'map_provider.dart';

/// Represents a named geographic location returned by a search or geocoding
/// operation.
class Place {
  /// A provider-specific identifier for this place.
  final String id;

  /// The human-readable name of the place. Empty string if unavailable.
  final String name;

  /// The formatted address of the place. Empty string if unavailable.
  final String address;

  /// The geographic coordinates of the place.
  final Coordinates coordinates;

  /// The map provider that returned this place.
  final MapProvider provider;

  const Place({
    required this.id,
    required this.name,
    required this.address,
    required this.coordinates,
    required this.provider,
  });

  /// Creates a [Place] from a JSON map.
  factory Place.fromJson(Map<String, dynamic> json) {
    return Place(
      id: json['id'] as String,
      name: json['name'] as String,
      address: json['address'] as String,
      coordinates:
          Coordinates.fromJson(json['coordinates'] as Map<String, dynamic>),
      provider: MapProvider.values.byName(json['provider'] as String),
    );
  }

  /// Converts this [Place] to a JSON map.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'address': address,
        'coordinates': coordinates.toJson(),
        'provider': provider.name,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Place &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          address == other.address &&
          coordinates == other.coordinates &&
          provider == other.provider;

  @override
  int get hashCode =>
      Object.hash(id, name, address, coordinates, provider);

  @override
  String toString() =>
      'Place(id: $id, name: $name, address: $address, '
      'coordinates: $coordinates, provider: $provider)';
}
