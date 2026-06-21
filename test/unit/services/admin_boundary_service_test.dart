import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../lib/src/models/admin_unit.dart';
import '../../../lib/src/services/admin_boundary_service_impl.dart';

class MockHttpClient extends Mock implements http.Client {}

const _validOverpassResponse = '''
{
  "elements": [
    {
      "type": "relation",
      "id": 1234,
      "tags": {"name": "Bagmati Province"},
      "bounds": {
        "minlat": 27.0, "minlon": 83.0,
        "maxlat": 28.5, "maxlon": 86.0
      }
    }
  ]
}
''';

const _emptyOverpassResponse = '''{"elements": []}''';

void main() {
  late MockHttpClient mockClient;
  late AdminBoundaryServiceImpl service;

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
    registerFallbackValue('');
  });

  setUp(() {
    mockClient = MockHttpClient();
    service = AdminBoundaryServiceImpl(
      httpClient: mockClient,
      cache: {}, // fresh cache each test
    );
  });

  group('AdminBoundaryServiceImpl.getAdminUnits', () {
    // -------------------------------------------------------------------------
    // 1. valid Overpass response → returns list of AdminUnit objects
    // -------------------------------------------------------------------------
    test('valid Overpass response returns correct AdminUnit list', () async {
      when(() => mockClient.post(
            any(),
            body: any(named: 'body'),
            headers: any(named: 'headers'),
          )).thenAnswer((_) async => http.Response(_validOverpassResponse, 200));

      final units =
          await service.getAdminUnits('NP', AdminLevel.province);

      expect(units, hasLength(1));
      expect(units.first.id, '1234');
      expect(units.first.name, 'Bagmati Province');
      expect(units.first.level, AdminLevel.province);
      expect(units.first.boundingBox.southwest.latitude, closeTo(27.0, 1e-4));
    });

    // -------------------------------------------------------------------------
    // 2. unknown country code (empty elements) → returns [] without throwing (Req 11.9)
    // -------------------------------------------------------------------------
    test(
        'empty Overpass response for unknown country → returns empty list without throwing',
        () async {
      when(() => mockClient.post(
            any(),
            body: any(named: 'body'),
            headers: any(named: 'headers'),
          )).thenAnswer(
              (_) async => http.Response(_emptyOverpassResponse, 200));

      final units = await service.getAdminUnits('XX', AdminLevel.province);
      expect(units, isEmpty);
    });

    // -------------------------------------------------------------------------
    // 3. unsupported level (empty elements) → returns [] without throwing (Req 11.10)
    // -------------------------------------------------------------------------
    test(
        'empty elements for unsupported level → returns empty list without throwing',
        () async {
      when(() => mockClient.post(
            any(),
            body: any(named: 'body'),
            headers: any(named: 'headers'),
          )).thenAnswer(
              (_) async => http.Response(_emptyOverpassResponse, 200));

      final units = await service.getAdminUnits('NP', AdminLevel.localArea);
      expect(units, isEmpty);
    });

    // -------------------------------------------------------------------------
    // 4. in-memory cache hit: second call with same args must not make second HTTP request
    // -------------------------------------------------------------------------
    test('second call with same args uses cache, no second HTTP request',
        () async {
      when(() => mockClient.post(
            any(),
            body: any(named: 'body'),
            headers: any(named: 'headers'),
          )).thenAnswer((_) async => http.Response(_validOverpassResponse, 200));

      await service.getAdminUnits('NP', AdminLevel.province);
      await service.getAdminUnits('NP', AdminLevel.province);

      // Only 1 HTTP call despite 2 service calls
      verify(() => mockClient.post(
            any(),
            body: any(named: 'body'),
            headers: any(named: 'headers'),
          )).called(1);
    });

    // -------------------------------------------------------------------------
    // 5. HTTP error → returns [] without throwing
    // -------------------------------------------------------------------------
    test('HTTP error response → returns empty list without throwing', () async {
      when(() => mockClient.post(
            any(),
            body: any(named: 'body'),
            headers: any(named: 'headers'),
          )).thenAnswer((_) async => http.Response('Server Error', 500));

      final units = await service.getAdminUnits('NP', AdminLevel.province);
      expect(units, isEmpty);
    });
  });
}
