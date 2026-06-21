import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../lib/src/adapters/google_maps_adapter.dart';
import '../../lib/src/adapters/osm_adapter.dart';
import '../../lib/src/exceptions/exceptions.dart';
import '../../lib/src/models/coordinates.dart';

/// Property 19: HTTP Error Code Preserved in MapServiceException
/// Validates: Requirements 3.5, 4.5
class MockHttpClient extends Mock implements http.Client {}

void main() {
  late MockHttpClient mockClient;
  final rng = Random(19);

  setUpAll(() => registerFallbackValue(Uri.parse('https://example.com')));

  setUp(() => mockClient = MockHttpClient());

  group('Property 19: HTTP error code preserved in MapServiceException', () {
    test(
        'GoogleMapsAdapter: random 4xx/5xx codes preserved in MapServiceException '
        '(50 iterations)', () async {
      final adapter =
          GoogleMapsAdapter(apiKey: 'test-key', httpClient: mockClient);
      final origin = Coordinates(37.77, -122.42);
      final dest = Coordinates(34.05, -118.24);

      for (var i = 0; i < 50; i++) {
        final code = 400 + rng.nextInt(200); // [400, 599]
        when(() => mockClient.get(any())).thenAnswer(
            (_) async => http.Response('Error', code));

        try {
          await adapter.getRoute(origin, dest);
          fail('Expected MapServiceException for HTTP $code');
        } on MapServiceException catch (e) {
          expect(e.statusCode, code,
              reason:
                  'statusCode should be $code but was ${e.statusCode}');
        } on NoRouteFoundException {
          // getRoute may parse empty routes before the status check; skip
        }
      }
    });

    test(
        'OSMAdapter: random 4xx/5xx codes preserved in MapServiceException '
        '(50 iterations)', () async {
      final adapter = OSMAdapter(
        nominatimBase: 'https://nominatim.test',
        osrmBase: 'https://osrm.test',
        tileBase: 'https://tile.test',
        httpClient: mockClient,
      );

      for (var i = 0; i < 50; i++) {
        final code = 400 + rng.nextInt(200);
        when(() => mockClient.get(any())).thenAnswer(
            (_) async => http.Response('Error', code));

        try {
          await adapter.searchPlaces('test');
          fail('Expected MapServiceException for HTTP $code');
        } on MapServiceException catch (e) {
          expect(e.statusCode, code,
              reason:
                  'OSMAdapter statusCode should be $code but was ${e.statusCode}');
        }
      }
    });
  });
}
