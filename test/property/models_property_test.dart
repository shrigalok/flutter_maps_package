/// Property-based tests for core model invariants.
///
/// **Validates: Requirements 9.1, 9.2, 9.3, 9.4, 9.5**
import 'package:flutter_maps_package/src/models/coordinates.dart';
import 'package:flutter_maps_package/src/models/map_provider.dart';
import 'package:flutter_maps_package/src/models/place.dart';
import 'package:flutter_maps_package/src/models/route.dart';
import 'package:property_testing/property_testing.dart';
import 'package:test/test.dart';

void main() {
  // ---------------------------------------------------------------------------
  // Property 3: Coordinates Validity Invariant
  // **Validates: Requirements 9.3**
  // ---------------------------------------------------------------------------
  group('Coordinates Validity Invariant', () {
    /// Generator for valid latitude values in [-90, 90].
    final latitudeGen = Gen.double_(min: -90.0, max: 90.0);

    /// Generator for valid longitude values in [-180, 180].
    final longitudeGen = Gen.double_(min: -180.0, max: 180.0);

    /// Generator for a valid (latitude, longitude) pair.
    final arbitraryCoordinates = latitudeGen.flatMap(
      (lat) => longitudeGen.map((lng) => (lat, lng)),
    );

    test(
      'Property 3a: Constructor accepts valid lat/lng without throwing',
      () async {
        final runner = PropertyTestRunner(
          arbitraryCoordinates,
          ((double lat, double lng) coords) {
            final (lat, lng) = coords;
            // Must not throw for any value in the valid range.
            expect(
              () => Coordinates(lat, lng),
              returnsNormally,
              reason:
                  'Coordinates($lat, $lng) should be accepted as valid input',
            );
          },
          PropertyConfig(numTests: 200),
        );
        final result = await runner.run();
        expect(result.success, isTrue, reason: result.report);
      },
    );

    test(
      'Property 3b: Constructor rejects out-of-range latitude with ArgumentError',
      () async {
        // Generate latitudes strictly outside [-90, 90]:
        //   - below range: lat ∈ (-∞, -90)  modelled as -90 - |offset| where offset > 0
        //   - above range: lat ∈ (90, +∞)   modelled as  90 + |offset| where offset > 0
        final invalidLatGen = Gen.double_(min: 0.001, max: 1000.0).flatMap(
          (offset) => Gen.boolean().map(
            (above) => above ? 90.0 + offset : -90.0 - offset,
          ),
        );

        // Pair invalid latitude with a valid longitude.
        final gen = invalidLatGen.flatMap(
          (lat) => longitudeGen.map((lng) => (lat, lng)),
        );

        final runner = PropertyTestRunner(
          gen,
          ((double lat, double lng) coords) {
            final (lat, lng) = coords;
            expect(
              () => Coordinates(lat, lng),
              throwsA(isA<ArgumentError>()),
              reason:
                  'Coordinates($lat, $lng) should throw ArgumentError for out-of-range latitude $lat',
            );
          },
          PropertyConfig(numTests: 200),
        );
        final result = await runner.run();
        expect(result.success, isTrue, reason: result.report);
      },
    );

    test(
      'Property 3c: Constructor rejects out-of-range longitude with ArgumentError',
      () async {
        // Generate longitudes strictly outside [-180, 180].
        final invalidLngGen = Gen.double_(min: 0.001, max: 1000.0).flatMap(
          (offset) => Gen.boolean().map(
            (above) => above ? 180.0 + offset : -180.0 - offset,
          ),
        );

        // Pair a valid latitude with an invalid longitude.
        final gen = latitudeGen.flatMap(
          (lat) => invalidLngGen.map((lng) => (lat, lng)),
        );

        final runner = PropertyTestRunner(
          gen,
          ((double lat, double lng) coords) {
            final (lat, lng) = coords;
            expect(
              () => Coordinates(lat, lng),
              throwsA(isA<ArgumentError>()),
              reason:
                  'Coordinates($lat, $lng) should throw ArgumentError for out-of-range longitude $lng',
            );
          },
          PropertyConfig(numTests: 200),
        );
        final result = await runner.run();
        expect(result.success, isTrue, reason: result.report);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // Property 1: Place JSON Round-Trip
  // **Validates: Requirements 9.4**
  // ---------------------------------------------------------------------------
  group('Place JSON Round-Trip', () {
    /// Generator for non-empty strings.
    final nonEmptyStringGen = Gen.string(minLength: 1, maxLength: 50);

    /// Generator for valid latitude values.
    final latGen = Gen.double_(min: -90.0, max: 90.0);

    /// Generator for valid longitude values.
    final lngGen = Gen.double_(min: -180.0, max: 180.0);

    /// Generator for a valid Coordinates instance.
    final coordsGen = latGen.flatMap(
      (lat) => lngGen.map((lng) => Coordinates(lat, lng)),
    );

    /// Generator for a MapProvider value.
    final providerGen = Gen.oneOf([MapProvider.googleMaps, MapProvider.osm]);

    /// Generator for a Place instance.
    final arbitraryPlace = nonEmptyStringGen.flatMap(
      (id) => nonEmptyStringGen.flatMap(
        (name) => nonEmptyStringGen.flatMap(
          (address) => coordsGen.flatMap(
            (coords) => providerGen.map(
              (provider) => Place(
                id: id,
                name: name,
                address: address,
                coordinates: coords,
                provider: provider,
              ),
            ),
          ),
        ),
      ),
    );

    test(
      'Property 1: Place.fromJson(place.toJson()) == place for all valid places',
      () async {
        final runner = PropertyTestRunner(
          arbitraryPlace,
          (Place place) {
            final decoded = Place.fromJson(place.toJson());
            expect(
              decoded,
              equals(place),
              reason: 'Round-trip failed for place: $place',
            );
          },
          PropertyConfig(numTests: 200),
        );
        final result = await runner.run();
        expect(result.success, isTrue, reason: result.report);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // Property 2: Route JSON Round-Trip
  // **Validates: Requirements 9.5**
  // ---------------------------------------------------------------------------
  group('Route JSON Round-Trip', () {
    /// Generator for valid latitude values.
    final latGen = Gen.double_(min: -90.0, max: 90.0);

    /// Generator for valid longitude values.
    final lngGen = Gen.double_(min: -180.0, max: 180.0);

    /// Generator for a valid Coordinates instance.
    final coordsGen = latGen.flatMap(
      (lat) => lngGen.map((lng) => Coordinates(lat, lng)),
    );

    /// Generator for a non-negative double (distance/duration).
    final nonNegDoubleGen = Gen.double_(min: 0.0, max: 1000000.0);

    /// Generator for a non-empty string id.
    final idGen = Gen.string(minLength: 1, maxLength: 30);

    /// Generator for a MapProvider value.
    final providerGen = Gen.oneOf([MapProvider.googleMaps, MapProvider.osm]);

    /// Generator for a RouteSegment (path of 1-3 coordinates).
    final routeSegmentGen = coordsGen
        .list(minLength: 1, maxLength: 3)
        .flatMap(
          (path) => nonNegDoubleGen.flatMap(
            (dist) => nonNegDoubleGen.map(
              (dur) => RouteSegment(
                path: path,
                distanceMeters: dist,
                durationSeconds: dur,
              ),
            ),
          ),
        );

    /// Generator for a Route (1-2 segments).
    final arbitraryRoute = idGen.flatMap(
      (id) => routeSegmentGen.list(minLength: 1, maxLength: 2).flatMap(
        (segments) => nonNegDoubleGen.flatMap(
          (totalDist) => nonNegDoubleGen.flatMap(
            (totalDur) => providerGen.map(
              (provider) => Route(
                id: id,
                segments: segments,
                totalDistanceMeters: totalDist,
                totalDurationSeconds: totalDur,
                provider: provider,
              ),
            ),
          ),
        ),
      ),
    );

    test(
      'Property 2: Route.fromJson(route.toJson()) == route for all valid routes',
      () async {
        final runner = PropertyTestRunner(
          arbitraryRoute,
          (Route route) {
            final decoded = Route.fromJson(route.toJson());
            expect(
              decoded,
              equals(route),
              reason: 'Round-trip failed for route: $route',
            );
          },
          PropertyConfig(numTests: 200),
        );
        final result = await runner.run();
        expect(result.success, isTrue, reason: result.report);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // Property 16: Place No-Null String Fields Invariant
  // **Validates: Requirements 9.1**
  // ---------------------------------------------------------------------------
  group('Place No-Null String Fields Invariant', () {
    /// Generator for non-empty strings.
    final nonEmptyStringGen = Gen.string(minLength: 1, maxLength: 50);

    /// Generator for valid latitude values.
    final latGen = Gen.double_(min: -90.0, max: 90.0);

    /// Generator for valid longitude values.
    final lngGen = Gen.double_(min: -180.0, max: 180.0);

    /// Generator for a valid Coordinates instance.
    final coordsGen = latGen.flatMap(
      (lat) => lngGen.map((lng) => Coordinates(lat, lng)),
    );

    /// Generator for a MapProvider value.
    final providerGen = Gen.oneOf([MapProvider.googleMaps, MapProvider.osm]);

    /// Generator for a Place instance (reused from Property 1).
    final arbitraryPlace = nonEmptyStringGen.flatMap(
      (id) => nonEmptyStringGen.flatMap(
        (name) => nonEmptyStringGen.flatMap(
          (address) => coordsGen.flatMap(
            (coords) => providerGen.map(
              (provider) => Place(
                id: id,
                name: name,
                address: address,
                coordinates: coords,
                provider: provider,
              ),
            ),
          ),
        ),
      ),
    );

    test(
      'Property 16: Place id, name, address are never null or the string "null"',
      () async {
        final runner = PropertyTestRunner(
          arbitraryPlace,
          (Place place) {
            expect(place.id, isNotNull, reason: 'id must not be null');
            expect(place.name, isNotNull, reason: 'name must not be null');
            expect(place.address, isNotNull, reason: 'address must not be null');
            expect(
              place.id,
              isNot(equals('null')),
              reason: 'id must not equal the string "null"',
            );
            expect(
              place.name,
              isNot(equals('null')),
              reason: 'name must not equal the string "null"',
            );
            expect(
              place.address,
              isNot(equals('null')),
              reason: 'address must not equal the string "null"',
            );
          },
          PropertyConfig(numTests: 200),
        );
        final result = await runner.run();
        expect(result.success, isTrue, reason: result.report);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // Property 17: Route No-Null Numeric Fields Invariant
  // **Validates: Requirements 9.2**
  // ---------------------------------------------------------------------------
  group('Route No-Null Numeric Fields Invariant', () {
    /// Generator for valid latitude values.
    final latGen = Gen.double_(min: -90.0, max: 90.0);

    /// Generator for valid longitude values.
    final lngGen = Gen.double_(min: -180.0, max: 180.0);

    /// Generator for a valid Coordinates instance.
    final coordsGen = latGen.flatMap(
      (lat) => lngGen.map((lng) => Coordinates(lat, lng)),
    );

    /// Generator for a non-negative finite double.
    final nonNegDoubleGen = Gen.double_(min: 0.0, max: 1000000.0);

    /// Generator for a non-empty string id.
    final idGen = Gen.string(minLength: 1, maxLength: 30);

    /// Generator for a MapProvider value.
    final providerGen = Gen.oneOf([MapProvider.googleMaps, MapProvider.osm]);

    /// Generator for a RouteSegment.
    final routeSegmentGen = coordsGen
        .list(minLength: 1, maxLength: 3)
        .flatMap(
          (path) => nonNegDoubleGen.flatMap(
            (dist) => nonNegDoubleGen.map(
              (dur) => RouteSegment(
                path: path,
                distanceMeters: dist,
                durationSeconds: dur,
              ),
            ),
          ),
        );

    /// Generator for a Route (reused from Property 2).
    final arbitraryRoute = idGen.flatMap(
      (id) => routeSegmentGen.list(minLength: 1, maxLength: 2).flatMap(
        (segments) => nonNegDoubleGen.flatMap(
          (totalDist) => nonNegDoubleGen.flatMap(
            (totalDur) => providerGen.map(
              (provider) => Route(
                id: id,
                segments: segments,
                totalDistanceMeters: totalDist,
                totalDurationSeconds: totalDur,
                provider: provider,
              ),
            ),
          ),
        ),
      ),
    );

    test(
      'Property 17: Route totalDistanceMeters and totalDurationSeconds are not null and are finite',
      () async {
        final runner = PropertyTestRunner(
          arbitraryRoute,
          (Route route) {
            expect(
              route.totalDistanceMeters,
              isNotNull,
              reason: 'totalDistanceMeters must not be null',
            );
            expect(
              route.totalDurationSeconds,
              isNotNull,
              reason: 'totalDurationSeconds must not be null',
            );
            expect(
              route.totalDistanceMeters.isFinite,
              isTrue,
              reason:
                  'totalDistanceMeters must be finite, got ${route.totalDistanceMeters}',
            );
            expect(
              route.totalDurationSeconds.isFinite,
              isTrue,
              reason:
                  'totalDurationSeconds must be finite, got ${route.totalDurationSeconds}',
            );
          },
          PropertyConfig(numTests: 200),
        );
        final result = await runner.run();
        expect(result.success, isTrue, reason: result.report);
      },
    );
  });
}
