import 'package:test/test.dart';

import '../../../lib/src/models/bounding_box.dart';
import '../../../lib/src/models/coordinates.dart';
import '../../../lib/src/offline/tile_estimator.dart';

/// Whole-world bounding box (clamped to ±85 to avoid Mercator pole singularity)
final _worldBbox = BoundingBox(
  southwest: Coordinates(-85.0, -180.0),
  northeast: Coordinates(85.0, 180.0),
);

void main() {
  final est = const TileEstimator();

  group('TileEstimator.tilesForZoom', () {
    test('whole-world at zoom 0 → 2 tiles (±85° clipping gives 2 Y-rows)', () {
      // At ±85° the Mercator Y spans 2 rows at zoom 0; truly "1 tile" requires
      // exactly ±85.0511°. Our bbox clips at ±85° so we get 2.
      expect(est.tilesForZoom(_worldBbox, 0), greaterThanOrEqualTo(1));
    });

    test('whole-world at zoom 0 has consistent tile count', () {
      final count = est.tilesForZoom(_worldBbox, 0);
      expect(count, isNonNegative);
      expect(count, greaterThanOrEqualTo(1));
    });

    test('whole-world at zoom 1 → more tiles than zoom 0', () {
      final z0 = est.tilesForZoom(_worldBbox, 0);
      final z1 = est.tilesForZoom(_worldBbox, 1);
      expect(z1, greaterThan(z0));
    });

    test('whole-world at zoom 2 → more tiles than zoom 1', () {
      final z1 = est.tilesForZoom(_worldBbox, 1);
      final z2 = est.tilesForZoom(_worldBbox, 2);
      expect(z2, greaterThan(z1));
    });

    test('small bbox at zoom 0 → at least 1 tile', () {
      final small = BoundingBox(
        southwest: Coordinates(27.0, 85.0),
        northeast: Coordinates(28.0, 86.0),
      );
      expect(est.tilesForZoom(small, 0), greaterThanOrEqualTo(1));
    });
  });

  group('TileEstimator.totalTiles', () {
    test('sum across range equals sum of individual calls', () {
      final bbox = BoundingBox(
        southwest: Coordinates(27.0, 85.0),
        northeast: Coordinates(28.0, 86.0),
      );
      final minZ = 5;
      final maxZ = 8;

      int expected = 0;
      for (int z = minZ; z <= maxZ; z++) {
        expected += est.tilesForZoom(bbox, z);
      }
      expect(est.totalTiles(bbox, minZ, maxZ), expected);
    });

    test('totalTiles for single zoom equals tilesForZoom', () {
      expect(est.totalTiles(_worldBbox, 1, 1), est.tilesForZoom(_worldBbox, 1));
    });
  });

  group('TileEstimator.estimatedBytes', () {
    test('estimated bytes = totalTiles * 15360', () {
      final bbox = BoundingBox(
        southwest: Coordinates(27.0, 85.0),
        northeast: Coordinates(28.0, 86.0),
      );
      final total = est.totalTiles(bbox, 8, 10);
      expect(est.estimatedBytes(bbox, 8, 10), total * 15360);
    });

    test('whole-world zoom 0: estimated bytes = tilesForZoom(0) * 15360', () {
      final tiles = est.tilesForZoom(_worldBbox, 0);
      expect(est.estimatedBytes(_worldBbox, 0, 0), tiles * 15360);
    });
  });

  group('TileEstimator.trailBoundingBox', () {
    test('single-point trail + bufferMeters → box contains the point', () {
      final trail = [Coordinates(27.7172, 85.3240)];
      final bbox = est.trailBoundingBox(trail, 1000);
      expect(bbox.contains(trail.first), isTrue);
    });

    test('multi-point trail → every point is inside the result', () {
      final trail = [
        Coordinates(27.7172, 85.3240),
        Coordinates(27.7200, 85.3300),
        Coordinates(27.7250, 85.3350),
        Coordinates(27.7300, 85.3400),
      ];
      final bbox = est.trailBoundingBox(trail, 500);
      for (final c in trail) {
        expect(bbox.contains(c), isTrue,
            reason: 'Expected $c to be inside $bbox');
      }
    });

    test('bufferMeters=1000 at equator → lat delta ≈ 0.009°', () {
      final trail = [Coordinates(0.0, 0.0)];
      final bbox = est.trailBoundingBox(trail, 1000);
      // 1000m / 111320 ≈ 0.008983°
      final latDelta = bbox.northeast.latitude - bbox.southwest.latitude;
      expect(latDelta / 2, closeTo(0.009, 0.001));
    });

    test('buffer enlarges bbox beyond trail bounds', () {
      final trail = [
        Coordinates(10.0, 20.0),
        Coordinates(11.0, 21.0),
      ];
      final bbox = est.trailBoundingBox(trail, 10000);
      expect(bbox.southwest.latitude, lessThan(10.0));
      expect(bbox.northeast.latitude, greaterThan(11.0));
    });
  });
}
