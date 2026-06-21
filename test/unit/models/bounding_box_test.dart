import 'dart:math';

import 'package:flutter_maps_package/src/models/bounding_box.dart';
import 'package:flutter_maps_package/src/models/coordinates.dart';
import 'package:test/test.dart';

void main() {
  // A simple box spanning 10°×10° centred on the equator/prime-meridian.
  // sw = (0, 0), ne = (10, 10)
  final box = BoundingBox(
    southwest: Coordinates(0, 0),
    northeast: Coordinates(10, 10),
  );

  // ---------------------------------------------------------------------------
  // contains()
  // ---------------------------------------------------------------------------
  group('BoundingBox.contains()', () {
    test('interior point returns true', () {
      final interior = Coordinates(5, 5);
      expect(box.contains(interior), isTrue);
    });

    test('south-west corner (boundary) returns true', () {
      expect(box.contains(Coordinates(0, 0)), isTrue);
    });

    test('north-east corner (boundary) returns true', () {
      expect(box.contains(Coordinates(10, 10)), isTrue);
    });

    test('south-east corner (boundary) returns true', () {
      expect(box.contains(Coordinates(0, 10)), isTrue);
    });

    test('north-west corner (boundary) returns true', () {
      expect(box.contains(Coordinates(10, 0)), isTrue);
    });

    test('point on south edge (boundary) returns true', () {
      expect(box.contains(Coordinates(0, 5)), isTrue);
    });

    test('point on north edge (boundary) returns true', () {
      expect(box.contains(Coordinates(10, 5)), isTrue);
    });

    test('point on west edge (boundary) returns true', () {
      expect(box.contains(Coordinates(5, 0)), isTrue);
    });

    test('point on east edge (boundary) returns true', () {
      expect(box.contains(Coordinates(5, 10)), isTrue);
    });

    test('exterior point (south of box) returns false', () {
      expect(box.contains(Coordinates(-1, 5)), isFalse);
    });

    test('exterior point (north of box) returns false', () {
      expect(box.contains(Coordinates(11, 5)), isFalse);
    });

    test('exterior point (west of box) returns false', () {
      expect(box.contains(Coordinates(5, -1)), isFalse);
    });

    test('exterior point (east of box) returns false', () {
      expect(box.contains(Coordinates(5, 11)), isFalse);
    });
  });

  // ---------------------------------------------------------------------------
  // isValid()
  // ---------------------------------------------------------------------------
  group('BoundingBox.isValid()', () {
    test('valid sw/ne pair (sw < ne) returns true', () {
      final valid = BoundingBox(
        southwest: Coordinates(-10, -20),
        northeast: Coordinates(10, 20),
      );
      expect(valid.isValid(), isTrue);
    });

    test('equal sw/ne pair (sw == ne) returns true', () {
      final point = BoundingBox(
        southwest: Coordinates(5, 5),
        northeast: Coordinates(5, 5),
      );
      expect(point.isValid(), isTrue);
    });

    test('invalid: sw.lat > ne.lat returns false', () {
      // BoundingBox has no validation in its constructor — we can build one
      // where sw.lat > ne.lat by using _internal via BoundingBox directly.
      // The const constructor accepts any Coordinates, so pass them raw.
      final invalid = BoundingBox(
        southwest: Coordinates(20, 0),
        northeast: Coordinates(10, 10),
      );
      expect(invalid.isValid(), isFalse);
    });

    test('invalid: sw.lng > ne.lng returns false', () {
      final invalid = BoundingBox(
        southwest: Coordinates(0, 30),
        northeast: Coordinates(10, 10),
      );
      expect(invalid.isValid(), isFalse);
    });
  });

  // ---------------------------------------------------------------------------
  // expand()
  // ---------------------------------------------------------------------------
  group('BoundingBox.expand()', () {
    const bufferMeters = 1000.0;

    test('at equator: latDelta ≈ 0.009° (within 1e-3 tolerance)', () {
      // A tiny box sitting on the equator.
      final equatorBox = BoundingBox(
        southwest: Coordinates(0, 0),
        northeast: Coordinates(0, 0),
      );

      final expanded = equatorBox.expand(bufferMeters);

      // Expected latDelta = 1000 / 111320 ≈ 0.008983°
      const expectedLatDelta = bufferMeters / 111320.0;
      final actualLatDelta =
          expanded.northeast.latitude - equatorBox.northeast.latitude;

      expect(
        actualLatDelta,
        closeTo(expectedLatDelta, 1e-3),
        reason: 'lat delta at equator should be ≈ 0.009°',
      );
    });

    test(
        'at high latitude (80°): lngDelta is larger than at equator for same meters',
        () {
      // A tiny box at 80° N.
      final highLatBox = BoundingBox(
        southwest: Coordinates(80, 0),
        northeast: Coordinates(80, 0),
      );
      final equatorBox = BoundingBox(
        southwest: Coordinates(0, 0),
        northeast: Coordinates(0, 0),
      );

      final expandedHigh = highLatBox.expand(bufferMeters);
      final expandedEquator = equatorBox.expand(bufferMeters);

      final lngDeltaHigh =
          expandedHigh.northeast.longitude - highLatBox.northeast.longitude;
      final lngDeltaEquator =
          expandedEquator.northeast.longitude - equatorBox.northeast.longitude;

      // cos(80°) ≈ 0.174, so lngDelta at 80° ≈ 1000/(111320*0.174) ≈ 0.0516°
      // lngDelta at equator ≈ 1000/111320 ≈ 0.009°
      expect(
        lngDeltaHigh,
        greaterThan(lngDeltaEquator),
        reason:
            'longitude delta should be larger at 80° N than at equator for the same buffer distance',
      );

      // Sanity-check: lngDeltaHigh ≈ lngDeltaEquator / cos(80°)
      final expectedLngDeltaHigh =
          bufferMeters / (111320.0 * cos(80 * pi / 180));
      expect(lngDeltaHigh, closeTo(expectedLngDeltaHigh, 1e-4));
    });

    test('result bbox is still valid after expand', () {
      final expanded = box.expand(bufferMeters);
      expect(expanded.isValid(), isTrue);
    });

    test('expanded box is strictly larger than original', () {
      final expanded = box.expand(bufferMeters);
      expect(
        expanded.southwest.latitude,
        lessThan(box.southwest.latitude),
      );
      expect(
        expanded.southwest.longitude,
        lessThan(box.southwest.longitude),
      );
      expect(
        expanded.northeast.latitude,
        greaterThan(box.northeast.latitude),
      );
      expect(
        expanded.northeast.longitude,
        greaterThan(box.northeast.longitude),
      );
    });
  });
}
