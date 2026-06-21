import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'adapters/google_maps_adapter.dart';
import 'adapters/osm_adapter.dart';
import 'cache/tile_cache.dart';
import 'config/package_config.dart';
import 'controller/map_controller_impl.dart';
import 'exceptions/exceptions.dart';
import 'interfaces/admin_boundary_service.dart';
import 'interfaces/map_controller.dart';
import 'interfaces/places_service.dart';
import 'interfaces/routing_service.dart';
import 'models/map_provider.dart';
import 'offline/offline_region_manager.dart';
import 'offline/tile_estimator.dart';
import 'scope/scope_guard.dart';
import 'services/admin_boundary_service_impl.dart';
import 'services/places_service_impl.dart';
import 'services/routing_service_impl.dart';

/// The central entry-point for the flutter_maps_package.
///
/// Call [initialize] once at application startup before accessing any
/// of the service getters ([controller], [places], [routing],
/// [adminBoundaries]).
///
/// ## Example
/// ```dart
/// await FlutterMapsPackage.initialize(
///   config: PackageConfig(
///     defaultProvider: MapProvider.osm,
///   ),
/// );
/// final ctrl = FlutterMapsPackage.controller;
/// ```
class FlutterMapsPackage {
  // ---------------------------------------------------------------------------
  // Singleton state
  // ---------------------------------------------------------------------------

  static FlutterMapsPackage? _instance;

  final MapController _controller;
  final PlacesService _places;
  final RoutingService _routing;
  final AdminBoundaryService _adminBoundaries;

  FlutterMapsPackage._({
    required MapController controller,
    required PlacesService places,
    required RoutingService routing,
    required AdminBoundaryService adminBoundaries,
  })  : _controller = controller,
        _places = places,
        _routing = routing,
        _adminBoundaries = adminBoundaries;

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------

  /// Initializes the package with the supplied [config].
  ///
  /// Must be called exactly once before using any service getter.
  ///
  /// Throws [InitializationException] if:
  /// - The package has already been initialized.
  /// - [config] fails validation (see [PackageConfig.validate]).
  static Future<void> initialize({required PackageConfig config}) async {
    if (_instance != null) {
      throw InitializationException(
        'Package has already been initialized.',
      );
    }

    // Validate configuration — throws InitializationException on any violation.
    config.validate();

    // ------------------------------------------------------------------
    // Build adapters map
    // ------------------------------------------------------------------
    final adapters = <MapProvider, dynamic>{};

    final apiKey = config.googleMapsApiKey;
    if (apiKey != null && apiKey.isNotEmpty) {
      adapters[MapProvider.googleMaps] = GoogleMapsAdapter(apiKey: apiKey);
    }
    adapters[MapProvider.osm] = OSMAdapter();

    // ------------------------------------------------------------------
    // File paths
    // ------------------------------------------------------------------
    final appDir = await getApplicationDocumentsDirectory();
    final dbBasePath = await getDatabasesPath();
    final tilesDir =
        '${appDir.path}${Platform.pathSeparator}flutter_maps_tiles';

    // ------------------------------------------------------------------
    // Open SQLite databases
    // ------------------------------------------------------------------
    final tileDb = await openDatabase(
      '$dbBasePath${Platform.pathSeparator}tile_index.db',
      version: 1,
      onCreate: (db, version) async {
        await TileCacheImpl.createTable(db);
      },
    );

    final regionDb = await openDatabase(
      '$dbBasePath${Platform.pathSeparator}offline_regions.db',
      version: 1,
      onCreate: (db, version) async {
        await OfflineRegionManager.createTable(db);
      },
    );

    // ------------------------------------------------------------------
    // Build core services
    // ------------------------------------------------------------------
    final tileCache = TileCacheImpl(
      config: config,
      db: tileDb,
      tilesDir: tilesDir,
    );

    final scopeGuard = ScopeGuard();
    final scope = config.scopeCountry;
    if (scope != null) {
      await scopeGuard.setCountryScope(scope);
    }

    // ------------------------------------------------------------------
    // Connectivity stream
    // ------------------------------------------------------------------
    final connectivityStream = Connectivity()
        .onConnectivityChanged
        .map((result) => result != ConnectivityResult.none);

    // ------------------------------------------------------------------
    // Default adapter used for OfflineRegionManager
    // ------------------------------------------------------------------
    final defaultAdapter = adapters.containsKey(config.defaultProvider)
        ? adapters[config.defaultProvider]
        : adapters.values.first;

    final offlineRegionManager = OfflineRegionManager(
      adapter: defaultAdapter,
      tileCache: tileCache,
      tileEstimator: const TileEstimator(),
      config: config,
      db: regionDb,
      tilesDir: tilesDir,
    );

    // ------------------------------------------------------------------
    // MapController
    // ------------------------------------------------------------------
    final controller = MapControllerImpl(
      config: config,
      adapters: Map.from(adapters),
      tileCache: tileCache,
      offlineRegionManager: offlineRegionManager,
      scopeGuard: scopeGuard,
      connectivityStream: connectivityStream,
    );
    controller.markInitialized();

    // ------------------------------------------------------------------
    // Services
    // ------------------------------------------------------------------
    final places = PlacesServiceImpl(
      adapters: Map.from(adapters),
      scopeGuard: scopeGuard,
      activeProvider: config.defaultProvider,
    );

    final routing = RoutingServiceImpl(
      adapters: Map.from(adapters),
      scopeGuard: scopeGuard,
      activeProvider: config.defaultProvider,
    );

    final adminBoundaries = AdminBoundaryServiceImpl();

    // ------------------------------------------------------------------
    // Commit singleton
    // ------------------------------------------------------------------
    _instance = FlutterMapsPackage._(
      controller: controller,
      places: places,
      routing: routing,
      adminBoundaries: adminBoundaries,
    );
  }

  // ---------------------------------------------------------------------------
  // Static getters
  // ---------------------------------------------------------------------------

  /// The [MapController] for camera, cache, offline, and provider management.
  ///
  /// Throws [InitializationException] if [initialize] has not been called.
  static MapController get controller {
    _checkInitialized();
    return _instance!._controller;
  }

  /// The [PlacesService] for place search operations.
  ///
  /// Throws [InitializationException] if [initialize] has not been called.
  static PlacesService get places {
    _checkInitialized();
    return _instance!._places;
  }

  /// The [RoutingService] for route and direction requests.
  ///
  /// Throws [InitializationException] if [initialize] has not been called.
  static RoutingService get routing {
    _checkInitialized();
    return _instance!._routing;
  }

  /// The [AdminBoundaryService] for administrative boundary queries.
  ///
  /// Throws [InitializationException] if [initialize] has not been called.
  static AdminBoundaryService get adminBoundaries {
    _checkInitialized();
    return _instance!._adminBoundaries;
  }

  // ---------------------------------------------------------------------------
  // Testing
  // ---------------------------------------------------------------------------

  /// Resets the singleton, allowing [initialize] to be called again.
  ///
  /// **For testing only.** Do not call in production code.
  @visibleForTesting
  static void reset() {
    _instance = null;
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  static void _checkInitialized() {
    if (_instance == null) {
      throw InitializationException(
        'FlutterMapsPackage has not been initialized. '
        'Call FlutterMapsPackage.initialize() first.',
      );
    }
  }
}
