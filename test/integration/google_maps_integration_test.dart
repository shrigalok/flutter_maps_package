import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import 'package:flutter_maps_package/src/adapters/google_maps_adapter.dart';
import 'package:flutter_maps_package/src/exceptions/exceptions.dart';
import 'package:flutter_maps_package/src/models/coordinates.dart';

// ---------------------------------------------------------------------------
// Mock
// ---------------------------------------------------------------------------

class MockHttpClient extends Mock implements http.Client {}

// ---------------------------------------------------------------------------
// Sample JSON helpers
// ---------------------------------------------------------------------------

/// Returns a well-formed Places Text Search API response with one result.
String _placesResponseJson({
  String placeId = 'ChIJN1t_tDeuEmsRUsoyG83frY4',
  String name = 'Google Sydney',
  String address = '48 Pirrama Rd, Pyrmont NSW 2009, Australia',
  double lat = -33.866651,
  double lng = 151.195827,
}) =>
    jsonEncode({
      'results': [
        {
          'place_id': placeId,
          'name': name,
          'formatted_address': address,
          'geometry': {
            'location': {'lat': lat, 'lng': lng},
          },
        }
      ],
      'status': 'OK',
    });

/// Returns a Places response with an empty results list.
String _emptyPlacesResponseJson() => jsonEncode({
      'results': <dynamic>[],
      'status': 'ZERO_RESULTS',
    });

/// Returns a well-formed Directions API response with one route/leg.
String _directionsResponseJson({
  int distanceValue = 12345,
  int durationValue = 678,
  String encodedPolyline = '',
}) =>
    jsonEncode({
      'routes': [
        {
          'legs': [
            {
              'distance': {'text': '12.3 km', 'value': distanceValue},
              'duration': {'text': '11 mins', 'value': durationValue},
            }
          ],
          'overview_polyline': {'points': encodedPolyline},
        }
      ],
      'status': 'OK',
    });

/// Returns a Directions API response with an empty routes list (no route found).
String _noRouteResponseJson() => jsonEncode({
      'routes': <dynamic>[],
      'status': 'ZERO_RESULTS',
    });

// ---------------------------------------------------------------------------
// Convenience factory
// ---------------------------------------------------------------------------

/// Builds a [GoogleMapsAdapter] wired to [mockClient].
GoogleMapsAdapter _makeAdapter(MockHttpClient mockClient) =>
    GoogleMapsAdapter(apiKey: 'test-api-key', httpClient: mockClient);

/// Creates a fake 200-OK [http.Response] with [body].
http.Response _ok(String body) =>
    http.Response(body, 200, reasonPhrase: 'OK');

/// Creates a fake error [http.Response] with [statusCode].
http.Response _error(int statusCode) =>
    http.Response('Error', statusCode, reasonPhrase: 'Error');

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  late MockHttpClient mockClient;
  late GoogleMapsAdapter adapter;

  setUpAll(() {
    // Required by mocktail for any Uri arguments.
    registerFallbackValue(Uri.parse('https://example.com'));
  });

  setUp(() {
    mockClient = MockHttpClient();
    adapter = _makeAdapter(mockClient);
  });

  // -------------------------------------------------------------------------
  // searchPlaces
  // -------------------------------------------------------------------------

  group('searchPlaces', () {
    test('valid response returns correct List<Place> with non-null String fields',
        () async {
      when(() => mockClient.get(any())).thenAnswer(
        (_) async => _ok(_placesResponseJson()),
      );

      final places = await adapter.searchPlaces('Google Sydney');

      expect(places, hasLength(1));
      final place = places.first;
      expect(place.id, isA<String>());
      expect(place.name, isA<String>());
      expect(place.address, isA<String>());
      expect(place.id, equals('ChIJN1t_tDeuEmsRUsoyG83frY4'));
      expect(place.name, equals('Google Sydney'));
      expect(place.address,
          equals('48 Pirrama Rd, Pyrmont NSW 2009, Australia'));
      expect(place.coordinates.latitude, closeTo(-33.866651, 0.0001));
      expect(place.coordinates.longitude, closeTo(151.195827, 0.0001));
    });

    test('empty results returns empty list without throwing', () async {
      when(() => mockClient.get(any())).thenAnswer(
        (_) async => _ok(_emptyPlacesResponseJson()),
      );

      final places = await adapter.searchPlaces('nowhere');

      expect(places, isEmpty);
    });
  });

  // -------------------------------------------------------------------------
  // getRoute
  // -------------------------------------------------------------------------

  group('getRoute', () {
    final origin = Coordinates(37.7749, -122.4194); // San Francisco
    final destination = Coordinates(34.0522, -118.2437); // Los Angeles

    test('valid response returns Route with correct distance and duration',
        () async {
      when(() => mockClient.get(any())).thenAnswer(
        (_) async => _ok(_directionsResponseJson(
          distanceValue: 12345,
          durationValue: 678,
        )),
      );

      final route = await adapter.getRoute(origin, destination);

      expect(route.totalDistanceMeters, equals(12345.0));
      expect(route.totalDurationSeconds, equals(678.0));
      expect(route.segments, hasLength(1));
    });

    test('no routes in JSON throws NoRouteFoundException', () async {
      when(() => mockClient.get(any())).thenAnswer(
        (_) async => _ok(_noRouteResponseJson()),
      );

      expect(
        () => adapter.getRoute(origin, destination),
        throwsA(isA<NoRouteFoundException>()),
      );
    });
  });

  // -------------------------------------------------------------------------
  // HTTP error status codes
  // -------------------------------------------------------------------------

  group('HTTP error responses', () {
    final origin = Coordinates(37.7749, -122.4194);
    final destination = Coordinates(34.0522, -118.2437);

    test('HTTP 400 throws MapServiceException with statusCode 400', () async {
      when(() => mockClient.get(any())).thenAnswer(
        (_) async => _error(400),
      );

      expect(
        () => adapter.getRoute(origin, destination),
        throwsA(
          isA<MapServiceException>().having(
            (e) => e.statusCode,
            'statusCode',
            equals(400),
          ),
        ),
      );
    });

    test('HTTP 500 throws MapServiceException with statusCode 500', () async {
      when(() => mockClient.get(any())).thenAnswer(
        (_) async => _error(500),
      );

      expect(
        () => adapter.getRoute(origin, destination),
        throwsA(
          isA<MapServiceException>().having(
            (e) => e.statusCode,
            'statusCode',
            equals(500),
          ),
        ),
      );
    });
  });

  // -------------------------------------------------------------------------
  // Timeout simulation
  // -------------------------------------------------------------------------

  group('timeout', () {
    test(
        'request timeout throws MapServiceException with statusCode 0 and '
        'message containing "timed out"', () async {
      when(() => mockClient.get(any())).thenAnswer(
        (_) async {
          // Simulate a timeout by throwing TimeoutException directly;
          // the adapter's .timeout() wraps the Future, so we replicate
          // the scenario by making the mock itself throw TimeoutException.
          throw TimeoutException('Request timed out', const Duration(seconds: 30));
        },
      );

      expect(
        () => adapter.searchPlaces('test'),
        throwsA(
          isA<MapServiceException>()
              .having((e) => e.statusCode, 'statusCode', equals(0))
              .having(
                (e) => e.message.toLowerCase(),
                'message (lowercase)',
                contains('timed out'),
              ),
        ),
      );
    });
  });
}
