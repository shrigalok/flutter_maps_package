import 'dart:math';

import 'package:test/test.dart';

import '../../lib/src/models/bounding_box.dart';
import '../../lib/src/models/coordinates.dart';
import '../../lib/src/offline/tile_estimator.dart';

/// Property 7: Trail BoundingBox Contains All Trail Points
/// Validates: Requirements 7.2
void main() {
  final rng = Random(42);
  final est = const TileEstimator();

  group('Property 7: trailBoundingBox contains all trail points', () {
    test(
        '100 random trails with buffer > 0: bbox contains every trail point',
        () {
      for (var i = 0; i < 100; i++) {
        // Generate a trail with 2–8 random coordinates
        final length = 2 + rng.nextInt(7);
        final trail = <Coordinates>[];
        for (var j = 0; j < length; j++) {
          final lat = -80 + rng.nextDouble() * 160; // [-80, 80]
          final lng = -170 + rng.nextDouble() * 340; // [-170, 170]
          trail.add(Coordinates(lat.clamp(-90.0, 90.0), lng.clamp(-180.0, 180.0)));
        }

        // Buffer of 100–10000 metres
        final buffer = 100 + rng.nextDouble() * 9900;

        final bbox = est.trailBoundingBox(trail, buffer);

        for (final c in trail) {
          expect(
            bbox.contains(c),
            isTrue,
            reason:
                'trailBoundingBox with buffer=$buffer should contain $c, but bbox=$bbox',
          );
        }
      }
    });

    test('single-point trail: bbox contains the point', () {
      final trail = [Coordinates(27.7172, 85.3240)];
      final bbox = est.trailBoundingBox(trail, 500);
      expect(bbox.contains(trail.first), isTrue);
    });

    test('zero buffer: bbox still contains the trail points (exact bounds)', () {
      final trail = [
        Coordinates(10.0, 20.0),
        Coordinates(11.0, 21.0),
      ];
      // Very small buffer (not zero since clamp prevents zero-width)
      final bbox = est.trailBoundingBox(trail, 0.001);
      for (final c in trail) {
        expect(bbox.contains(c), isTrue);
      }
    });
  });

  group('TileEstimator estimatedBytes', () {
    test('estimatedBytes = totalTiles * 15360', () {
      final bbox = BoundingBox(
        southwest: Coordinates(27.0, 85.0),
        northeast: Coordinates(28.0, 86.0),
      );
      final tiles = est.totalTiles(bbox, 8, 10);
      expect(est.estimatedBytes(bbox, 8, 10), tiles * 15360);
    });
  });
}
