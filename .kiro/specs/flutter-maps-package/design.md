# Design Document: flutter_maps_package

## Overview

`flutter_maps_package` is a Flutter library that presents a single, unified map API backed by two interchangeable tile-and-data providers: Google Maps and OpenStreetMap (OSM). Developers configure the package once at app startup; thereafter they interact with provider-agnostic interfaces (`MapWidget`, `MapController`, `PlacesService`, `RoutingService`, `AdminBoundaryService`) without caring which provider is active.

The package's four design pillars are:

1. **Unified abstraction** — all data types (`Place`, `Route`, `Coordinates`, `AdminUnit`, …) are provider-agnostic; adapters translate provider-specific responses into these canonical models.
2. **Offline-first OSM** — a disk-backed tile cache with LRU eviction and TTL enables fully offline map viewing; region and trail downloads pre-fill the cache before the user goes offline.
3. **Country & admin scoping** — optional geographic restriction gates tile rendering, search, and routing to a country bounding box or an `AdminUnit` bounding box.
4. **Developer customization** — the `MapWidget` exposes theming, marker builders, polyline styles, admin boundary overlays, and a region-selector UI mode.

---

## Architecture

### High-Level Component Diagram

```mermaid
graph TD
    subgraph Flutter App
        A[Developer Code]
    end

    subgraph flutter_maps_package
        B[FlutterMapsPackage<br/>initialize / config]
        C[MapWidget<br/>Flutter Widget Layer]
        D[MapController]
        E[PlacesService]
        F[RoutingService]
        G[AdminBoundaryService]
        H[TileCache]
        I[OfflineRegionManager]

        subgraph Provider Adapters
            J[GoogleMapsAdapter]
            K[OSMAdapter]
        end

        subgraph Scope Layer
            L[ScopeGuard]
        end
    end

    subgraph External Services
        M[Google Maps Platform]
        N[Nominatim / OSRM]
        O[OSM Tile Server]
        P[OSM Boundary Data]
    end

    A --> B
    A --> C
    A --> D
    A --> E
    A --> F
    A --> G

    B --> D
    C --> D
    D --> H
    D --> I
    D --> L

    E --> L
    F --> L

    L --> J
    L --> K

    J --> M
    K --> N
    K --> O

    H --> O
    I --> H
    G --> P
```

### Initialization & Request Flow

```mermaid
sequenceDiagram
    participant App
    participant FMP as FlutterMapsPackage
    participant CFG as PackageConfig
    participant D as MapController
    participant SG as ScopeGuard
    participant A as ProviderAdapter

    App->>FMP: initialize(config)
    FMP->>CFG: validate()
    CFG-->>FMP: ok / InitializationException
    FMP->>D: apply config
    FMP->>SG: set country scope (if any)
    FMP-->>App: initialized

    App->>D: setProvider(OSM)
    D->>SG: notifyProviderChange

    App->>PlacesService: searchPlaces("Kathmandu", OSM)
    PlacesService->>SG: checkScope(query)
    SG->>A: OSMAdapter.searchPlaces(...)
    A-->>PlacesService: List<Place>
    PlacesService-->>App: List<Place>
```

---

## Package Structure and Directory Layout

```
flutter_maps_package/
├── lib/
│   ├── flutter_maps_package.dart          # Public barrel export
│   ├── src/
│   │   ├── config/
│   │   │   ├── package_config.dart        # PackageConfig, CountryScope
│   │   │   └── map_widget_theme.dart      # MapWidgetTheme, AdminBoundaryStyle, RoutePolylineStyle
│   │   ├── models/
│   │   │   ├── coordinates.dart           # Coordinates
│   │   │   ├── bounding_box.dart          # BoundingBox
│   │   │   ├── place.dart                 # Place
│   │   │   ├── route.dart                 # Route, RouteSegment, DirectionStep
│   │   │   ├── camera_position.dart       # CameraPosition
│   │   │   ├── offline_region.dart        # OfflineRegion, Trail
│   │   │   ├── download_task.dart         # DownloadTask, DownloadProgress, DownloadEvent
│   │   │   └── admin_unit.dart            # AdminUnit, AdminLevel
│   │   ├── interfaces/
│   │   │   ├── map_provider_adapter.dart  # Abstract MapProviderAdapter
│   │   │   ├── map_controller.dart        # Abstract MapController
│   │   │   ├── places_service.dart        # Abstract PlacesService
│   │   │   ├── routing_service.dart       # Abstract RoutingService
│   │   │   └── admin_boundary_service.dart# Abstract AdminBoundaryService
│   │   ├── adapters/
│   │   │   ├── google_maps_adapter.dart   # GoogleMapsAdapter
│   │   │   └── osm_adapter.dart           # OSMAdapter
│   │   ├── services/
│   │   │   ├── places_service_impl.dart
│   │   │   ├── routing_service_impl.dart
│   │   │   └── admin_boundary_service_impl.dart
│   │   ├── cache/
│   │   │   ├── tile_cache.dart            # TileCache (LRU + TTL)
│   │   │   ├── tile_cache_entry.dart      # TileCacheEntry
│   │   │   └── lru_map.dart              # Generic LRU map data structure
│   │   ├── offline/
│   │   │   ├── offline_region_manager.dart
│   │   │   ├── download_task_impl.dart
│   │   │   └── tile_estimator.dart        # Tile count / size estimation
│   │   ├── scope/
│   │   │   ├── scope_guard.dart           # ScopeGuard — coordinate containment checks
│   │   │   └── country_bounding_box_provider.dart
│   │   ├── widgets/
│   │   │   ├── map_widget.dart            # MapWidget (StatefulWidget)
│   │   │   ├── region_selector_overlay.dart
│   │   │   ├── admin_boundary_overlay.dart
│   │   │   ├── trail_polyline_overlay.dart
│   │   │   └── default_controls.dart
│   │   ├── controller/
│   │   │   └── map_controller_impl.dart
│   │   └── exceptions/
│   │       └── exceptions.dart            # All exception classes
├── test/
│   ├── unit/
│   │   ├── models/
│   │   ├── cache/
│   │   ├── scope/
│   │   └── services/
│   ├── property/
│   │   ├── models_property_test.dart
│   │   ├── cache_property_test.dart
│   │   ├── scope_property_test.dart
│   │   └── validation_property_test.dart
│   └── integration/
│       ├── google_maps_integration_test.dart
│       └── osm_integration_test.dart
├── example/
│   └── lib/
│       └── main.dart
├── README.md
├── CHANGELOG.md
└── pubspec.yaml
```

---

## Core Abstractions and Interfaces

### `MapProviderAdapter`

The central abstraction that each backend implements. All I/O goes through this interface; the rest of the package is provider-agnostic.

```dart
/// Core adapter interface every map provider must implement.
abstract class MapProviderAdapter {
  MapProvider get provider;

  /// Fetch raw tile bytes for the given [x], [y], [zoom].
  Future<Uint8List> fetchTile(int x, int y, int zoom);

  /// Search for places matching [query], optionally scoped to [boundingBox].
  Future<List<Place>> searchPlaces(String query, {BoundingBox? boundingBox});

  /// Compute a route between [origin] and [destination].
  Future<Route> getRoute(Coordinates origin, Coordinates destination);

  /// Expand [route] into turn-by-turn direction steps.
  Future<List<DirectionStep>> getDirections(Route route);
}
```

### `MapController`

```dart
abstract class MapController {
  // Provider management
  MapProvider get activeProvider;
  Future<void> setProvider(MapProvider provider);

  // Camera
  CameraPosition get cameraPosition;
  Future<void> moveTo(CameraPosition position);

  // Cache
  Future<int> clearCache();
  Future<CacheStats> getCacheStats();

  // Offline
  DownloadTask downloadRegion(
      BoundingBox boundingBox, int minZoom, int maxZoom);
  DownloadTask downloadTrailRegion(
      Trail trail, double bufferMeters, int minZoom, int maxZoom);
  DownloadTask downloadAdminRegion(
      AdminUnit unit, int minZoom, int maxZoom);
  Future<List<OfflineRegion>> listOfflineRegions();
  Future<List<OfflineRegion>> listTrailRegions();
  Future<int> deleteOfflineRegion(String regionId);

  // Scoping
  Future<void> setAdminFilter(AdminUnit? unit);
}
```

### `PlacesService`

```dart
abstract class PlacesService {
  /// Returns matching [Place] objects or an empty list if none found.
  /// Throws [MapServiceException] on provider error.
  /// Throws [ScopeViolationException] when scope is configured and the
  /// query would produce results outside the active bounding box.
  Future<List<Place>> searchPlaces(String query, {MapProvider? provider});
}
```

### `RoutingService`

```dart
abstract class RoutingService {
  /// Throws [NoRouteFoundException] when no route exists.
  /// Throws [ScopeViolationException] when a coordinate is out of scope.
  /// Throws [MapServiceException] on provider error or timeout.
  Future<Route> getRoute(Coordinates origin, Coordinates destination,
      {MapProvider? provider});

  /// Throws [MapServiceException] on provider error or timeout.
  Future<List<DirectionStep>> getDirections(Route route,
      {MapProvider? provider});
}
```

### `AdminBoundaryService`

```dart
abstract class AdminBoundaryService {
  /// Returns [AdminUnit] list for [countryCode] + [level].
  /// Returns empty list if country or level has no data.
  Future<List<AdminUnit>> getAdminUnits(
      String countryCode, AdminLevel level);
}
```

### `TileCache`

```dart
abstract class TileCache {
  Future<Uint8List?> get(TileKey key);
  Future<void> put(TileKey key, Uint8List bytes);
  Future<int> evictLru(int bytesNeeded);
  Future<int> clear();
  Future<CacheStats> stats();
}
```

---

## Data Models

### `Coordinates`

```dart
class Coordinates {
  final double latitude;   // [-90, 90]
  final double longitude;  // [-180, 180]

  const Coordinates(this.latitude, this.longitude);

  Map<String, dynamic> toJson();
  factory Coordinates.fromJson(Map<String, dynamic> json);

  @override bool operator ==(Object other);
  @override int get hashCode;
}
```

### `BoundingBox`

```dart
class BoundingBox {
  final Coordinates southwest;
  final Coordinates northeast;

  bool contains(Coordinates point);
  BoundingBox expand(double meters); // used for trail buffering
  bool isValid(); // sw.lat <= ne.lat && sw.lng <= ne.lng

  Map<String, dynamic> toJson();
  factory BoundingBox.fromJson(Map<String, dynamic> json);
}
```

### `Place`

```dart
class Place {
  final String id;          // never null; empty string if unavailable
  final String name;        // never null
  final String address;     // never null
  final Coordinates coordinates;
  final MapProvider provider;

  Map<String, dynamic> toJson();
  factory Place.fromJson(Map<String, dynamic> json);

  @override bool operator ==(Object other);
}
```

### `Route` and `RouteSegment`

```dart
class Route {
  final String id;
  final List<RouteSegment> segments;
  final double totalDistanceMeters;   // 0 if unavailable
  final double totalDurationSeconds;  // 0 if unavailable
  final MapProvider provider;

  Map<String, dynamic> toJson();
  factory Route.fromJson(Map<String, dynamic> json);
}

class RouteSegment {
  final List<Coordinates> path;
  final double distanceMeters;
  final double durationSeconds;

  Map<String, dynamic> toJson();
  factory RouteSegment.fromJson(Map<String, dynamic> json);
}
```

### `DirectionStep`

```dart
class DirectionStep {
  final String instruction;
  final double distanceMeters;
  final double durationSeconds;

  Map<String, dynamic> toJson();
  factory DirectionStep.fromJson(Map<String, dynamic> json);
}
```

### `CameraPosition`

```dart
class CameraPosition {
  final Coordinates center;
  final double zoom;        // [0, 22]
  final double bearing;     // [0, 360)
  final double tilt;        // [0, 90]

  Map<String, dynamic> toJson();
  factory CameraPosition.fromJson(Map<String, dynamic> json);
}
```

### `OfflineRegion`

```dart
class OfflineRegion {
  final String id;
  final BoundingBox boundingBox;
  final int minZoom;
  final int maxZoom;
  final int totalSizeBytes;
  final DateTime downloadTimestamp;  // UTC
  final Trail? trail;                // null for non-trail regions
  final String? trailName;

  Map<String, dynamic> toJson();
  factory OfflineRegion.fromJson(Map<String, dynamic> json);
}
```

### `Trail`

```dart
/// A non-empty, ordered list of coordinates representing a path.
typedef Trail = List<Coordinates>;
```

### `AdminUnit` and `AdminLevel`

```dart
enum AdminLevel { province, district, municipality, localArea }

class AdminUnit {
  final String id;
  final String name;
  final AdminLevel level;
  final String parentId;   // empty string if no parent
  final BoundingBox boundingBox;

  Map<String, dynamic> toJson();
  factory AdminUnit.fromJson(Map<String, dynamic> json);
}
```

### Download types

```dart
class DownloadProgress {
  final int downloadedTiles;
  final int totalTiles;
  final int percentage; // [0, 100]
}

sealed class DownloadEvent {}
class DownloadComplete extends DownloadEvent {
  final OfflineRegion region;
}
class DownloadError extends DownloadEvent {
  final String message;
}

class DownloadTask {
  final String id;
  Stream<DownloadEvent> get events;
  Future<void> cancel();
}
```

### `CacheStats`

```dart
class CacheStats {
  final int sizeBytes;
  final int tileCount;
  final String oldestTileTimestamp; // UTC ISO 8601
}
```

### Widget configuration types

```dart
class MapWidgetTheme {
  final Color? controlButtonColor;
  final double? controlButtonSize;
  final double? mapBorderRadius;
  final TextStyle? attributionTextStyle;
}

class RoutePolylineStyle {
  final Color strokeColor;
  final double strokeWidth;   // [0.5, 20.0] logical pixels
  final List<double>? dashPattern;
}

class AdminBoundaryStyle {
  final Color strokeColor;
  final double strokeWidth;  // [0.5, 10.0] logical pixels
  final Color fillColor;
  final double fillOpacity;  // [0.0, 1.0]
}
```

### `PackageConfig`

```dart
class PackageConfig {
  final String? googleMapsApiKey;
  final MapProvider defaultProvider;
  final Duration cacheTtl;              // [1s, 365d]
  final int cacheMaxSizeBytes;          // [1, 10_737_418_240]
  final CountryScope? scopeCountry;

  PackageConfig({...});
  void validate(); // throws InitializationException on invalid state
}

class CountryScope {
  final String countryCode;             // ISO 3166-1 alpha-2, validated
  final List<AdminLevel>? adminLevels;
}
```

---

## Provider Adapter Pattern

### Design Rationale

The adapter pattern isolates every provider-specific detail (HTTP endpoints, JSON shapes, error codes) behind `MapProviderAdapter`. The rest of the package only depends on the abstract interface.

```mermaid
classDiagram
    class MapProviderAdapter {
        <<abstract>>
        +MapProvider provider
        +fetchTile(x, y, zoom) Future~Uint8List~
        +searchPlaces(query, boundingBox) Future~List~Place~~
        +getRoute(origin, destination) Future~Route~
        +getDirections(route) Future~List~DirectionStep~~
    }

    class GoogleMapsAdapter {
        -String _apiKey
        -HttpClient _http
        +fetchTile(x, y, zoom) Future~Uint8List~
        +searchPlaces(...) Future~List~Place~~
        +getRoute(...) Future~Route~
        +getDirections(...) Future~List~DirectionStep~~
    }

    class OSMAdapter {
        -HttpClient _http
        -String _nominatimBase
        -String _osrmBase
        -String _tileBase
        +fetchTile(x, y, zoom) Future~Uint8List~
        +searchPlaces(...) Future~List~Place~~
        +getRoute(...) Future~Route~
        +getDirections(...) Future~List~DirectionStep~~
    }

    MapProviderAdapter <|-- GoogleMapsAdapter
    MapProviderAdapter <|-- OSMAdapter
```

### Adapter Selection

`MapController` holds both adapters and a reference to the active one:

```dart
class MapControllerImpl implements MapController {
  final Map<MapProvider, MapProviderAdapter> _adapters;
  MapProviderAdapter _active;

  @override
  Future<void> setProvider(MapProvider p) async {
    if (_offlineMode && p == MapProvider.googleMaps) {
      _logger.warning('GoogleMaps unavailable offline; retaining OSM');
      return;
    }
    _active = _adapters[p]!;
    _rebuildWidget();
  }
}
```

### Google Maps Adapter Endpoints

| Operation | Endpoint |
|-----------|----------|
| Tiles | `https://maps.googleapis.com/maps/api/staticmap` (tile XYZ via `google_maps_flutter`) |
| Places | `https://maps.googleapis.com/maps/api/place/textsearch/json` |
| Routing | `https://maps.googleapis.com/maps/api/directions/json` |

### OSM Adapter Endpoints

| Operation | Endpoint |
|-----------|----------|
| Tiles | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` |
| Places | `https://nominatim.openstreetmap.org/search` |
| Routing | `http://router.project-osrm.org/route/v1/driving/...` |
| Boundaries | Overpass API (`https://overpass-api.de/api/interpreter`) |

### Response Mapping

Each adapter contains a private `_mapper` that converts provider JSON to canonical models. The mapper functions are pure (no side-effects), making them ideal for property-based testing.

```dart
// OSMAdapter internal
Place _mapNominatimResult(Map<String, dynamic> json) => Place(
  id: json['place_id']?.toString() ?? '',
  name: json['display_name'] as String? ?? '',
  address: _extractAddress(json),
  coordinates: Coordinates(
    double.parse(json['lat'] as String),
    double.parse(json['lon'] as String),
  ),
  provider: MapProvider.osm,
);
```

---

## Offline Tile Caching Strategy

### Storage Architecture

```
Device Storage
└── flutter_maps_package/
    ├── tiles/
    │   └── {z}/{x}/{y}.png.lz4      # LZ4-compressed tile bytes
    ├── tile_index.db                 # SQLite: tile metadata, LRU timestamps
    └── offline_regions.db           # SQLite: OfflineRegion manifests
```

Tiles are stored as individual files keyed by `{z}/{x}/{y}`. A SQLite index tracks:
- `tile_key` (z/x/y as text)
- `size_bytes`
- `fetched_at` (UTC epoch ms)
- `last_accessed_at` (UTC epoch ms)
- `provider` (osm only; Google tiles must not be cached per ToS)

### LRU Eviction Algorithm

```mermaid
flowchart TD
    A[Request tile z/x/y] --> B{In cache?}
    B -- Yes --> C{Age <= CacheTTL?}
    C -- Yes --> D[Serve from cache\nUpdate last_accessed_at]
    C -- No --> E[Fetch from network]
    E -- Success --> F[Store tile]
    E -- Failure --> G[Serve stale tile\nInvoke CacheStaleCallback]
    B -- No --> H[Fetch from network]
    H --> I{Cache size + new tile > CacheMaxSize?}
    I -- Yes --> J[Evict LRU tiles until space freed]
    J --> F
    I -- No --> F
```

**Eviction implementation:**

```dart
Future<void> _evictIfNeeded(int incomingBytes) async {
  while (_stats.sizeBytes + incomingBytes > _config.cacheMaxSizeBytes) {
    final lruKey = await _index.queryLruTile();
    if (lruKey == null) break; // safety: nothing left to evict
    final size = await _index.sizeOf(lruKey);
    await _tileStore.delete(lruKey);
    await _index.remove(lruKey);
    _stats = _stats.copyWith(
      sizeBytes: _stats.sizeBytes - size,
      tileCount: _stats.tileCount - 1,
    );
  }
}
```

### TTL Handling

- Minimum TTL: 60 seconds (enforced even if config says lower, to avoid hammering tile servers)
- Maximum TTL: 2,592,000 seconds (30 days)
- TTL is checked by comparing `now - fetched_at` against the configured value
- Stale tiles are served immediately while a background refresh is attempted

### Cache Invariants

1. `sizeBytes` always equals the sum of all stored tile sizes.
2. `tileCount` always equals the number of rows in `tile_index`.
3. `sizeBytes <= cacheMaxSizeBytes` after every write operation.
4. After `clearCache()`, both `sizeBytes == 0` and `tileCount == 0`.
5. `oldestTileTimestamp` always reflects the smallest `fetched_at` value in the index.

---

## Offline Region and Trail Download Pipeline

### Download Flow

```mermaid
sequenceDiagram
    participant App
    participant MC as MapController
    participant Est as TileEstimator
    participant DT as DownloadTask
    participant TC as TileCache
    participant ORM as OfflineRegionManager

    App->>MC: downloadRegion(bbox, minZoom, maxZoom)
    MC->>Est: estimateTileCount(bbox, minZoom, maxZoom)
    Est-->>MC: count, estimatedBytes
    MC->>TC: check available space
    alt estimatedBytes > available
        MC-->>DT: emit DownloadError(size exceeded)
    else space available
        MC-->>App: DownloadTask
        loop for each tile
            DT->>TC: fetchAndStore(x, y, z)
            DT-->>App: emit DownloadProgress
        end
        DT->>ORM: persistRegion(metadata)
        alt persist succeeds
            DT-->>App: emit DownloadComplete
        else persist fails (retry up to 3x)
            DT-->>App: emit DownloadError
        end
    end
```

### Tile Count Estimation

The number of tiles for a zoom level `z` over a bounding box is calculated using the Mercator projection formula:

```dart
int tilesForZoom(BoundingBox bbox, int zoom) {
  final minX = lngToTileX(bbox.southwest.longitude, zoom);
  final maxX = lngToTileX(bbox.northeast.longitude, zoom);
  final minY = latToTileY(bbox.northeast.latitude, zoom);
  final maxY = latToTileY(bbox.southwest.latitude, zoom);
  return (maxX - minX + 1) * (maxY - minY + 1);
}

int totalTiles(BoundingBox bbox, int minZoom, int maxZoom) =>
    List.generate(maxZoom - minZoom + 1, (i) => minZoom + i)
        .fold(0, (sum, z) => sum + tilesForZoom(bbox, z));
```

Estimated size = `totalTiles * averageTileSizeBytes` (default average: 15 KB).

### Trail Bounding Box Computation

```dart
BoundingBox trailBoundingBox(Trail trail, double bufferMeters) {
  assert(trail.isNotEmpty);
  final minLat = trail.map((c) => c.latitude).reduce(min);
  final maxLat = trail.map((c) => c.latitude).reduce(max);
  final minLng = trail.map((c) => c.longitude).reduce(min);
  final maxLng = trail.map((c) => c.longitude).reduce(max);

  // Convert buffer from meters to degrees (approximate)
  final latDelta = bufferMeters / 111_320.0;
  final lngDelta = bufferMeters / (111_320.0 * cos(minLat * pi / 180));

  return BoundingBox(
    southwest: Coordinates(minLat - latDelta, minLng - lngDelta),
    northeast: Coordinates(maxLat + latDelta, maxLng + lngDelta),
  );
}
```

**Invariant:** For any trail coordinate `c` and `bufferMeters > 0`, `trailBoundingBox(trail, bufferMeters).contains(c)` is always `true`.

### Download Task Lifecycle

```
PENDING → RUNNING → COMPLETED
                 ↘ FAILED
                 ↘ CANCELLED
```

Tasks can be cancelled mid-flight; already-downloaded tiles are retained in the cache.

---

## Country / Administrative Boundary Scoping Design

### ScopeGuard

`ScopeGuard` is a stateful singleton within the package that holds the current geographic restriction:

```dart
class ScopeGuard {
  BoundingBox? _activeBoundingBox;

  void setCountryScope(CountryScope scope) {
    _activeBoundingBox = CountryBoundingBoxProvider.forCode(scope.countryCode);
  }

  void setAdminFilter(AdminUnit? unit) {
    if (unit != null) {
      _activeBoundingBox = unit.boundingBox;
    } else {
      // revert to country scope or null
      _activeBoundingBox = _countryScopeBoundingBox;
    }
  }

  void checkCoordinate(Coordinates c) {
    if (_activeBoundingBox != null && !_activeBoundingBox!.contains(c)) {
      throw ScopeViolationException(
          'Coordinate $c is outside the active scope $_activeBoundingBox');
    }
  }

  List<Place> filterPlaces(List<Place> places) =>
      _activeBoundingBox == null
          ? places
          : places.where((p) => _activeBoundingBox!.contains(p.coordinates)).toList();
}
```

### Country Bounding Box Provider

Country bounding boxes are sourced from a bundled JSON asset (`assets/country_bboxes.json`) — a lightweight lookup table (< 50 KB) of ISO 3166-1 alpha-2 codes to bounding box coordinates. This avoids network dependency at startup.

### Admin Boundary Data Flow

```mermaid
flowchart LR
    A[getAdminUnits\ncountryCode, level] --> B[AdminBoundaryServiceImpl]
    B --> C{Cache hit?}
    C -- Yes --> D[Return cached AdminUnit list]
    C -- No --> E[Query Overpass API]
    E --> F[Parse OSM relations]
    F --> G[Map to AdminUnit]
    G --> H[Store in memory cache]
    H --> D
```

Admin boundary data is fetched from the OSM Overpass API and cached in memory for the session. The `AdminLevel` enum maps to OSM `admin_level` tags:

| AdminLevel | OSM admin_level | Example (Nepal) |
|-----------|----------------|-----------------|
| province | 4 | Bagmati Province |
| district | 6 | Kathmandu District |
| municipality | 7 | Kathmandu Metropolitan |
| localArea | 8 | Ward-level unit |

### Scope Application Matrix

| Operation | No Scope | Country Scope | Admin Filter |
|-----------|----------|---------------|--------------|
| Tile rendering | Unrestricted | Clamped to country BBox | Clamped to unit BBox |
| Place search | Unrestricted | Results filtered by country BBox | Results filtered by unit BBox |
| Routing | Unrestricted | Out-of-scope coords → ScopeViolationException | Out-of-scope coords → ScopeViolationException |
| Camera pan | Unrestricted | Clamped to country BBox | Clamped to unit BBox |

---

## Widget Layer Design

### `MapWidget` Architecture

```mermaid
classDiagram
    class MapWidget {
        +MapWidgetTheme? theme
        +Widget Function(BuildContext, Place)? markerBuilder
        +RoutePolylineStyle? routePolylineStyle
        +AdminBoundaryStyle? adminBoundaryStyle
        +List~AdminUnit~? adminUnits
        +Trail? trail
        +bool showZoomControls
        +bool showCompassButton
        +bool showLocationButton
        +void Function(Coordinates)? onMapTap
        +void Function(CameraPosition)? onCameraMove
        +bool regionSelectorMode
        +void Function(BoundingBox)? onRegionSelected
    }

    class _MapWidgetState {
        -MapController _controller
        -bool _regionSelectorActive
        -BoundingBox? _pendingRegion
        +build(context) Widget
        -_buildProviderMap() Widget
        -_buildOverlays() List~Widget~
        -_buildControls() Widget
    }

    class RegionSelectorOverlay {
        +BoundingBox initialBoundingBox
        +void Function(BoundingBox) onConfirm
        +void Function() onCancel
    }

    class AdminBoundaryOverlay {
        +List~AdminUnit~ units
        +AdminBoundaryStyle style
    }

    class TrailPolylineOverlay {
        +Trail trail
        +RoutePolylineStyle style
    }

    MapWidget --> _MapWidgetState
    _MapWidgetState --> RegionSelectorOverlay
    _MapWidgetState --> AdminBoundaryOverlay
    _MapWidgetState --> TrailPolylineOverlay
```

### Widget Build Strategy

The widget wraps either `google_maps_flutter` (GoogleMaps provider) or `flutter_map` (OSM provider) in a unified shell:

```dart
Widget _buildProviderMap() {
  return switch (_controller.activeProvider) {
    MapProvider.googleMaps => _GoogleMapShell(controller: _controller, theme: widget.theme),
    MapProvider.osm        => _OSMMapShell(controller: _controller, theme: widget.theme),
  };
}
```

Both shells implement `_MapShell`, which exposes uniform camera, tile-layer, and gesture callbacks.

### Region Selector Mode

When `regionSelectorMode == true`:
1. The map is overlaid with a semi-transparent drag handle overlay (`RegionSelectorOverlay`).
2. The overlay renders a draggable BoundingBox rectangle.
3. Corner drag handles resize the box; the entire box can be panned.
4. A "Confirm" button invokes `onRegionSelected(boundingBox)`.

### Admin Boundary Overlays

Each `AdminUnit` is rendered as a polygon using:
- `flutter_map`'s `PolygonLayer` for OSM provider
- Custom `CustomPainter` overlay for Google Maps provider

Polygons are non-interactive (no tap handling) per spec requirement 11.13.

### Marker Builder Pattern

```dart
Widget _buildMarker(BuildContext context, Place place) {
  try {
    final custom = widget.markerBuilder?.call(context, place);
    if (custom != null) return custom;
  } catch (e) {
    _logger.warning('markerBuilder threw: $e');
  }
  return _DefaultMarker(place: place);
}
```

---

## Error Handling and Exception Hierarchy

```mermaid
classDiagram
    class FlutterMapsException {
        <<abstract>>
        +String message
    }

    class InitializationException {
        +String message
    }

    class MapServiceException {
        +int statusCode
        +String message
        +MapProvider provider
    }

    class NoRouteFoundException {
        +Coordinates origin
        +Coordinates destination
        +String message
    }

    class ScopeViolationException {
        +Coordinates violatingCoordinate
        +BoundingBox activeBoundingBox
        +String message
    }

    FlutterMapsException <|-- InitializationException
    FlutterMapsException <|-- MapServiceException
    FlutterMapsException <|-- NoRouteFoundException
    FlutterMapsException <|-- ScopeViolationException
```

All package exceptions extend `FlutterMapsException` (itself extending `Exception`). `ArgumentError` from the Dart SDK is used for invalid input parameters (not extending `FlutterMapsException`).

### Exception Conditions Summary

| Exception | When Thrown |
|-----------|-------------|
| `InitializationException` | Missing API key, invalid config values, double-init, use before init |
| `MapServiceException` | HTTP errors, network failures, timeouts (status 0) |
| `NoRouteFoundException` | Provider returns no viable route |
| `ScopeViolationException` | Coordinate outside country/admin bounding box |
| `ArgumentError` (SDK) | Invalid zoom range, negative bufferMeters, empty trail, unknown regionId |

### Timeout Strategy

All outbound HTTP calls use a 30-second deadline. The Dart `http` package's timeout is wrapped:

```dart
Future<Response> _request(Uri uri) async {
  try {
    return await _http.get(uri).timeout(const Duration(seconds: 30));
  } on TimeoutException {
    throw MapServiceException(statusCode: 0, message: 'Request timed out');
  } on SocketException catch (e) {
    throw MapServiceException(statusCode: 0, message: e.message);
  }
}
```

---

## Initialization and Configuration Flow

```mermaid
flowchart TD
    A[App calls FlutterMapsPackage.initialize\nconfig: PackageConfig] --> B{Already initialized?}
    B -- Yes --> C[throw InitializationException\nalready initialized]
    B -- No --> D[config.validate]
    D -- fails --> E[throw InitializationException\nidentifying invalid field]
    D -- ok --> F{provider == GoogleMaps\nAND apiKey empty?}
    F -- Yes --> G[throw InitializationException\nAPI key required]
    F -- No --> H[Build GoogleMapsAdapter if apiKey present]
    H --> I[Build OSMAdapter]
    I --> J[Initialize TileCache\nwith cacheMaxSize + cacheTTL]
    J --> K[Initialize OfflineRegionManager]
    K --> L{scopeCountry set?}
    L -- Yes --> M[Validate country code format\nLoad country BoundingBox]
    M -- invalid --> N[throw InitializationException]
    M -- valid --> O[ScopeGuard.setCountryScope]
    L -- No --> P[ScopeGuard cleared]
    O --> Q[Set initialized = true]
    P --> Q
    Q --> R[Return to caller]
```

### Singleton Management

`FlutterMapsPackage` is a static singleton; `initialize()` sets a private `_instance` field. All services are created eagerly during initialization and held for the app's lifetime.

```dart
class FlutterMapsPackage {
  static FlutterMapsPackage? _instance;

  static Future<void> initialize({required PackageConfig config}) async {
    if (_instance != null) throw InitializationException('Already initialized');
    config.validate();
    _instance = await FlutterMapsPackage._create(config);
  }

  static MapController get controller => _instance!._controller;
  static PlacesService get places    => _instance!._places;
  static RoutingService get routing  => _instance!._routing;
  static AdminBoundaryService get adminBoundaries => _instance!._admin;
}
```

For testing, a `FlutterMapsPackage.reset()` method (package-private / `@visibleForTesting`) tears down the singleton.

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Property-based testing is well-suited to this package because it has many pure data-transformation functions (JSON serialization, coordinate validation, bounding-box computation, cache size accounting, config validation) whose correctness must hold for all valid inputs, not just a handful of examples.

The package uses the [`dart_test`](https://pub.dev/packages/test) test framework with [`rapid_check`](https://pub.dev/packages/rapid_check) (a Dart property-based testing library modeled after Haskell's QuickCheck) for property tests.

---

### Property 1: Place JSON Round-Trip

*For any* valid `Place` object, serializing it to JSON and deserializing the result must produce a `Place` equal to the original, with `double` fields equal within a tolerance of 1×10⁻⁹.

**Validates: Requirements 9.4**

---

### Property 2: Route JSON Round-Trip

*For any* valid `Route` object (including nested `RouteSegment` and `DirectionStep` lists), serializing it to JSON and deserializing the result must produce a `Route` equal to the original, with `double` fields equal within a tolerance of 1×10⁻⁹.

**Validates: Requirements 9.5**

---

### Property 3: Coordinates Validity Invariant

*For any* `Coordinates` instance returned or accepted by the package, `latitude` must be in `[−90, 90]` and `longitude` must be in `[−180, 180]`. The `Coordinates` constructor must throw an `ArgumentError` for any values outside these ranges.

**Validates: Requirements 9.3**

---

### Property 4: Cache Size Invariant After Insertion

*For any* sequence of tile insertions into a `TileCache` configured with a given `cacheMaxSizeBytes`, after every insertion the reported `CacheStats.sizeBytes` must be less than or equal to `cacheMaxSizeBytes`.

**Validates: Requirements 5.4, 5.7**

---

### Property 5: Cache Clear Returns Freed Bytes

*For any* non-empty `TileCache` state, calling `clearCache()` must return a value equal to the `sizeBytes` reported by `getCacheStats()` before the clear, and after the clear `getCacheStats().sizeBytes` must equal 0 and `getCacheStats().tileCount` must equal 0.

**Validates: Requirements 5.5**

---

### Property 6: Cache Stats Timestamp Format

*For any* `TileCache` state that contains at least one tile, `getCacheStats().oldestTileTimestamp` must be parseable as a valid UTC ISO 8601 datetime string.

**Validates: Requirements 5.6**

---

### Property 7: Trail BoundingBox Contains All Trail Points

*For any* non-empty `Trail` and any `bufferMeters > 0`, the `BoundingBox` computed by `trailBoundingBox(trail, bufferMeters)` must satisfy `contains(c)` for every coordinate `c` in the trail.

**Validates: Requirements 7.2**

---

### Property 8: PackageConfig Validation Accepts Valid Ranges

*For any* `cacheMaxSizeBytes` in `[1, 10_737_418_240]` and any `cacheTtl` in `[1 second, 365 days]`, `PackageConfig.validate()` must not throw an exception.

**Validates: Requirements 1.6**

---

### Property 9: PackageConfig Validation Rejects Out-of-Range Values

*For any* `cacheMaxSizeBytes` outside `[1, 10_737_418_240]` or any `cacheTtl` outside `[1 second, 365 days]`, `PackageConfig.validate()` must throw an `InitializationException` whose message identifies the out-of-range field.

**Validates: Requirements 1.7**

---

### Property 10: GoogleMaps Provider Requires API Key

*For any* `PackageConfig` where `defaultProvider == MapProvider.googleMaps` and `googleMapsApiKey` is null or empty, calling `FlutterMapsPackage.initialize` must throw an `InitializationException`.

**Validates: Requirements 1.3**

---

### Property 11: DownloadProgress Percentage Is Always In [0, 100]

*For any* valid `downloadRegion` invocation, every `DownloadProgress` event emitted on the `DownloadTask` stream must have a `percentage` value in the closed interval `[0, 100]`.

**Validates: Requirements 6.2**

---

### Property 12: Zoom Parameter Validation

*For any* zoom pair `(minZoom, maxZoom)` where either value is outside `[0, 22]` or `minZoom > maxZoom`, calling `downloadRegion`, `downloadTrailRegion`, or `downloadAdminRegion` must throw an `ArgumentError` identifying the invalid parameter.

**Validates: Requirements 6.1, 7.8, 11.14**

---

### Property 13: ScopeGuard Excludes Out-of-Scope Places

*For any* country scope and any `List<Place>` where some places have coordinates outside the country bounding box, `ScopeGuard.filterPlaces` must return a list containing only places whose coordinates are inside the bounding box.

**Validates: Requirements 11.3, 11.4**

---

### Property 14: ScopeViolationException for Out-of-Scope Routing Coordinates

*For any* configured `CountryScope`, any `Coordinates` value that lies strictly outside the country's axis-aligned bounding box must cause `RoutingService.getRoute` to throw a `ScopeViolationException`.

**Validates: Requirements 11.5**

---

### Property 15: Country Code Validation Accepts Only ISO 3166-1 Alpha-2 Format

*For any* string that is exactly two uppercase ASCII letters (e.g., `"NP"`, `"US"`), `PackageConfig` construction with that `CountryScope` must not throw. *For any* string that is not exactly two uppercase ASCII letters, construction must throw an `InitializationException` identifying the invalid country code.

**Validates: Requirements 11.2**

---

### Property 16: Place No-Null String Fields Invariant

*For any* `Place` object returned by `PlacesService.searchPlaces` (mocked adapter), none of the fields `id`, `name`, or `address` may be `null`; each must be either a non-null string (possibly empty).

**Validates: Requirements 9.1**

---

### Property 17: Route No-Null Numeric Fields Invariant

*For any* `Route` object returned by `RoutingService.getRoute` (mocked adapter), neither `totalDistanceMeters` nor `totalDurationSeconds` may be `null`; each must be a non-null `double` (zero if unavailable).

**Validates: Requirements 9.2**

---

### Property 18: bufferMeters Validation

*For any* `bufferMeters <= 0`, calling `downloadTrailRegion` must throw an `ArgumentError` with a message indicating that `bufferMeters` must be positive.

**Validates: Requirements 7.6**

---

### Property 19: HTTP Error Code Preserved in MapServiceException

*For any* HTTP error response with status code `s` (where `s` is in `[400, 599]`) from a provider, the resulting `MapServiceException.statusCode` must equal `s`.

**Validates: Requirements 3.5, 4.5**

---

## Error Handling

### Retry Policy

Retry behavior is applied selectively:

| Scenario | Retries | Backoff |
|----------|---------|---------|
| `DownloadComplete` / metadata persist failure | 3 | 1 second fixed |
| HTTP 5xx from provider | 0 (caller decides) | N/A |
| Tile cache write failure | 1 | 500 ms |

### Offline Detection

The package uses `connectivity_plus` to monitor network state. When the connection drops:
1. `ScopeGuard` prevents any network tile requests.
2. `MapController._offlineMode` is set to `true`.
3. Any pending `setProvider(GoogleMaps)` call is rejected with a warning log.

### Error Propagation

```
ProviderAdapter HTTP error
    → MapServiceException (with statusCode + message)
        → PlacesService / RoutingService re-throws
            → Developer code handles

ProviderAdapter timeout (30s)
    → MapServiceException (statusCode=0, "Request timed out")

DownloadTask network failure mid-download
    → DownloadError event emitted
    → Already-downloaded tiles retained
    → OfflineRegion NOT persisted
```

---

## Testing Strategy

### Overview

The testing strategy follows a dual-layer approach:

1. **Property-based tests** — validate universal correctness properties (see Correctness Properties section) using `rapid_check`. Each property test runs a minimum of **100 iterations**. Tests are annotated with the property number and requirement reference.
2. **Unit tests** — cover specific examples, edge cases, and error conditions not suited to property testing.
3. **Integration tests** — validate adapter wiring against mocked HTTP servers (no real network calls in CI).

### Property Test Tag Format

```dart
// Feature: flutter-maps-package, Property 1: Place JSON round-trip
test('Place serialization round-trip', () {
  forAll(arbitraryPlace, (place) {
    final decoded = Place.fromJson(place.toJson());
    expect(decoded, equalsWithTolerance(place, 1e-9));
  });
});
```

### Arbitrary Generators (rapid_check)

Custom generators needed:

| Generator | Produces |
|-----------|---------|
| `arbitraryCoordinates` | `Coordinates` with lat ∈ [-90,90], lng ∈ [-180,180] |
| `arbitraryBoundingBox` | `BoundingBox` where sw.lat ≤ ne.lat, sw.lng ≤ ne.lng |
| `arbitraryPlace` | `Place` with all String fields non-null |
| `arbitraryRoute` | `Route` with nested segments and steps |
| `arbitraryTrail` | Non-empty `List<Coordinates>` |
| `arbitraryCacheState` | `TileCache` with random tiles summing to ≤ cacheMaxSize |
| `arbitraryZoomPair` | `(minZoom, maxZoom)` including invalid combinations |
| `arbitraryHttpStatusCode` | Integer in [400, 599] |
| `arbitraryCountryCode` | Combination of valid and invalid ISO codes |

### Unit Test Coverage Targets

| Module | Focus |
|--------|-------|
| `PackageConfig.validate()` | All boundary conditions for TTL and cache size |
| `TileCache` | LRU ordering, TTL expiry, stale callback invocation |
| `OfflineRegionManager` | Download lifecycle, retry logic, cancel behavior |
| `ScopeGuard` | Coordinate containment, scope revert on `setAdminFilter(null)` |
| `trailBoundingBox` | Meter-to-degree conversion at equator and poles |
| `MapControllerImpl.setProvider` | Offline mode guard, provider switch event |
| `mappers (Google + OSM)` | Null/missing field handling → empty string / 0 |

### Integration Tests

Integration tests use a local HTTP mock server (`shelf`) to simulate provider responses without network access. Each adapter has a corresponding integration test that verifies:
- Successful response → correct canonical model
- HTTP 4xx → `MapServiceException` with correct status code
- HTTP 5xx → `MapServiceException` with correct status code
- Empty results → empty list, no exception
- Timeout → `MapServiceException` with status 0

### Snapshot / Visual Tests

Widget tests use Flutter's `matchesGoldenFile` for:
- `MapWidget` with default theme vs. custom `MapWidgetTheme`
- `RegionSelectorOverlay` in active state
- `AdminBoundaryOverlay` with multiple units
- `TrailPolylineOverlay` with a sample trail

---
