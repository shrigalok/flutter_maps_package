import '../cache/tile_key.dart';
import '../exceptions/exceptions.dart';
import '../models/admin_unit.dart';
import '../models/map_provider.dart';

/// Callback invoked by [TileCache.get] when a stale tile is served because the
/// network refresh failed.
///
/// - [tileKey]: identifies the tile that was served stale.
/// - [ageSeconds]: how old the cached tile is, in seconds.
///
/// See requirement 5.3.
typedef CacheStaleCallback = void Function(TileKey tileKey, int ageSeconds);

/// Constrains map operations to a specific country and optional administrative
/// levels within that country.
class CountryScope {
  /// ISO 3166-1 alpha-2 country code (e.g. `"US"`, `"DE"`).
  ///
  /// Must consist of exactly two uppercase ASCII letters. Validated by
  /// [PackageConfig.validate].
  final String countryCode;

  /// Optional list of administrative levels to restrict operations to within
  /// the country.
  final List<AdminLevel>? adminLevels;

  /// Creates a [CountryScope] for the given [countryCode] and optional
  /// [adminLevels].
  const CountryScope({
    required this.countryCode,
    this.adminLevels,
  });
}

/// Top-level configuration for the flutter_maps_package.
///
/// Pass an instance to `FlutterMapsPackage.initialize` before using any
/// package functionality.
///
/// ## Defaults
/// - [cacheTtl] defaults to 30 days (`Duration(seconds: 2_592_000)`).
/// - [cacheMaxSizeBytes] defaults to 1 GB (`1_073_741_824` bytes).
///
/// ## Validation
/// Call [validate] to assert that all fields are within their accepted ranges.
/// `FlutterMapsPackage.initialize` calls [validate] automatically.
class PackageConfig {
  /// API key required when [defaultProvider] is [MapProvider.googleMaps].
  ///
  /// Ignored for other providers.
  final String? googleMapsApiKey;

  /// The map provider used when none is specified at the call site.
  final MapProvider defaultProvider;

  /// How long a cached tile is considered fresh.
  ///
  /// Must be between `Duration(seconds: 1)` and `Duration(days: 365)`.
  /// Defaults to 30 days.
  final Duration cacheTtl;

  /// Maximum number of bytes the on-disk tile cache may occupy.
  ///
  /// Must be between `1` and `10_737_418_240` (10 GB).
  /// Defaults to `1_073_741_824` (1 GB).
  final int cacheMaxSizeBytes;

  /// Optional country scope that restricts map operations to a single country.
  final CountryScope? scopeCountry;

  /// Optional callback invoked when a stale tile is served from cache because
  /// a network refresh failed (requirement 5.3).
  final CacheStaleCallback? cacheStaleCallback;

  /// Creates a [PackageConfig].
  ///
  /// [cacheTtl] defaults to 30 days and [cacheMaxSizeBytes] defaults to 1 GB.
  const PackageConfig({
    this.googleMapsApiKey,
    required this.defaultProvider,
    this.cacheTtl = const Duration(seconds: 2592000), // 30 days
    this.cacheMaxSizeBytes = 1073741824, // 1 GB
    this.scopeCountry,
    this.cacheStaleCallback,
  });

  /// Validates all configuration fields, throwing [InitializationException]
  /// for the first violation found.
  ///
  /// Violations checked:
  /// 1. [cacheMaxSizeBytes] must be in `[1, 10_737_418_240]`.
  /// 2. [cacheTtl] must be in `[Duration(seconds: 1), Duration(days: 365)]`.
  /// 3. [scopeCountry] country code must match `^[A-Z]{2}$`.
  /// 4. [defaultProvider] is [MapProvider.googleMaps] but [googleMapsApiKey]
  ///    is `null` or empty.
  void validate() {
    const int cacheMinBytes = 1;
    const int cacheMaxBytes = 10737418240; // 10 GB

    if (cacheMaxSizeBytes < cacheMinBytes ||
        cacheMaxSizeBytes > cacheMaxBytes) {
      throw InitializationException(
        'cacheMaxSizeBytes must be in [$cacheMinBytes, $cacheMaxBytes], '
        'but got $cacheMaxSizeBytes.',
      );
    }

    const Duration ttlMin = Duration(seconds: 1);
    const Duration ttlMax = Duration(days: 365);

    if (cacheTtl < ttlMin || cacheTtl > ttlMax) {
      throw InitializationException(
        'cacheTtl must be in [${ttlMin.inSeconds}s, ${ttlMax.inDays}d], '
        'but got ${cacheTtl.inSeconds}s.',
      );
    }

    final scope = scopeCountry;
    if (scope != null) {
      final countryCodeRegex = RegExp(r'^[A-Z]{2}$');
      if (!countryCodeRegex.hasMatch(scope.countryCode)) {
        throw InitializationException(
          'Invalid country code "${scope.countryCode}": '
          'must be an ISO 3166-1 alpha-2 code (two uppercase letters, e.g. "US").',
        );
      }
    }

    if (defaultProvider == MapProvider.googleMaps &&
        (googleMapsApiKey == null || googleMapsApiKey!.isEmpty)) {
      throw InitializationException(
        'googleMapsApiKey is required when defaultProvider is '
        'MapProvider.googleMaps.',
      );
    }
  }
}
