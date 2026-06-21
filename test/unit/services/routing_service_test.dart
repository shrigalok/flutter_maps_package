import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../lib/src/exceptions/exceptions.dart';
import '../../../lib/src/interfaces/map_provider_adapter.dart';
import '../../../lib/src/models/admin_unit.dart';
import '../../../lib/src/models/bounding_box.dart';
import '../../../lib/src/models/coordinates.dart';
import '../../../lib/src/models/map_provider.dart';
import '../../../lib/src/models/route.dart';
import '../../../lib/src/scope/scope_guard.dart';
import '../../../lib/src/services/routing_service_impl.dart';

class MockAdapter extends Mock implements MapProviderAdapter {}

/// A minimal Route for use in tests.
Route _route() => Route(
      id: 'r1',
      segments: [
        RouteSegment(path: [], distanceMeters: 1000, durationSeconds: 60),
      ],
      totalDistanceMeters: 1000,
      totalDurationSeconds: 60,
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
  late RoutingServiceImpl service;

  final inScopeOrigin = Coordinates(27.7, 85.3); // Kathmandu
  final inScopeDest = Coordinates(28.2, 83.9); // Pokhara
  final outOfScope = Coordinates(40.7, -74.0); // New York

  setUpAll(() {
    registerFallbackValue(Coordinates(0, 0));
    registerFallbackValue(_route());
  });

  setUp(() {
    adapter = MockAdapter();
    scopeGuard = ScopeGuard();
    service = RoutingServiceImpl(
      adapters: {MapProvider.osm: adapter},
      scopeGuard: scopeGuard,
      activeProvider: MapProvider.osm,
    );
    when(() => adapter.provider).thenReturn(MapProvider.osm);
  });

  group('RoutingServiceImpl.getRoute', () {
    // -------------------------------------------------------------------------
    // 1. both coordinates in-scope → delegates to adapter, returns Route
    // -------------------------------------------------------------------------
    test('both in-scope → delegates to adapter and returns Route', () async {
      when(() => adapter.getRoute(any(), any()))
          .thenAnswer((_) async => _route());

      final result = await service.getRoute(inScopeOrigin, inScopeDest);
      expect(result.id, 'r1');
      verify(() => adapter.getRoute(inScopeOrigin, inScopeDest)).called(1);
    });

    // -------------------------------------------------------------------------
    // 2. origin out of scope → ScopeViolationException before adapter called (Req 11.5)
    // -------------------------------------------------------------------------
    test('origin out of scope → ScopeViolationException, adapter not called',
        () async {
      scopeGuard.setAdminFilter(_nepalUnit());

      expect(
        () => service.getRoute(outOfScope, inScopeDest),
        throwsA(isA<ScopeViolationException>()),
      );
      verifyNever(() => adapter.getRoute(any(), any()));
    });

    // -------------------------------------------------------------------------
    // 3. destination out of scope → ScopeViolationException before adapter called
    // -------------------------------------------------------------------------
    test(
        'destination out of scope → ScopeViolationException, adapter not called',
        () async {
      scopeGuard.setAdminFilter(_nepalUnit());

      expect(
        () => service.getRoute(inScopeOrigin, outOfScope),
        throwsA(isA<ScopeViolationException>()),
      );
      verifyNever(() => adapter.getRoute(any(), any()));
    });

    // -------------------------------------------------------------------------
    // 4. adapter throws NoRouteFoundException → re-thrown unchanged (Req 3.3, 4.3)
    // -------------------------------------------------------------------------
    test('adapter throws NoRouteFoundException → re-thrown unchanged',
        () async {
      final ex = NoRouteFoundException(
        message: 'No route',
        origin: inScopeOrigin,
        destination: inScopeDest,
      );
      when(() => adapter.getRoute(any(), any())).thenThrow(ex);

      expect(
        () => service.getRoute(inScopeOrigin, inScopeDest),
        throwsA(isA<NoRouteFoundException>()),
      );
    });

    // -------------------------------------------------------------------------
    // 5. adapter throws MapServiceException → re-thrown unchanged (Req 3.5, 4.5)
    // -------------------------------------------------------------------------
    test('adapter throws MapServiceException → re-thrown unchanged', () async {
      when(() => adapter.getRoute(any(), any())).thenThrow(MapServiceException(
        message: 'Service error',
        statusCode: 500,
        provider: MapProvider.osm,
      ));

      expect(
        () => service.getRoute(inScopeOrigin, inScopeDest),
        throwsA(isA<MapServiceException>()
            .having((e) => e.statusCode, 'statusCode', 500)),
      );
    });
  });

  group('RoutingServiceImpl.getDirections', () {
    // -------------------------------------------------------------------------
    // 6. delegates to adapter; adapter throws MapServiceException → re-thrown
    // -------------------------------------------------------------------------
    test('delegates to adapter and returns steps', () async {
      final steps = [
        DirectionStep(
            instruction: 'Turn left',
            distanceMeters: 100,
            durationSeconds: 30),
      ];
      when(() => adapter.getDirections(any()))
          .thenAnswer((_) async => steps);

      final result = await service.getDirections(_route());
      expect(result, hasLength(1));
      expect(result.first.instruction, 'Turn left');
    });

    test('adapter throws MapServiceException → re-thrown', () async {
      when(() => adapter.getDirections(any())).thenThrow(MapServiceException(
        message: 'Directions error',
        statusCode: 502,
        provider: MapProvider.osm,
      ));

      expect(
        () => service.getDirections(_route()),
        throwsA(isA<MapServiceException>()),
      );
    });
  });
}
