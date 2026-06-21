import '../exceptions/exceptions.dart';
import '../interfaces/map_provider_adapter.dart';
import '../interfaces/routing_service.dart';
import '../models/coordinates.dart';
import '../models/map_provider.dart';
import '../models/route.dart';
import '../scope/scope_guard.dart';

/// Concrete implementation of [RoutingService] that delegates routing and
/// direction requests to the appropriate [MapProviderAdapter].
///
/// Scope enforcement is performed via [ScopeGuard] before any adapter call.
class RoutingServiceImpl implements RoutingService {
  final Map<MapProvider, MapProviderAdapter> _adapters;
  final ScopeGuard _scopeGuard;
  MapProvider? _activeProvider;

  /// Creates a [RoutingServiceImpl] with the given [adapters], [scopeGuard],
  /// and optional [activeProvider].
  RoutingServiceImpl({
    required Map<MapProvider, MapProviderAdapter> adapters,
    required ScopeGuard scopeGuard,
    MapProvider? activeProvider,
  })  : _adapters = adapters,
        _scopeGuard = scopeGuard,
        _activeProvider = activeProvider;

  /// Sets the active map provider used when no per-call provider is specified.
  set activeProvider(MapProvider p) => _activeProvider = p;

  /// Resolves the [MapProviderAdapter] to use for a call.
  ///
  /// Priority:
  /// 1. [provider] if non-null and present in [_adapters].
  /// 2. [_activeProvider] if non-null and present in [_adapters].
  /// 3. The first adapter in [_adapters] (insertion order).
  ///
  /// Throws [StateError] when [_adapters] is empty.
  MapProviderAdapter _resolveAdapter(MapProvider? provider) {
    if (provider != null) {
      final adapter = _adapters[provider];
      if (adapter != null) return adapter;
    }
    if (_activeProvider != null) {
      final adapter = _adapters[_activeProvider];
      if (adapter != null) return adapter;
    }
    if (_adapters.isNotEmpty) {
      return _adapters.values.first;
    }
    throw StateError('No map provider adapters are registered.');
  }

  @override
  Future<Route> getRoute(
    Coordinates origin,
    Coordinates destination, {
    MapProvider? provider,
  }) async {
    _scopeGuard.checkCoordinate(origin);
    _scopeGuard.checkCoordinate(destination);

    final adapter = _resolveAdapter(provider);
    try {
      return await adapter.getRoute(origin, destination);
    } on NoRouteFoundException {
      rethrow;
    } on MapServiceException {
      rethrow;
    }
  }

  @override
  Future<List<DirectionStep>> getDirections(
    Route route, {
    MapProvider? provider,
  }) async {
    final adapter = _resolveAdapter(provider);
    try {
      return await adapter.getDirections(route);
    } on MapServiceException {
      rethrow;
    }
  }
}
