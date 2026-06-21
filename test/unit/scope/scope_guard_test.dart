import 'package:test/test.dart';

import '../../../lib/src/exceptions/exceptions.dart';
import '../../../lib/src/models/admin_unit.dart';
import '../../../lib/src/models/bounding_box.dart';
import '../../../lib/src/models/camera_position.dart';
import '../../../lib/src/models/coordinates.dart';
import '../../../lib/src/models/map_provider.dart';
import '../../../lib/src/models/place.dart';
import '../../../lib/src/scope/scope_guard.dart';

/// Convenience: build an AdminUnit with a given BoundingBox.
AdminUnit _unit(BoundingBox bbox) => AdminUnit(
      id: 'u1',
      name: 'Test Unit',
      level: AdminLevel.province,
      parentId: '',
      boundingBox: bbox,
    );

/// A known bounding box covering roughly Nepal.
final _nepal = BoundingBox(
  southwest: Coordinates(26.35, 80.06),
  northeast: Coordinates(30.45, 88.20),
);

Place _place(Coordinates coords) => Place(
      id: 'p',
      name: 'Test Place',
      address: '',
      coordinates: coords,
      provider: MapProvider.osm,
    );

void main() {
  late ScopeGuard guard;

  setUp(() => guard = ScopeGuard());

  // -------------------------------------------------------------------------
  // setAdminFilter
  // -------------------------------------------------------------------------
  group('setAdminFilter', () {
    test('setAdminFilter(null) with no country scope → activeBoundingBox is null',
        () {
      guard.setAdminFilter(null);
      expect(guard.activeBoundingBox, isNull);
    });

    test('setAdminFilter(unit) sets activeBoundingBox to unit bbox', () {
      guard.setAdminFilter(_unit(_nepal));
      expect(guard.activeBoundingBox, _nepal);
    });

    test(
        'setAdminFilter(null) after setting unit → reverts to null '
        '(no country scope was set)', () {
      guard.setAdminFilter(_unit(_nepal));
      guard.setAdminFilter(null);
      expect(guard.activeBoundingBox, isNull);
    });
  });

  // -------------------------------------------------------------------------
  // checkCoordinate
  // -------------------------------------------------------------------------
  group('checkCoordinate', () {
    test('with no scope → does NOT throw', () {
      expect(
          () => guard.checkCoordinate(Coordinates(27.7, 85.3)), returnsNormally);
    });

    test('coordinate inside scope → does NOT throw', () {
      guard.setAdminFilter(_unit(_nepal));
      expect(
          () => guard.checkCoordinate(Coordinates(27.7, 85.3)), returnsNormally);
    });

    test('coordinate outside scope → throws ScopeViolationException', () {
      guard.setAdminFilter(_unit(_nepal));
      // New York is outside Nepal
      expect(
        () => guard.checkCoordinate(Coordinates(40.7, -74.0)),
        throwsA(isA<ScopeViolationException>()),
      );
    });

    test('ScopeViolationException carries the violating coordinate', () {
      guard.setAdminFilter(_unit(_nepal));
      final outside = Coordinates(40.7, -74.0);
      try {
        guard.checkCoordinate(outside);
        fail('Expected ScopeViolationException');
      } on ScopeViolationException catch (e) {
        expect(e.violatingCoordinate, outside);
        expect(e.activeBoundingBox, _nepal);
      }
    });
  });

  // -------------------------------------------------------------------------
  // filterPlaces
  // -------------------------------------------------------------------------
  group('filterPlaces', () {
    test('with no scope → returns all places unchanged', () {
      final places = [
        _place(Coordinates(27.7, 85.3)),
        _place(Coordinates(40.7, -74.0)),
      ];
      expect(guard.filterPlaces(places), places);
    });

    test('with scope → returns only in-scope places', () {
      guard.setAdminFilter(_unit(_nepal));
      final inScope = _place(Coordinates(27.7, 85.3));
      final outScope = _place(Coordinates(40.7, -74.0));
      final result = guard.filterPlaces([inScope, outScope]);
      expect(result, [inScope]);
      expect(result, hasLength(1));
    });

    test('with scope → returns empty list when all out-of-scope', () {
      guard.setAdminFilter(_unit(_nepal));
      final places = [
        _place(Coordinates(40.7, -74.0)),
        _place(Coordinates(51.5, -0.1)),
      ];
      expect(guard.filterPlaces(places), isEmpty);
    });
  });

  // -------------------------------------------------------------------------
  // clampCameraPosition
  // -------------------------------------------------------------------------
  group('clampCameraPosition', () {
    test('with no scope → position returned unchanged', () {
      final pos = CameraPosition(center: Coordinates(40.7, -74.0), zoom: 10);
      expect(guard.clampCameraPosition(pos), pos);
    });

    test('camera inside scope → returned unchanged', () {
      guard.setAdminFilter(_unit(_nepal));
      final pos = CameraPosition(center: Coordinates(27.7, 85.3), zoom: 10);
      final clamped = guard.clampCameraPosition(pos);
      expect(clamped.center.latitude, closeTo(27.7, 1e-9));
      expect(clamped.center.longitude, closeTo(85.3, 1e-9));
    });

    test('camera outside scope → center clamped to bbox boundary', () {
      guard.setAdminFilter(_unit(_nepal));
      // Camera far north of Nepal
      final pos = CameraPosition(center: Coordinates(80.0, 85.0), zoom: 8);
      final clamped = guard.clampCameraPosition(pos);
      expect(clamped.center.latitude,
          lessThanOrEqualTo(_nepal.northeast.latitude));
      expect(clamped.center.latitude,
          greaterThanOrEqualTo(_nepal.southwest.latitude));
    });

    test('camera at exactly SW corner stays unchanged', () {
      guard.setAdminFilter(_unit(_nepal));
      final pos = CameraPosition(
          center: Coordinates(_nepal.southwest.latitude,
              _nepal.southwest.longitude),
          zoom: 5);
      final clamped = guard.clampCameraPosition(pos);
      expect(clamped.center.latitude,
          closeTo(_nepal.southwest.latitude, 1e-9));
      expect(clamped.center.longitude,
          closeTo(_nepal.southwest.longitude, 1e-9));
    });
  });
}
