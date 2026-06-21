import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../lib/src/adapters/osm_adapter.dart';
import '../../lib/src/exceptions/exceptions.dart';
import '../../lib/src/models/coordinates.dart';
import '../../lib/src/models/map_provider.dart';

// ---------------------------------------------------------------------------
// Mock
// ---------------------------------------------------------------------------

class MockHttpClient extends Mock implements http.Client {}

// ---------------------------------------------------------------------------
// JSON fixtures
// ---------------------------------------------------------------------------

/// Sample Nominatim response — Kathmandu, Nepal
const _nominatimJson = '''
[
  {
    "place_id": "12345",
    "display_name": "Kathmandu, Nepal",
    "lat": "27.7172",
    "lon": "85.3240",
    "address": {"city": "Kathmandu", "country": "Nepal"}
  }
]
''';

/// Sample OSRM route response
const _osrmRouteJson = '''
{
  "code": "Ok",
  "routes": [
    {
      "distance": 15000.0,
      "duration": 1800.0,
      "geometry": {
        "type": "LineString",
        "coordinates": [[85.324, 27.717], [85.425, 27.800]]
      }
    }
  ]
}
''';

/// OSRM no-route response (code != 'Ok')
const _osrmNoRouteJson = '''
{"code": "NoRoute", "routes": []}
''';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

http.Response _ok(String body) => http.Response(body, 200);

http.Response _status(int code) => http.Response('Error', code);

void main() {
  late MockHttpClient mockClient;
  late OSMAdapter adapter;

  final origin = Coordinates(27.7172, 85.3240);
  final destination = Coordinates(27.8000, 85.4250);

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
  });

  setUp(() {
    mockClient = MockHttpClient();
    adapter = OSMAdapter(
      nominatimBase: 'https://nominatim.test',
      osrmBase: 'https://osrm.test',
      tileBase: 'https://tile.test',
      httpClient: mockClient,
    );
  });

  // -------------------------------------------------------------------------
  // 1. searchPlaces — valid Nominatim response → returns List<Place> with
  //    correct fields
  //    Validates: Requirements 4.1, 4.2
  // -------------------------------------------------------------------------
  group('searchPlaces', () {
    test('valid Nominatim response returns List<Place> with correct fields',
        () async {
      when(() => mockClient.get(any()))
          .thenAnswer((_) async => _ok(_nominatimJson));

      final places = await adapter.searchPlaces('Kathmandu');

      expect(places, hasLength(1));
      final place = places.first;
      expect(place.id, equals('12345'));
      expect(place.name, equals('Kathmandu, Nepal'));
      expect(place.coordinates.latitude, closeTo(27.7172, 1e-4));
      expect(place.coordinates.longitude, closeTo(85.3240, 1e-4));
      expect(place.provider, equals(MapProvider.osm));
      // address derived from address.city and address.country
      expect(place.address, contains('Kathmandu'));
      expect(place.address, contains('Nepal'));
    });

    // -----------------------------------------------------------------------
    // 2. searchPlaces — empty array response → returns empty list, no exception
    //    Validates: Requirements 4.1, 4.2
    // -----------------------------------------------------------------------
    test('empty array response returns empty list without throwing', () async {
      when(() => mockClient.get(any()))
          .thenAnswer((_) async => _ok('[]'));

      final places = await adapter.searchPlaces('nowhere');

      expect(places, isEmpty);
    });
  });

  // -------------------------------------------------------------------------
  // 3. getRoute — valid OSRM response → Route with correct distance/duration
  //    Validates: Requirements 4.3, 4.4
  // -------------------------------------------------------------------------
  group('getRoute', () {
    test('valid OSRM response returns Route with correct distance and duration',
        () async {
      when(() => mockClient.get(any()))
          .thenAnswer((_) async => _ok(_osrmRouteJson));

      final route = await adapter.getRoute(origin, destination);

      expect(route.totalDistanceMeters, closeTo(15000.0, 1e-1));
      expect(route.totalDurationSeconds, closeTo(1800.0, 1e-1));
      expect(route.provider, equals(MapProvider.osm));
      expect(route.segments, hasLength(1));
      final segment = route.segments.first;
      expect(segment.distanceMeters, closeTo(15000.0, 1e-1));
      expect(segment.durationSeconds, closeTo(1800.0, 1e-1));
    });

    // -----------------------------------------------------------------------
    // 4. getRoute — no route (code != 'Ok') → throws NoRouteFoundException
    //    with origin/destination in message
    //    Validates: Requirements 4.3, 4.5
    // -----------------------------------------------------------------------
    test(
        'NoRoute response throws NoRouteFoundException with origin and destination in message',
        () async {
      when(() => mockClient.get(any()))
          .thenAnswer((_) async => _ok(_osrmNoRouteJson));

      expect(
        () => adapter.getRoute(origin, destination),
        throwsA(
          isA<NoRouteFoundException>()
              .having(
                (e) => e.message,
                'message contains origin',
                contains(origin.toString()),
              )
              .having(
                (e) => e.message,
                'message contains destination',
                contains(destination.toString()),
              )
              .having((e) => e.origin, 'origin field', equals(origin))
              .having(
                  (e) => e.destination, 'destination field', equals(destination)),
        ),
      );
    });
  });

  // -------------------------------------------------------------------------
  // 5. HTTP 404 → throws MapServiceException(statusCode: 404)
  // 6. HTTP 500 → throws MapServiceException(statusCode: 500)
  //    Validates: Requirements 4.1, 4.3
  // -------------------------------------------------------------------------
  group('HTTP error responses', () {
    test('HTTP 404 throws MapServiceException with statusCode 404', () async {
      when(() => mockClient.get(any()))
          .thenAnswer((_) async => _status(404));

      expect(
        () => adapter.searchPlaces('test'),
        throwsA(
          isA<MapServiceException>()
              .having((e) => e.statusCode, 'statusCode', equals(404))
              .having((e) => e.provider, 'provider', equals(MapProvider.osm)),
        ),
      );
    });

    test('HTTP 500 throws MapServiceException with statusCode 500', () async {
      when(() => mockClient.get(any()))
          .thenAnswer((_) async => _status(500));

      expect(
        () => adapter.searchPlaces('test'),
        throwsA(
          isA<MapServiceException>()
              .having((e) => e.statusCode, 'statusCode', equals(500))
              .having((e) => e.provider, 'provider', equals(MapProvider.osm)),
        ),
      );
    });
  });

  // -------------------------------------------------------------------------
  // 7. Timeout → throws MapServiceException(statusCode: 0) with "timed out"
  //    Validates: Requirement 4.7
  // -------------------------------------------------------------------------
  group('timeout handling', () {
    test(
        'TimeoutException from client throws MapServiceException with statusCode 0 and "timed out" in message',
        () async {
      when(() => mockClient.get(any())).thenAnswer((_) async {
        throw TimeoutException('timed out');
      });

      expect(
        () => adapter.searchPlaces('test'),
        throwsA(
          isA<MapServiceException>()
              .having((e) => e.statusCode, 'statusCode', equals(0))
              .having(
                (e) => e.message.toLowerCase(),
                'message contains "timed out"',
                contains('timed out'),
              )
              .having((e) => e.provider, 'provider', equals(MapProvider.osm)),
        ),
      );
    });
  });
}
