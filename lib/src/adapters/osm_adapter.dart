import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../exceptions/exceptions.dart';
import '../interfaces/map_provider_adapter.dart';
import '../models/bounding_box.dart';
import '../models/coordinates.dart';
import '../models/map_provider.dart';
import '../models/place.dart';
import '../models/route.dart';

/// Adapter that connects the package to OpenStreetMap services:
/// - Tile fetching via the OSM tile CDN
/// - Place search via Nominatim
/// - Routing via OSRM
class OSMAdapter implements MapProviderAdapter {
  final String _nominatimBase;
  final String _osrmBase;
  final String _tileBase;
  final http.Client _httpClient;

  /// Creates an [OSMAdapter].
  ///
  /// All base URLs default to the public OSM/Nominatim/OSRM endpoints.
  /// An optional [httpClient] may be provided for testing or custom configuration.
  OSMAdapter({
    String? nominatimBase,
    String? osrmBase,
    String? tileBase,
    http.Client? httpClient,
  })  : _nominatimBase = nominatimBase ?? 'https://nominatim.openstreetmap.org',
        _osrmBase = osrmBase ?? 'http://router.project-osrm.org',
        _tileBase = tileBase ?? 'https://tile.openstreetmap.org',
        _httpClient = httpClient ?? http.Client();

  @override
  MapProvider get provider => MapProvider.osm;

  // ---------------------------------------------------------------------------
  // Tile fetching
  // ---------------------------------------------------------------------------

  @override
  Future<Uint8List> fetchTile(int x, int y, int zoom) async {
    final uri = Uri.parse('$_tileBase/$zoom/$x/$y.png');
    final response = await _request(uri);
    _checkStatus(response);
    return response.bodyBytes;
  }

  // ---------------------------------------------------------------------------
  // Place search (Nominatim)
  // ---------------------------------------------------------------------------

  @override
  Future<List<Place>> searchPlaces(
    String query, {
    BoundingBox? boundingBox,
  }) async {
    final encodedQuery = Uri.encodeComponent(query);
    var url = '$_nominatimBase/search?q=$encodedQuery&format=json&limit=20';

    if (boundingBox != null) {
      final sw = boundingBox.southwest;
      final ne = boundingBox.northeast;
      url += '&viewbox=${sw.longitude},${sw.latitude},${ne.longitude},${ne.latitude}&bounded=1';
    }

    final response = await _request(Uri.parse(url));
    _checkStatus(response);

    final json = jsonDecode(response.body) as List<dynamic>;
    if (json.isEmpty) return [];
    return json
        .map((e) => _mapNominatimResult(e as Map<String, dynamic>))
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Routing (OSRM)
  // ---------------------------------------------------------------------------

  @override
  Future<Route> getRoute(
    Coordinates origin,
    Coordinates destination,
  ) async {
    final uri = Uri.parse(
      '$_osrmBase/route/v1/driving/'
      '${origin.longitude},${origin.latitude};'
      '${destination.longitude},${destination.latitude}'
      '?steps=true&overview=full&geometries=geojson',
    );

    final response = await _request(uri);
    _checkStatus(response);

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final code = json['code'] as String?;
    final routes = json['routes'] as List<dynamic>?;

    if (code != 'Ok' || routes == null || routes.isEmpty) {
      throw NoRouteFoundException(
        message: 'No route from $origin to $destination',
        origin: origin,
        destination: destination,
      );
    }

    return _mapOsrmRoute(
      routes[0] as Map<String, dynamic>,
      origin,
      destination,
    );
  }

  @override
  Future<List<DirectionStep>> getDirections(Route route) async {
    // Derive origin and destination from the first segment's path.
    final segment = route.segments.first;
    final origin = segment.path.first;
    final destination = segment.path.last;

    final uri = Uri.parse(
      '$_osrmBase/route/v1/driving/'
      '${origin.longitude},${origin.latitude};'
      '${destination.longitude},${destination.latitude}'
      '?steps=true&overview=full&geometries=geojson',
    );

    final response = await _request(uri);
    _checkStatus(response);

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final routes = json['routes'] as List<dynamic>?;
    if (routes == null || routes.isEmpty) return [];

    final legs = (routes[0] as Map<String, dynamic>)['legs'] as List<dynamic>?;
    if (legs == null || legs.isEmpty) return [];

    final steps = (legs[0] as Map<String, dynamic>)['steps'] as List<dynamic>?;
    if (steps == null) return [];

    return steps.map((s) {
      final step = s as Map<String, dynamic>;
      final maneuver = step['maneuver'] as Map<String, dynamic>?;
      final instruction =
          maneuver?['instruction'] as String? ?? step['name'] as String? ?? '';
      return DirectionStep(
        instruction: instruction,
        distanceMeters: (step['distance'] as num? ?? 0).toDouble(),
        durationSeconds: (step['duration'] as num? ?? 0).toDouble(),
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  static const _userAgent =
      'flutter_maps_package/1.0 (contact@example.com)';

  /// Executes a GET request with a 30-second timeout, throwing
  /// [MapServiceException] on timeout or network error.
  Future<http.Response> _request(Uri uri) async {
    try {
      return await _httpClient
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw MapServiceException(
        statusCode: 0,
        message: 'Request timed out',
        provider: MapProvider.osm,
      );
    } on SocketException catch (e) {
      throw MapServiceException(
        statusCode: 0,
        message: e.message,
        provider: MapProvider.osm,
      );
    }
  }

  /// Throws [MapServiceException] if the response status code is ≥ 400.
  void _checkStatus(http.Response response) {
    if (response.statusCode >= 400) {
      throw MapServiceException(
        statusCode: response.statusCode,
        message: 'HTTP ${response.statusCode}: ${response.reasonPhrase ?? ''}',
        provider: MapProvider.osm,
      );
    }
  }

  /// Maps a Nominatim JSON result to a [Place].
  Place _mapNominatimResult(Map<String, dynamic> json) {
    return Place(
      id: json['place_id']?.toString() ?? '',
      name: json['display_name'] as String? ?? '',
      address: _extractNominatimAddress(json),
      coordinates: Coordinates(
        double.tryParse(json['lat'] as String? ?? '0') ?? 0,
        double.tryParse(json['lon'] as String? ?? '0') ?? 0,
      ),
      provider: MapProvider.osm,
    );
  }

  /// Extracts a human-readable address string from a Nominatim result.
  String _extractNominatimAddress(Map<String, dynamic> json) {
    final address = json['address'] as Map<String, dynamic>?;
    if (address == null) return json['display_name'] as String? ?? '';
    final parts = <String>[
      (address['road'] ?? address['pedestrian'] ?? '') as String,
      (address['city'] ?? address['town'] ?? address['village'] ?? '')
          as String,
      (address['country'] ?? '') as String,
    ].where((s) => s.isNotEmpty).join(', ');
    return parts;
  }

  /// Maps an OSRM route JSON object to a [Route].
  Route _mapOsrmRoute(
    Map<String, dynamic> json,
    Coordinates origin,
    Coordinates destination,
  ) {
    final distance = (json['distance'] as num? ?? 0).toDouble();
    final duration = (json['duration'] as num? ?? 0).toDouble();

    // Parse GeoJSON geometry: coordinates are [lng, lat] pairs.
    final geometry = json['geometry'] as Map<String, dynamic>?;
    final rawCoords = geometry?['coordinates'] as List<dynamic>? ?? [];
    final path = rawCoords.map((c) {
      final pair = c as List<dynamic>;
      final lng = (pair[0] as num).toDouble();
      final lat = (pair[1] as num).toDouble();
      return Coordinates(lat, lng);
    }).toList();

    final segment = RouteSegment(
      path: path,
      distanceMeters: distance,
      durationSeconds: duration,
    );

    return Route(
      id: DateTime.now().toIso8601String(),
      segments: [segment],
      totalDistanceMeters: distance,
      totalDurationSeconds: duration,
      provider: MapProvider.osm,
    );
  }
}
