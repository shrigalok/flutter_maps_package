import '../exceptions/exceptions.dart';
import '../interfaces/map_provider_adapter.dart';
import '../interfaces/places_service.dart';
import '../models/map_provider.dart';
import '../models/place.dart';
import '../scope/scope_guard.dart';

/// Concrete implementation of [PlacesService] that delegates place searches
/// to a [MapProviderAdapter] and enforces geographic scope via [ScopeGuard].
class PlacesServiceImpl implements PlacesService {
  final Map<MapProvider, MapProviderAdapter> _adapters;
  final ScopeGuard _scopeGuard;
  MapProvider? _activeProvider;

  /// Creates a [PlacesServiceImpl] with the given [adapters], [scopeGuard],
  /// and optional [activeProvider].
  PlacesServiceImpl({
    required Map<MapProvider, MapProviderAdapter> adapters,
    required ScopeGuard scopeGuard,
    MapProvider? activeProvider,
  })  : _adapters = adapters,
        _scopeGuard = scopeGuard,
        _activeProvider = activeProvider;

  /// Updates the active provider used when no per-call provider is specified.
  set activeProvider(MapProvider p) => _activeProvider = p;

  /// Returns [Place] objects matching [query], filtered to the active scope.
  ///
  /// Provider resolution order:
  /// 1. [provider] argument (if supplied)
  /// 2. [_activeProvider] (if set)
  /// 3. First available adapter in [_adapters]
  ///
  /// Returns an empty list when the query yields no results or all results
  /// are outside the active bounding box. Never throws for an empty result.
  ///
  /// Throws [MapServiceException] unchanged on provider error.
  @override
  Future<List<Place>> searchPlaces(
    String query, {
    MapProvider? provider,
  }) async {
    final adapter = _resolveAdapter(provider);
    if (adapter == null) {
      return [];
    }

    final results = await adapter.searchPlaces(
      query,
      boundingBox: _scopeGuard.activeBoundingBox,
    );

    return _scopeGuard.filterPlaces(results);
  }

  /// Resolves the [MapProviderAdapter] to use for a request.
  ///
  /// Prefers [provider] → [_activeProvider] → first available adapter.
  /// Returns `null` if [_adapters] is empty.
  MapProviderAdapter? _resolveAdapter(MapProvider? provider) {
    final key = provider ?? _activeProvider;
    if (key != null && _adapters.containsKey(key)) {
      return _adapters[key];
    }
    // Fall back to the first available adapter.
    if (_adapters.isEmpty) return null;
    return _adapters.values.first;
  }
}
