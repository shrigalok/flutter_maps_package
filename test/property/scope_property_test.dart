import 'dart:math';
import 'package:test/test.dart';

import '../../lib/src/exceptions/exceptions.dart';
import '../../lib/src/models/admin_unit.dart';
import '../../lib/src/models/bounding_box.dart';
import '../../lib/src/models/coordinates.dart';
import '../../lib/src/models/map_provider.dart';
import '../../lib/src/models/place.dart';
import '../../lib/src/scope/scope_guard.dart';

/// Generate a random BoundingBox whose sw/ne are within valid lat/lng ranges.
BoundingBox _randomBbox(Random rng) {
  final swLat = -80 + rng.nextDouble() * 80; // [-80, 0]
  final swLng = -160 + rng.nextDouble() * 80; // [-160, -80]
  final neLat = swLat + 1 + rng.nextDouble() * 20; // at least 1° larger
  final neLng = swLng + 1 + rng.nextDouble() * 20;
  return BoundingBox(
    southwest: Coordinates(swLat.clamp(-90.0, 90.0), swLng.clamp(-180.0, 180.0)),
    northeast: Coordinates(neLat.clamp(-90.0, 90.0), neLng.clamp(-180.0, 180.0)),
  );
}

/// Generate a coordinate guaranteed to be inside [bbox].
Coordinates _insideCoord(BoundingBox bbox, Random rng) {
  final lat = bbox.southwest.latitude +
      rng.nextDouble() * (bbox.northeast.latitude - bbox.southwest.latitude);
  final lng = bbox.southwest.longitude +
      rng.nextDouble() * (bbox.northeast.longitude - bbox.southwest.longitude);
  return Coordinates(lat.clamp(-90.0, 90.0), lng.clamp(-180.0, 180.0));
}

/// Generate a coordinate guaranteed to be outside [bbox] (far away).
Coordinates _outsideCoord(BoundingBox bbox) {
  // Put it 50° north of the bbox northeast
  final lat = (bbox.northeast.latitude + 50).clamp(-90.0, 90.0);
  final lng = (bbox.northeast.longitude + 50).clamp(-180.0, 180.0);
  // If clamped values happen to still be inside, flip to the opposite side
  if (bbox.contains(Coordinates(lat, lng))) {
    return Coordinates(
      (bbox.southwest.latitude - 10).clamp(-90.0, 90.0),
      (bbox.southwest.longitude - 10).clamp(-180.0, 180.0),
    );
  }
  return Coordinates(lat, lng);
}

Place _place(Coordinates c) => Place(
    id: 'p',
    name: 'Test',
    address: '',
    coordinates: c,
    provider: MapProvider.osm);

AdminUnit _unit(BoundingBox b) =>
    AdminUnit(id: 'u', name: 'U', level: AdminLevel.province, parentId: '', boundingBox: b);

void main() {
  final rng = Random(99);

  // ---------------------------------------------------------------------------
  // Property 13: ScopeGuard.filterPlaces returns only in-scope places
  // ---------------------------------------------------------------------------
  group('Property 13: ScopeGuard filterPlaces excludes out-of-scope places',
      () {
    test('100 random bounding boxes: filterPlaces returns only in-scope places',
        () {
      for (var i = 0; i < 100; i++) {
        final bbox = _randomBbox(rng);
        final guard = ScopeGuard();
        guard.setAdminFilter(_unit(bbox));

        final inside = _insideCoord(bbox, rng);
        final outside = _outsideCoord(bbox);

        // Skip iteration if outside coord ended up inside (very unlikely but safe)
        if (bbox.contains(outside)) continue;

        final places = [_place(inside), _place(outside)];
        final filtered = guard.filterPlaces(places);

        for (final p in filtered) {
          expect(bbox.contains(p.coordinates), isTrue,
              reason:
                  'filterPlaces returned out-of-scope place at ${p.coordinates}');
        }
        expect(filtered.length, lessThanOrEqualTo(places.length));
      }
    });

    test('in-scope places are never dropped by filterPlaces', () {
      for (var i = 0; i < 100; i++) {
        final bbox = _randomBbox(rng);
        final guard = ScopeGuard();
        guard.setAdminFilter(_unit(bbox));

        final inside = _insideCoord(bbox, rng);
        final place = _place(inside);
        final result = guard.filterPlaces([place]);

        expect(result, contains(place),
            reason: 'In-scope place at $inside was incorrectly filtered out');
      }
    });
  });

  // ---------------------------------------------------------------------------
  // Property 14: ScopeViolationException for out-of-scope coordinates
  // ---------------------------------------------------------------------------
  group(
      'Property 14: ScopeViolationException thrown for out-of-scope coordinates',
      () {
    test(
        '100 random bboxes: checkCoordinate throws for coordinates outside scope',
        () {
      for (var i = 0; i < 100; i++) {
        final bbox = _randomBbox(rng);
        final guard = ScopeGuard();
        guard.setAdminFilter(_unit(bbox));

        final outside = _outsideCoord(bbox);
        if (bbox.contains(outside)) continue; // safety skip

        expect(
          () => guard.checkCoordinate(outside),
          throwsA(isA<ScopeViolationException>()),
          reason:
              'Expected ScopeViolationException for $outside outside $bbox',
        );
      }
    });

    test(
        '100 random bboxes: checkCoordinate does NOT throw for in-scope coordinates',
        () {
      for (var i = 0; i < 100; i++) {
        final bbox = _randomBbox(rng);
        final guard = ScopeGuard();
        guard.setAdminFilter(_unit(bbox));

        final inside = _insideCoord(bbox, rng);
        expect(
          () => guard.checkCoordinate(inside),
          returnsNormally,
          reason: 'Expected no throw for $inside inside $bbox',
        );
      }
    });
  });
}
