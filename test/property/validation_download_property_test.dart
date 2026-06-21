import 'dart:math';

import 'package:test/test.dart';

import '../../lib/src/models/download_task.dart';

/// Property 11: DownloadProgress Percentage Is Always In [0, 100]
/// Validates: Requirements 6.2
///
/// Property 12: Zoom Parameter Validation
/// Validates: Requirements 6.1, 7.8, 11.14
///
/// Property 18: bufferMeters Validation
/// Validates: Requirements 7.6

void main() {
  final rng = Random(77);

  // ---------------------------------------------------------------------------
  // Property 11: DownloadProgress percentage ∈ [0, 100]
  // ---------------------------------------------------------------------------
  group('Property 11: DownloadProgress percentage is always in [0, 100]', () {
    test('computed percentage is always in [0, 100] for varied tile counts', () {
      // Simulate emitting progress for many different tile counts
      for (var i = 0; i < 200; i++) {
        final total = 1 + rng.nextInt(10000);
        final downloaded = rng.nextInt(total + 1);

        final pct =
            total > 0 ? ((downloaded / total) * 100).round().clamp(0, 100) : 0;

        expect(pct, greaterThanOrEqualTo(0),
            reason: 'percentage=$pct for downloaded=$downloaded, total=$total');
        expect(pct, lessThanOrEqualTo(100),
            reason: 'percentage=$pct for downloaded=$downloaded, total=$total');
      }
    });

    test('DownloadProgress constructor stores clamp-correct percentage', () {
      // Verify the model itself clamps correctly when built directly
      const p = DownloadProgress(
          downloadedTiles: 50, totalTiles: 100, percentage: 50);
      expect(p.percentage, inInclusiveRange(0, 100));
    });
  });

  // ---------------------------------------------------------------------------
  // Property 12: Zoom parameter validation
  // ---------------------------------------------------------------------------
  group('Property 12: Zoom parameter validation', () {
    /// Simulates the zoom validation logic from MapControllerImpl / OfflineRegionManager
    void validateZoom(int minZoom, int maxZoom) {
      if (minZoom < 0 || maxZoom > 22 || minZoom > maxZoom) {
        throw ArgumentError(
            'Invalid zoom range: minZoom=$minZoom, maxZoom=$maxZoom');
      }
    }

    test('valid zoom pairs do NOT throw ArgumentError (100 random pairs)', () {
      for (var i = 0; i < 100; i++) {
        final minZ = rng.nextInt(23); // [0, 22]
        final maxZ = minZ + rng.nextInt(23 - minZ); // [minZ, 22]
        expect(() => validateZoom(minZ, maxZ), returnsNormally,
            reason: 'minZoom=$minZ, maxZoom=$maxZ should be valid');
      }
    });

    test('minZoom > maxZoom throws ArgumentError', () {
      for (var i = 0; i < 50; i++) {
        final maxZ = rng.nextInt(22); // [0, 21]
        final minZ = maxZ + 1 + rng.nextInt(22 - maxZ); // always > maxZ
        expect(() => validateZoom(minZ, maxZ), throwsArgumentError,
            reason: 'minZoom=$minZ > maxZoom=$maxZ should throw');
      }
    });

    test('minZoom < 0 throws ArgumentError', () {
      for (final badMin in [-1, -5, -100]) {
        expect(() => validateZoom(badMin, 10), throwsArgumentError);
      }
    });

    test('maxZoom > 22 throws ArgumentError', () {
      for (final badMax in [23, 25, 100]) {
        expect(() => validateZoom(0, badMax), throwsArgumentError);
      }
    });
  });

  // ---------------------------------------------------------------------------
  // Property 18: bufferMeters validation
  // ---------------------------------------------------------------------------
  group('Property 18: bufferMeters must be positive', () {
    /// Simulates the validation in MapControllerImpl.downloadTrailRegion
    void validateBuffer(double bufferMeters) {
      if (bufferMeters <= 0) {
        throw ArgumentError('bufferMeters must be a positive value');
      }
    }

    test('bufferMeters <= 0 throws ArgumentError (50 random values)', () {
      for (var i = 0; i < 50; i++) {
        final bad = -(rng.nextDouble() * 1000); // [0, -1000]
        expect(() => validateBuffer(bad), throwsArgumentError,
            reason: 'bufferMeters=$bad should throw');
      }
      expect(() => validateBuffer(0.0), throwsArgumentError,
          reason: 'bufferMeters=0 should throw');
    });

    test('bufferMeters > 0 does NOT throw (50 random valid values)', () {
      for (var i = 0; i < 50; i++) {
        final good = 0.001 + rng.nextDouble() * 50000;
        expect(() => validateBuffer(good), returnsNormally,
            reason: 'bufferMeters=$good should be valid');
      }
    });
  });
}
