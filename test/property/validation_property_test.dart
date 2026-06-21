import 'dart:math';
import 'package:test/test.dart';

import '../../lib/src/config/package_config.dart';
import '../../lib/src/exceptions/exceptions.dart';
import '../../lib/src/models/map_provider.dart';

void main() {
  final rng = Random(42);

  // ---------------------------------------------------------------------------
  // Property 8: Valid ranges are accepted
  // ---------------------------------------------------------------------------
  group('Property 8: PackageConfig validates valid ranges', () {
    test('random valid cacheMaxSizeBytes and cacheTtl do not throw (100 iterations)',
        () {
      for (var i = 0; i < 100; i++) {
        // cacheMaxSizeBytes in [1, 10_737_418_240]
        final maxBytes = 1 + (rng.nextDouble() * 10737418239).round();
        // cacheTtl in [1s, 365d]
        final ttlSeconds = 1 + (rng.nextDouble() * (365 * 86400 - 1)).round();

        final config = PackageConfig(
          defaultProvider: MapProvider.osm,
          cacheMaxSizeBytes: maxBytes,
          cacheTtl: Duration(seconds: ttlSeconds),
        );
        expect(
          () => config.validate(),
          returnsNormally,
          reason:
              'cacheMaxSizeBytes=$maxBytes, cacheTtl=${ttlSeconds}s should be valid',
        );
      }
    });
  });

  // ---------------------------------------------------------------------------
  // Property 9: Out-of-range values are rejected
  // ---------------------------------------------------------------------------
  group('Property 9: PackageConfig rejects out-of-range values', () {
    test('cacheMaxSizeBytes = 0 throws InitializationException', () {
      final config = PackageConfig(
        defaultProvider: MapProvider.osm,
        cacheMaxSizeBytes: 0,
      );
      expect(() => config.validate(), throwsA(isA<InitializationException>()));
    });

    test('cacheMaxSizeBytes > 10_737_418_240 throws InitializationException',
        () {
      final config = PackageConfig(
        defaultProvider: MapProvider.osm,
        cacheMaxSizeBytes: 10737418241,
      );
      expect(() => config.validate(), throwsA(isA<InitializationException>()));
    });

    test('cacheTtl = 0 seconds throws InitializationException', () {
      final config = PackageConfig(
        defaultProvider: MapProvider.osm,
        cacheTtl: Duration.zero,
      );
      expect(() => config.validate(), throwsA(isA<InitializationException>()));
    });

    test('cacheTtl > 365 days throws InitializationException', () {
      final config = PackageConfig(
        defaultProvider: MapProvider.osm,
        cacheTtl: const Duration(days: 366),
      );
      expect(() => config.validate(), throwsA(isA<InitializationException>()));
    });

    test('random negative cacheMaxSizeBytes values throw (50 iterations)', () {
      for (var i = 0; i < 50; i++) {
        final bad = -(1 + rng.nextInt(1000000));
        final config = PackageConfig(
          defaultProvider: MapProvider.osm,
          cacheMaxSizeBytes: bad,
        );
        expect(() => config.validate(), throwsA(isA<InitializationException>()),
            reason: 'cacheMaxSizeBytes=$bad should throw');
      }
    });
  });

  // ---------------------------------------------------------------------------
  // Property 10: GoogleMaps provider requires API key
  // ---------------------------------------------------------------------------
  group('Property 10: GoogleMaps provider requires API key', () {
    test('GoogleMaps + null API key throws InitializationException', () {
      final config = PackageConfig(
        defaultProvider: MapProvider.googleMaps,
        googleMapsApiKey: null,
      );
      expect(() => config.validate(), throwsA(isA<InitializationException>()));
    });

    test('GoogleMaps + empty API key throws InitializationException', () {
      final config = PackageConfig(
        defaultProvider: MapProvider.googleMaps,
        googleMapsApiKey: '',
      );
      expect(() => config.validate(), throwsA(isA<InitializationException>()));
    });

    test('GoogleMaps + valid API key does NOT throw', () {
      final config = PackageConfig(
        defaultProvider: MapProvider.googleMaps,
        googleMapsApiKey: 'AIzaSyValidKey123',
      );
      expect(() => config.validate(), returnsNormally);
    });

    test('OSM provider + no API key does NOT throw', () {
      final config = PackageConfig(defaultProvider: MapProvider.osm);
      expect(() => config.validate(), returnsNormally);
    });
  });

  // ---------------------------------------------------------------------------
  // Property 15: Country code validation
  // ---------------------------------------------------------------------------
  group('Property 15: Country code validation', () {
    for (final valid in ['NP', 'US', 'IN', 'DE', 'GB', 'AU']) {
      test('valid country code "$valid" is accepted', () {
        final config = PackageConfig(
          defaultProvider: MapProvider.osm,
          scopeCountry: CountryScope(countryCode: valid),
        );
        expect(() => config.validate(), returnsNormally);
      });
    }

    for (final invalid in ['np', '12', 'USA', '', 'a', 'abc', 'N1']) {
      test('invalid country code "$invalid" throws InitializationException', () {
        final config = PackageConfig(
          defaultProvider: MapProvider.osm,
          scopeCountry: CountryScope(countryCode: invalid),
        );
        expect(() => config.validate(), throwsA(isA<InitializationException>()),
            reason: '"$invalid" should be rejected');
      });
    }
  });
}
