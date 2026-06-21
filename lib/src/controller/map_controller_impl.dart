import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;

import '../cache/tile_cache.dart';
import '../config/package_config.dart';
import '../exceptions/exceptions.dart';
import '../interfaces/map_controller.dart';
import '../interfaces/map_provider_adapter.dart';
import '../models/admin_unit.dart';
import '../models/bounding_box.dart';
import '../models/cache_stats.dart';
import '../models/camera_position.dart';
import '../models/coordinates.dart';
import '../models/download_task.dart';
import '../models/map_provider.dart';
import '../models/offline_region.dart';
import '../offline/offline_region_manager.dart';
import '../offline/tile_estimator.dart';
import '../scope/scope_guard.dart';

/// Concrete implementation of [MapController].
///
/// Wires together the tile cache, offline region manager, scope guard, and
/// provider adapters to provide a unified map control surface.
///
/// Call [markInitialized] immediately after construction (done by
/// [FlutterMapsPackage.initialize]) before any public method is used.
///
/// Requirements: 2.1–2.8, 5.5–5.6, 6.1–6.9, 7.1–7.9, 11.11–11.12, 11.14.
class MapControllerImpl implements MapController {
  final PackageConfig _config;
  final Map<MapProvider, MapProviderAdapter> _adapters;
  final TileCache _tileCache;
  final OfflineRegionManager _offlineRegionManager;
  final ScopeGuard _scopeGuard;
  final TileEstimator _tileEstimator;

  late MapProvider _activeProvider;
  CameraPosition _cameraPosition = CameraPosition(
    center: Coordinates(0, 0),
    zoom: 0,
  );

  bool _initialized = false;
  bool _offlineMode = false;

  StreamSubscription<bool>? _connectivitySubscription;

  /// Creates a [MapControllerImpl].
  ///
  /// The [connectivityStream] should emit `true` when the device is online and
  /// `false` when offline. A placeholder `Stream<bool>.empty()` is acceptable
  /// when connectivity monitoring is not needed.
  MapControllerImpl({
    required PackageConfig config,
    required Map<MapProvider, MapProviderAdapter> adapters,
    required TileCache tileCache,
    required OfflineRegionManager offlineRegionManager,
    required ScopeGuard scopeGuard,
    required Stream<bool> connectivityStream,
    TileEstimator tileEstimator = const TileEstimator(),
  })  : _config = config,
        _adapters = adapters,
        _tileCache = tileCache,
        _offlineRegionManager = offlineRegionManager,
        _scopeGuard = scopeGuard,
        _tileEstimator = tileEstimator {
    // Apply the default provider from config immediately (Req 2.6).
    _activeProvider = config.defaultProvider;

    // Wire connectivity stream.
    _connectivitySubscription = connectivityStream.listen((isOnline) {
      if (isOnline) {
        _offlineMode = false;
        // Log informational message if active provider is OSM but default is
        // GoogleMaps — user may want to switch back explicitly (Req 2.8).
        if (_activeProvider == MapProvider.osm &&
            _config.defaultProvider == MapProvider.googleMaps) {
          debugPrint(
            'flutter_maps_package: Device is back online. '
            'Google Maps is now available. Call setProvider(MapProvider.googleMaps) '
            'to switch back to the default provider.',
          );
        }
      } else {
        _offlineMode = true;
      }
    });
  }

  /// Marks this controller as initialized.
  ///
  /// Must be called exactly once by [FlutterMapsPackage.initialize] after
  /// construction. All public methods throw [InitializationException] until
  /// this is called.
  void markInitialized() {
    _initialized = true;
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  /// Cancels the connectivity subscription. Called during teardown.
  void dispose() {
    _connectivitySubscription?.cancel();
  }

  // ---------------------------------------------------------------------------
  // Provider management
  // ---------------------------------------------------------------------------

  @override
  MapProvider get activeProvider {
    _checkInitialized();
    return _activeProvider;
  }

  @override
  Future<void> setProvider(MapProvider provider) async {
    _checkInitialized();

    // If offline and switching to Google Maps, log warning and bail (Req 2.4).
    if (_offlineMode && provider == MapProvider.googleMaps) {
      debugPrint(
        'flutter_maps_package: Device is offline. Cannot switch to Google Maps. '
        'Retaining current provider: ${_activeProvider.name}.',
      );
      return;
    }

    if (!_adapters.containsKey(provider)) {
      debugPrint(
        'flutter_maps_package: No adapter registered for $provider. '
        'Retaining current provider: ${_activeProvider.name}.',
      );
      return;
    }

    _activeProvider = provider;
  }

  // ---------------------------------------------------------------------------
  // Camera
  // ---------------------------------------------------------------------------

  @override
  CameraPosition get cameraPosition {
    _checkInitialized();
    return _cameraPosition;
  }

  @override
  Future<void> moveTo(CameraPosition position) async {
    _checkInitialized();
    _cameraPosition = _scopeGuard.clampCameraPosition(position);
  }

  // ---------------------------------------------------------------------------
  // Cache
  // ---------------------------------------------------------------------------

  @override
  Future<int> clearCache() async {
    _checkInitialized();
    return _tileCache.clear();
  }

  @override
  Future<CacheStats> getCacheStats() async {
    _checkInitialized();
    return _tileCache.stats();
  }

  // ---------------------------------------------------------------------------
  // Offline downloads
  // ---------------------------------------------------------------------------

  @override
  DownloadTask downloadRegion(BoundingBox boundingBox, int minZoom, int maxZoom) {
    _checkInitialized();
    return _offlineRegionManager.downloadRegion(boundingBox, minZoom, maxZoom);
  }

  @override
  DownloadTask downloadTrailRegion(
    Trail trail,
    double bufferMeters,
    int minZoom,
    int maxZoom,
  ) {
    _checkInitialized();

    if (trail.isEmpty) {
      throw ArgumentError('trail must not be empty');
    }
    if (bufferMeters <= 0) {
      throw ArgumentError(
        'bufferMeters must be > 0, but got $bufferMeters.',
      );
    }

    final bbox = _tileEstimator.trailBoundingBox(trail, bufferMeters);
    return _offlineRegionManager.downloadRegion(
      bbox,
      minZoom,
      maxZoom,
      trail: trail,
    );
  }

  @override
  DownloadTask downloadAdminRegion(AdminUnit unit, int minZoom, int maxZoom) {
    _checkInitialized();
    return _offlineRegionManager.downloadAdminRegion(unit, minZoom, maxZoom);
  }

  @override
  Future<List<OfflineRegion>> listOfflineRegions() async {
    _checkInitialized();
    return _offlineRegionManager.listOfflineRegions();
  }

  @override
  Future<List<OfflineRegion>> listTrailRegions() async {
    _checkInitialized();
    return _offlineRegionManager.listTrailRegions();
  }

  @override
  Future<int> deleteOfflineRegion(String regionId) async {
    _checkInitialized();
    return _offlineRegionManager.deleteOfflineRegion(regionId);
  }

  // ---------------------------------------------------------------------------
  // Scoping
  // ---------------------------------------------------------------------------

  @override
  Future<void> setAdminFilter(AdminUnit? unit) async {
    _checkInitialized();
    _scopeGuard.setAdminFilter(unit);
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  void _checkInitialized() {
    if (!_initialized) {
      throw InitializationException(
        'MapControllerImpl has not been initialized. '
        'Call FlutterMapsPackage.initialize() first.',
      );
    }
  }
}
