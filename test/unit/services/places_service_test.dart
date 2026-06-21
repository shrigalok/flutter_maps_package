import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../lib/src/exceptions/exceptions.dart';
import '../../../lib/src/interfaces/map_provider_adapter.dart';
import '../../../lib/src/models/admin_unit.dart';
import '../../../lib/src/models/bounding_box.dart';
import '../../../lib/src/models/coordinates.dart';
import '../../../lib/src/models/map_provider.dart';
import '../../../lib/src/models/place.dart';
import '../../../lib/src/scope/scope_guard.dart';
import '../../../lib/src/services/places_service_impl.dart';

class MockAdapter extends Mock implements MapProviderAdapter {}

Place _place(String id, Coordinates coords) => Place(
      id: id,
      name: 'Place $id',
      address: '',
      coordinates: coords,
      provider: MapProvider.osm,
    );

AdminUnit _nepalUnit() => AdminUnit(
      id: 'u',
      name: 'Nepal',
      level: AdminLevel.province,
      parentId: '',
      boundingBox: BoundingBox(
        southwest: Coordinates(26.0, 80.0),
        northeast: Coordinates(31.0, 89.0),
      ),
    );

void main() {
  late MockAdapter adapter;
  late ScopeGuard scopeGuard;
  late PlacesServiceImpl service;

  setUpAll(() {
    registerFallbackValue(
      BoundingBox(
        southwest: Coordinates(0, 0),
        northeast: Coordinates(1, 1),
      ),
    );
  });

  setUp(() {
    adapter = MockAdapter();
    scopeGuard = ScopeGuard(); // no active scope
    service = PlacesServiceImpl(
      adapters: {MapProvider.osm: adapter},
      scopeGuard: scopeGuard,
      activeProvider: MapProvider.osm,
    );
    when(() => adapter.provider).thenReturn(MapProvider.osm);
  });

  group('PlacesServiceImpl.searchPlaces', () {
    // -------------------------------------------------------------------------
    // 1. scope filter: 3 places, 2 in-scope → service returns 2
    // -------------------------------------------------------------------------
    test('scope filter: 3 places in, 2 in-scope → returns 2', () async {
      scopeGuard.setAdminFilter(_nepalUnit());

      final inScope1 = _place('1', Coordinates(27.7, 85.3));
      final inScope2 = _place('2', Coordinates(28.0, 84.0));
      final outScope = _place('3', Coordinates(40.7, -74.0)); // New York

      when(() => adapter.searchPlaces(
            any(),
            boundingBox: any(named: 'boundingBox'),
          )).thenAnswer((_) async => [inScope1, inScope2, outScope]);

      final result = await service.searchPlaces('test');
      expect(result, hasLength(2));
      expect(result, containsAll([inScope1, inScope2]));
      expect(result, isNot(contains(outScope)));
    });

    // -------------------------------------------------------------------------
    // 2. all results filtered out → empty list, no throw (Req 11.4, 11.13)
    // -------------------------------------------------------------------------
    test('all results filtered out by scope → empty list without throwing',
        () async {
      scopeGuard.setAdminFilter(_nepalUnit());

      when(() => adapter.searchPlaces(
            any(),
            boundingBox: any(named: 'boundingBox'),
          )).thenAnswer((_) async => [
            _place('1', Coordinates(40.7, -74.0)),
            _place('2', Coordinates(51.5, -0.1)),
          ]);

      final result = await service.searchPlaces('test');
      expect(result, isEmpty);
    });

    // -------------------------------------------------------------------------
    // 3. adapter returns empty list → service returns empty list (Req 3.1, 4.1)
    // -------------------------------------------------------------------------
    test('adapter returns empty list → service returns empty list', () async {
      when(() => adapter.searchPlaces(
            any(),
            boundingBox: any(named: 'boundingBox'),
          )).thenAnswer((_) async => []);

      final result = await service.searchPlaces('nothing');
      expect(result, isEmpty);
    });

    // -------------------------------------------------------------------------
    // 4. adapter throws MapServiceException → re-thrown unchanged
    // -------------------------------------------------------------------------
    test('adapter throws MapServiceException → re-thrown unchanged', () async {
      when(() => adapter.searchPlaces(
            any(),
            boundingBox: any(named: 'boundingBox'),
          )).thenThrow(MapServiceException(
        message: 'API error',
        statusCode: 503,
        provider: MapProvider.osm,
      ));

      expect(
        () => service.searchPlaces('fail'),
        throwsA(isA<MapServiceException>()
            .having((e) => e.statusCode, 'statusCode', 503)),
      );
    });

    // -------------------------------------------------------------------------
    // 5. adapter called with boundingBox = scopeGuard.activeBoundingBox (null when no scope)
    // -------------------------------------------------------------------------
    test('adapter is called with null boundingBox when no scope active',
        () async {
      when(() => adapter.searchPlaces(
            any(),
            boundingBox: any(named: 'boundingBox'),
          )).thenAnswer((_) async => []);

      await service.searchPlaces('query');

      verify(() => adapter.searchPlaces('query', boundingBox: null)).called(1);
    });
  });
}
