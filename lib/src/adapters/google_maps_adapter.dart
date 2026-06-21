import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../exceptions/exceptions.dart';
import '../interfaces/map_provider_adapter.dart';
import '../models/bounding_box.dart';
import '../models/coordinates.dart';
import '../models/map_provider.dart';
import '../models/place.dart';
import '../models/route.dart';

/// Google Maps implementation of [MapProviderAdapter].
///
/// Fetches tiles via the Static Maps API, searches places via the Places
/// Text Search API, and computes routes via the Directions API.
class GoogleMapsAdapter implements MapProviderAdapter {
  /// The Google Maps API key used for all requests.
  final String _apiKey;

  /// The HTTP client used for all network requests.
  final http.Client _httpClient;

  /// Creates a [GoogleMapsAdapter] with the required [apiKey].
  ///
  /// An optional [httpClient] can be provided for testing or custom
  /// configuration; if omitted a default [http.Client] is created internally.
  GoogleMapsAdapter({
    required String apiKey,
    http.Client? httpClient,
  })  : _apiKey = apiKey,
        _httpClient = httpClient ?? http.Client();

  @override
  MapProvider get provider => MapProvider.googleMaps;

  // ---------------------------------------------------------------------------
  // Tile fetching
  // ---------------------------------------------------------------------------

  @override
  Future<Uint8List> fetchTile(int x, int y, int zoom) async {
    final center = _tileToLatLng(x, y, zoom);
    final uri = Uri.https('maps.googleapis.com', '/maps/api/staticmap', {
      'center': '${center.latitude},${center.longitude}',
      'zoom': '$zoom',
      'size': '256x256',
      'key': _apiKey,
    });

    final response = await _request(uri);
    return response.bodyBytes;
  }

  // ---------------------------------------------------------------------------
  // Place search
  // ---------------------------------------------------------------------------

  @override
  Future<List<Place>> searchPlaces(
    String query, {
    BoundingBox? boundingBox,
  }) async {
    final params = <String, String>{
      'query': query,
      'key': _apiKey,
    };

    if (boundingBox != null) {
      final sw = boundingBox.southwest;
      params['location'] = '${sw.latitude},${sw.longitude}';
      params['radius'] = '50000';
    }

    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/place/textsearch/json',
      params,
    );

    final response = await _request(uri);
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final results = json['results'];
    if (results == null || results is! List || results.isEmpty) {
      return [];
    }
    return results
        .cast<Map<String, dynamic>>()
        .map(_mapGooglePlace)
        .toList();
  }

  // ---------------------------------------------------------------------------
  // Routing
  // ---------------------------------------------------------------------------

  @override
  Future<Route> getRoute(
    Coordinates origin,
    Coordinates destination,
  ) async {
    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/directions/json',
      {
        'origin': '${origin.latitude},${origin.longitude}',
        'destination': '${destination.latitude},${destination.longitude}',
        'key': _apiKey,
      },
    );

    final response = await _request(uri);
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final routes = json['routes'];
    if (routes == null || routes is! List || routes.isEmpty) {
      throw NoRouteFoundException(
        message: 'No route found from $origin to $destination',
        origin: origin,
        destination: destination,
      );
    }

    return _mapGoogleRoute(
      routes.first as Map<String, dynamic>,
      origin,
      destination,
    );
  }

  @override
  Future<List<DirectionStep>> getDirections(Route route) async {
    // Derive origin/destination from the first segment's path.
    final firstSegment =
        route.segments.isNotEmpty ? route.segments.first : null;
    final path = firstSegment?.path ?? [];

    final origin =
        path.isNotEmpty ? path.first : Coordinates(0, 0);
    final destination =
        path.length > 1 ? path.last : Coordinates(0, 0);

    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/directions/json',
      {
        'origin': '${origin.latitude},${origin.longitude}',
        'destination': '${destination.latitude},${destination.longitude}',
        'key': _apiKey,
      },
    );

    final response = await _request(uri);
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final routes = json['routes'];
    if (routes == null || routes is! List || routes.isEmpty) {
      return [];
    }

    final firstRoute = routes.first as Map<String, dynamic>;
    final legs = firstRoute['legs'];
    if (legs == null || legs is! List || legs.isEmpty) {
      return [];
    }

    final firstLeg = legs.first as Map<String, dynamic>;
    final steps = firstLeg['steps'];
    if (steps == null || steps is! List) {
      return [];
    }

    return steps.cast<Map<String, dynamic>>().map((step) {
      final distanceVal =
          (step['distance'] as Map<String, dynamic>?)?['value'] as num? ?? 0;
      final durationVal =
          (step['duration'] as Map<String, dynamic>?)?['value'] as num? ?? 0;
      return DirectionStep(
        instruction: step['html_instructions'] as String? ?? '',
        distanceMeters: distanceVal.toDouble(),
        durationSeconds: durationVal.toDouble(),
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  /// Performs an HTTP GET to [uri] with a 30-second timeout.
  ///
  /// Throws [MapServiceException] on timeout, socket error, or HTTP error
  /// status (≥ 400).
  Future<http.Response> _request(Uri uri) async {
    http.Response response;
    try {
      response =
          await _httpClient.get(uri).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw MapServiceException(
        statusCode: 0,
        message: 'Request timed out',
        provider: MapProvider.googleMaps,
      );
    } on SocketException catch (e) {
      throw MapServiceException(
        statusCode: 0,
        message: e.message,
        provider: MapProvider.googleMaps,
      );
    }

    if (response.statusCode >= 400) {
      throw MapServiceException(
        statusCode: response.statusCode,
        message: 'HTTP ${response.statusCode}: ${response.reasonPhrase}',
        provider: MapProvider.googleMaps,
      );
    }

    return response;
  }

  /// Maps a Google Places result JSON entry to a [Place].
  Place _mapGooglePlace(Map<String, dynamic> json) {
    final geometry = json['geometry'] as Map<String, dynamic>? ?? {};
    final location = geometry['location'] as Map<String, dynamic>? ?? {};
    return Place(
      id: json['place_id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      address: json['formatted_address'] as String? ?? '',
      coordinates: Coordinates(
        (location['lat'] as num? ?? 0).toDouble(),
        (location['lng'] as num? ?? 0).toDouble(),
      ),
      provider: MapProvider.googleMaps,
    );
  }

  /// Maps a Google Directions route JSON object to a [Route].
  ///
  /// Decodes the overview polyline if present to build the segment path;
  /// falls back to an empty path when unavailable.
  Route _mapGoogleRoute(
    Map<String, dynamic> json,
    Coordinates origin,
    Coordinates destination,
  ) {
    final legs = json['legs'];
    final firstLeg =
        (legs is List && legs.isNotEmpty) ? legs.first as Map<String, dynamic> : <String, dynamic>{};

    final distanceMeters =
        ((firstLeg['distance'] as Map<String, dynamic>?)?['value'] as num? ?? 0)
            .toDouble();
    final durationSeconds =
        ((firstLeg['duration'] as Map<String, dynamic>?)?['value'] as num? ?? 0)
            .toDouble();

    // Decode overview polyline for the segment path.
    final overviewPolyline =
        json['overview_polyline'] as Map<String, dynamic>? ?? {};
    final encodedPoints = overviewPolyline['points'] as String? ?? '';
    final path =
        encodedPoints.isNotEmpty ? _decodePolyline(encodedPoints) : <Coordinates>[];

    final segment = RouteSegment(
      path: path,
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
    );

    return Route(
      id: '',
      segments: [segment],
      totalDistanceMeters: distanceMeters,
      totalDurationSeconds: durationSeconds,
      provider: MapProvider.googleMaps,
    );
  }

  // ---------------------------------------------------------------------------
  // Coordinate utilities
  // ---------------------------------------------------------------------------

  /// Converts tile coordinates [x], [y] at [zoom] to the lat/lng of the
  /// tile's centre.
  Coordinates _tileToLatLng(int x, int y, int zoom) {
    final n = pow(2, zoom).toDouble();
    final lng = (x + 0.5) / n * 360.0 - 180.0;
    final sinhArg = pi * (1 - 2 * (y + 0.5) / n);
    // sinh(x) = (e^x - e^(-x)) / 2
    final sinhVal = (exp(sinhArg) - exp(-sinhArg)) / 2.0;
    final latRad = atan(sinhVal);
    final lat = latRad * 180.0 / pi;
    return Coordinates(lat.clamp(-90.0, 90.0), lng.clamp(-180.0, 180.0));
  }

  /// Decodes a Google Maps encoded polyline string into a list of [Coordinates].
  ///
  /// See https://developers.google.com/maps/documentation/utilities/polylinealgorithm
  List<Coordinates> _decodePolyline(String encoded) {
    final result = <Coordinates>[];
    int index = 0;
    final len = encoded.length;
    int lat = 0;
    int lng = 0;

    while (index < len) {
      int b;
      int shift = 0;
      int result_ = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result_ |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dlat = (result_ & 1) != 0 ? ~(result_ >> 1) : (result_ >> 1);
      lat += dlat;

      shift = 0;
      result_ = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result_ |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dlng = (result_ & 1) != 0 ? ~(result_ >> 1) : (result_ >> 1);
      lng += dlng;

      final latDouble = lat / 1e5;
      final lngDouble = lng / 1e5;
      // Clamp to valid ranges before constructing Coordinates.
      result.add(Coordinates(
        latDouble.clamp(-90.0, 90.0),
        lngDouble.clamp(-180.0, 180.0),
      ));
    }

    return result;
  }
}
