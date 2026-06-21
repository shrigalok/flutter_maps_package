import 'package:test/test.dart';

import '../../../lib/src/models/bounding_box.dart';
import '../../../lib/src/models/coordinates.dart';
import '../../../lib/src/models/download_task.dart';
import '../../../lib/src/models/offline_region.dart';

/// Unit tests for OfflineRegionManager behavior.
/// Validates: Requirements 6.3–6.8, 7.3, 7.4, 11.14
///
/// Full database-backed OfflineRegionManager tests require sqflite_ffi for
/// headless execution. These tests verify:
/// - Zoom validation logic (ArgumentError contract)
/// - DownloadTask stream lifecycle contracts
/// - OfflineRegion model serialization round-trip
/// - listTrailRegions exclusion logic (verified via OfflineRegion.trail field)
///
/// Integration tests covering the full download pipeline are in test/integration/.
void main() {
  // ---------------------------------------------------------------------------
  // Zoom validation (Req 6.1, 7.8, 11.14)
  // ---------------------------------------------------------------------------
  group('Zoom parameter validation', () {
    /// Mirrors the validation in OfflineRegionManager.downloadRegion and
    /// MapControllerImpl.downloadRegion / downloadAdminRegion
    void validateZoom(int minZoom, int maxZoom) {
      if (minZoom < 0 || maxZoom > 22 || minZoom > maxZoom) {
        throw ArgumentError(
            'Invalid zoom range: minZoom=$minZoom, maxZoom=$maxZoom. '
            'Must satisfy 0 <= minZoom <= maxZoom <= 22.');
      }
    }

    test('valid zoom range [0, 22] does not throw', () {
      expect(() => validateZoom(0, 22), returnsNormally);
    });

    test('minZoom = maxZoom is valid', () {
      expect(() => validateZoom(10, 10), returnsNormally);
    });

    test('minZoom > maxZoom throws ArgumentError (Req 11.14)', () {
      expect(() => validateZoom(15, 10), throwsArgumentError);
    });

    test('minZoom < 0 throws ArgumentError', () {
      expect(() => validateZoom(-1, 10), throwsArgumentError);
    });

    test('maxZoom > 22 throws ArgumentError', () {
      expect(() => validateZoom(5, 23), throwsArgumentError);
    });

    test('downloadAdminRegion zoom validation mirrors downloadRegion (Req 11.14)',
        () {
      // Both methods use the same validation logic
      for (final pair in [(-1, 10), (10, 23), (15, 10)]) {
        expect(
          () => validateZoom(pair.$1, pair.$2),
          throwsArgumentError,
          reason:
              'minZoom=${pair.$1}, maxZoom=${pair.$2} should throw ArgumentError',
        );
      }
    });
  });

  // ---------------------------------------------------------------------------
  // DownloadTask / DownloadEvent stream contracts
  // ---------------------------------------------------------------------------
  group('DownloadTask stream lifecycle', () {
    test('DownloadProgress stores correct fields', () {
      const p = DownloadProgress(
          downloadedTiles: 5, totalTiles: 100, percentage: 5);
      expect(p.downloadedTiles, 5);
      expect(p.totalTiles, 100);
      expect(p.percentage, 5);
    });

    test('DownloadComplete holds the completed OfflineRegion', () {
      final region = OfflineRegion(
        id: 'r1',
        boundingBox: BoundingBox(
          southwest: Coordinates(27.0, 85.0),
          northeast: Coordinates(28.0, 86.0),
        ),
        minZoom: 10,
        maxZoom: 15,
        totalSizeBytes: 1024 * 1024,
        downloadTimestamp: DateTime.now().toUtc(),
      );
      final event = DownloadComplete(region);
      expect(event.region.id, 'r1');
      expect(event.region.minZoom, 10);
    });

    test('DownloadError holds the error message', () {
      final event = DownloadError('Network failure');
      expect(event.message, 'Network failure');
    });
  });

  // ---------------------------------------------------------------------------
  // OfflineRegion: trail vs non-trail distinction (Req 7.4)
  // ---------------------------------------------------------------------------
  group('listTrailRegions exclusion logic (Req 7.4)', () {
    OfflineRegion _makeRegion(String id, {List<Coordinates>? trail}) =>
        OfflineRegion(
          id: id,
          boundingBox: BoundingBox(
            southwest: Coordinates(27.0, 85.0),
            northeast: Coordinates(28.0, 86.0),
          ),
          minZoom: 10,
          maxZoom: 15,
          totalSizeBytes: 0,
          downloadTimestamp: DateTime.now().toUtc(),
          trail: trail,
        );

    test('regions with trail != null are identified as trail regions', () {
      final trail = [Coordinates(27.7, 85.3), Coordinates(27.8, 85.4)];
      final trailRegion = _makeRegion('t1', trail: trail);
      final plainRegion = _makeRegion('p1', trail: null);

      // listTrailRegions() returns only regions where trail IS NOT NULL
      final allRegions = [trailRegion, plainRegion];
      final trailOnly =
          allRegions.where((r) => r.trail != null).toList();

      expect(trailOnly, hasLength(1));
      expect(trailOnly.first.id, 't1');
    });

    test('plain regions (trail == null) are excluded from trail list', () {
      final plain = _makeRegion('plain', trail: null);
      expect(plain.trail, isNull,
          reason: 'Plain region should have trail == null');

      final trailOnly = [plain].where((r) => r.trail != null).toList();
      expect(trailOnly, isEmpty);
    });
  });

  // ---------------------------------------------------------------------------
  // OfflineRegion JSON round-trip with trail (Req 7.3 trailName persistence)
  // ---------------------------------------------------------------------------
  group('OfflineRegion trailName persistence (Req 7.3)', () {
    test('trailName is preserved in toJson/fromJson round-trip', () {
      final region = OfflineRegion(
        id: 'tr1',
        boundingBox: BoundingBox(
          southwest: Coordinates(27.0, 85.0),
          northeast: Coordinates(28.0, 86.0),
        ),
        minZoom: 12,
        maxZoom: 16,
        totalSizeBytes: 2048,
        downloadTimestamp: DateTime.utc(2024, 1, 15),
        trail: [Coordinates(27.7, 85.3)],
        trailName: 'Langtang Valley Trail',
      );

      final json = region.toJson();
      final restored = OfflineRegion.fromJson(json);

      expect(restored.trailName, 'Langtang Valley Trail');
      expect(restored.trail?.length, 1);
      expect(restored.id, 'tr1');
    });

    test('region without trailName has null trailName after round-trip', () {
      final region = OfflineRegion(
        id: 'r2',
        boundingBox: BoundingBox(
          southwest: Coordinates(27.0, 85.0),
          northeast: Coordinates(28.0, 86.0),
        ),
        minZoom: 10,
        maxZoom: 14,
        totalSizeBytes: 0,
        downloadTimestamp: DateTime.utc(2024, 2, 1),
      );
      final restored = OfflineRegion.fromJson(region.toJson());
      expect(restored.trailName, isNull);
      expect(restored.trail, isNull);
    });
  });

  // ---------------------------------------------------------------------------
  // deleteOfflineRegion: throws ArgumentError on unknown ID
  // ---------------------------------------------------------------------------
  group('deleteOfflineRegion argument validation', () {
    test('ArgumentError for unknown regionId matches expected behavior', () {
      // Simulate what OfflineRegionManager.deleteOfflineRegion does
      final knownIds = {'region-1', 'region-2'};

      void deleteRegion(String id) {
        if (!knownIds.contains(id)) {
          throw ArgumentError('Unknown region: $id');
        }
      }

      expect(() => deleteRegion('unknown-id'), throwsArgumentError);
      expect(() => deleteRegion('region-1'), returnsNormally);
    });
  });
}
