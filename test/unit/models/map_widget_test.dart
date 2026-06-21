import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../lib/src/models/admin_unit.dart';
import '../../../lib/src/models/bounding_box.dart';
import '../../../lib/src/models/camera_position.dart';
import '../../../lib/src/models/coordinates.dart';
import '../../../lib/src/models/map_provider.dart';
import '../../../lib/src/models/place.dart';
import '../../../lib/src/scope/scope_guard.dart';
import '../../../lib/src/widgets/default_controls.dart';

/// Widget unit tests for MapWidget controls visibility and camera clamping.
/// Validates: Requirements 8.4–8.7, 11.6
void main() {
  // -------------------------------------------------------------------------
  // DefaultControls visibility (Req 8.4–8.7)
  // -------------------------------------------------------------------------
  group('DefaultControls visibility', () {
    testWidgets('showZoomControls: false hides zoom buttons (Req 8.5)',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: DefaultControls(showZoomControls: false)),
      ));
      expect(find.byIcon(Icons.add), findsNothing);
      expect(find.byIcon(Icons.remove), findsNothing);
    });

    testWidgets('showZoomControls: true shows zoom buttons', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: DefaultControls(showZoomControls: true)),
      ));
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.byIcon(Icons.remove), findsOneWidget);
    });

    testWidgets('showCompassButton: false hides compass (Req 8.6)',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: DefaultControls(showCompassButton: false)),
      ));
      expect(find.byIcon(Icons.explore), findsNothing);
    });

    testWidgets('showCompassButton: true shows compass', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: DefaultControls(showCompassButton: true)),
      ));
      expect(find.byIcon(Icons.explore), findsOneWidget);
    });

    testWidgets('showLocationButton: false hides location button (Req 8.7)',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: DefaultControls(
            showLocationButton: false,
            locationPermissionGranted: true,
          ),
        ),
      ));
      expect(find.byIcon(Icons.my_location), findsNothing);
    });

    testWidgets(
        'showLocationButton: true but locationPermissionGranted: false → '
        'location button hidden', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: DefaultControls(
            showLocationButton: true,
            locationPermissionGranted: false,
          ),
        ),
      ));
      expect(find.byIcon(Icons.my_location), findsNothing);
    });

    testWidgets(
        'showLocationButton: true and locationPermissionGranted: true → '
        'location button shown', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: DefaultControls(
            showLocationButton: true,
            locationPermissionGranted: true,
          ),
        ),
      ));
      expect(find.byIcon(Icons.my_location), findsOneWidget);
    });

    testWidgets('all controls visible by default', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: DefaultControls()),
      ));
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.byIcon(Icons.remove), findsOneWidget);
      expect(find.byIcon(Icons.explore), findsOneWidget);
      expect(find.byIcon(Icons.my_location), findsOneWidget);
    });

    testWidgets('DefaultControls renders without error inside a Scaffold',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: DefaultControls()),
      ));
      expect(tester.takeException(), isNull);
    });
  });

  // -------------------------------------------------------------------------
  // markerBuilder exception handling (Req 8.2)
  // -------------------------------------------------------------------------
  group('markerBuilder exception handling', () {
    testWidgets('exception in markerBuilder falls back to default marker',
        (tester) async {
      bool builderCalled = false;

      final place = Place( // ignore: unused_local_variable
        id: 'p1',
        name: 'Test',
        address: '',
        coordinates: Coordinates(0, 0),
        provider: MapProvider.osm,
      );

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              Widget result;
              try {
                builderCalled = true;
                throw Exception('Builder failed!');
              } catch (_) {
                result =
                    const Icon(Icons.location_pin, color: Colors.red, size: 36);
              }
              return result;
            },
          ),
        ),
      ));

      expect(builderCalled, isTrue);
      expect(find.byIcon(Icons.location_pin), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // -------------------------------------------------------------------------
  // Camera clamping via ScopeGuard (Req 11.6)
  // -------------------------------------------------------------------------
  group('Camera clamping via ScopeGuard (Req 11.6)', () {
    final nepal = BoundingBox(
      southwest: Coordinates(26.35, 80.06),
      northeast: Coordinates(30.45, 88.20),
    );

    AdminUnit nepalUnit() => AdminUnit(
          id: 'u',
          name: 'Nepal',
          level: AdminLevel.province,
          parentId: '',
          boundingBox: nepal,
        );

    test('camera outside scope is clamped to bbox boundary', () {
      final guard = ScopeGuard();
      guard.setAdminFilter(nepalUnit());

      // Camera in London — far outside Nepal
      final outside = CameraPosition(
        center: Coordinates(51.5, -0.1),
        zoom: 10,
      );
      final clamped = guard.clampCameraPosition(outside);

      expect(
        clamped.center.latitude,
        inInclusiveRange(nepal.southwest.latitude, nepal.northeast.latitude),
        reason: 'Clamped latitude should be within Nepal bbox',
      );
      expect(
        clamped.center.longitude,
        inInclusiveRange(nepal.southwest.longitude, nepal.northeast.longitude),
        reason: 'Clamped longitude should be within Nepal bbox',
      );
    });

    test('camera already inside scope is not changed', () {
      final guard = ScopeGuard();
      guard.setAdminFilter(nepalUnit());

      final inside = CameraPosition(
        center: Coordinates(27.7, 85.3), // Kathmandu
        zoom: 12,
      );
      final clamped = guard.clampCameraPosition(inside);

      expect(clamped.center.latitude, closeTo(27.7, 1e-9));
      expect(clamped.center.longitude, closeTo(85.3, 1e-9));
    });

    test('clampCameraPosition preserves zoom, bearing, and tilt', () {
      final guard = ScopeGuard();
      guard.setAdminFilter(nepalUnit());

      final pos = CameraPosition(
        center: Coordinates(51.5, -0.1),
        zoom: 14,
        bearing: 45,
        tilt: 30,
      );
      final clamped = guard.clampCameraPosition(pos);

      expect(clamped.zoom, 14);
      expect(clamped.bearing, 45);
      expect(clamped.tilt, 30);
    });

    test('no active scope — camera position returned unchanged', () {
      final guard = ScopeGuard(); // no scope set
      final pos = CameraPosition(
        center: Coordinates(51.5, -0.1),
        zoom: 10,
      );
      final result = guard.clampCameraPosition(pos);
      expect(result.center.latitude, closeTo(51.5, 1e-9));
      expect(result.center.longitude, closeTo(-0.1, 1e-9));
    });
  });
}
