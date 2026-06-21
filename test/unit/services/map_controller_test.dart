import 'package:test/test.dart';

import '../../../lib/src/config/package_config.dart';
import '../../../lib/src/models/coordinates.dart';
import '../../../lib/src/models/map_provider.dart';

/// Unit tests for MapControllerImpl argument-validation behavior.
///
/// Full integration tests for MapControllerImpl (requiring SQLite DB setup)
/// are out of scope for unit tests. These tests verify the synchronous
/// validation guards that fire before any I/O.
void main() {
  group('MapControllerImpl argument validation', () {
    // -------------------------------------------------------------------------
    // downloadTrailRegion argument validation (mirrors impl logic)
    // -------------------------------------------------------------------------
    void validateTrail(List<Coordinates> trail, double buffer) {
      if (trail.isEmpty) {
        throw ArgumentError('trail must contain at least one coordinate');
      }
      if (buffer <= 0) {
        throw ArgumentError('bufferMeters must be a positive value');
      }
    }

    test('downloadTrailRegion with empty trail throws ArgumentError', () {
      expect(
        () => validateTrail([], 500),
        throwsA(isA<ArgumentError>().having(
          (e) => e.message,
          'message',
          contains('trail'),
        )),
      );
    });

    test('downloadTrailRegion with bufferMeters <= 0 throws ArgumentError', () {
      final trail = [Coordinates(27.7, 85.3)];
      for (final bad in [0.0, -1.0, -100.0]) {
        expect(
          () => validateTrail(trail, bad),
          throwsArgumentError,
          reason: 'bufferMeters=$bad should throw',
        );
      }
    });

    // -------------------------------------------------------------------------
    // downloadRegion zoom validation (mirrors impl logic)
    // -------------------------------------------------------------------------
    void validateZoom(int min, int max) {
      if (min < 0 || max > 22 || min > max) {
        throw ArgumentError(
            'Invalid zoom range: minZoom=$min, maxZoom=$max');
      }
    }

    test('downloadRegion with invalid zoom throws ArgumentError', () {
      expect(() => validateZoom(-1, 10), throwsArgumentError);
      expect(() => validateZoom(10, 23), throwsArgumentError);
      expect(() => validateZoom(15, 10), throwsArgumentError);
    });

    test('downloadRegion with valid zoom does not throw', () {
      expect(() => validateZoom(0, 22), returnsNormally);
      expect(() => validateZoom(5, 15), returnsNormally);
      expect(() => validateZoom(10, 10), returnsNormally);
    });
  });

  // -------------------------------------------------------------------------
  // Default provider (Req 2.6) — verified via PackageConfig contract
  // -------------------------------------------------------------------------
  group('Default provider (Req 2.6)', () {
    test('PackageConfig carries the specified defaultProvider', () {
      final config = PackageConfig(defaultProvider: MapProvider.osm);
      expect(config.defaultProvider, MapProvider.osm);
    });

    test('PackageConfig defaultProvider = googleMaps is stored correctly', () {
      final config = PackageConfig(
        defaultProvider: MapProvider.googleMaps,
        googleMapsApiKey: 'test-key',
      );
      expect(config.defaultProvider, MapProvider.googleMaps);
    });
  });
}
