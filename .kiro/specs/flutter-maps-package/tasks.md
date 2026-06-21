# Implementation Plan: flutter_maps_package

## Overview

Build the `flutter_maps_package` Flutter library from the ground up following the design's layered architecture: package scaffolding → core models → interfaces → exception hierarchy → provider adapters → cache layer → offline pipeline → scope/admin layer → services → controller → widget layer → example app → documentation. Each task builds on the previous, with no orphaned code left unwired.

---

## Tasks

- [x] 1. Scaffold package structure and configure pubspec
  - Create the full directory tree from the design: `lib/src/{config,models,interfaces,adapters,services,cache,offline,scope,widgets,controller,exceptions}`, `test/{unit,property,integration}`, `example/lib`
  - Populate `pubspec.yaml` with `name: flutter_maps_package`, correct SDK constraint (`>=3.0.0 <4.0.0`), and dependencies: `flutter`, `google_maps_flutter`, `flutter_map`, `http`, `sqflite`, `path_provider`, `connectivity_plus`, `lz4`, `rapid_check` (dev), `test` (dev), `shelf` (dev), `mocktail` (dev)
  - Create `lib/flutter_maps_package.dart` as the public barrel export file (contents will be filled in as files are created)
  - Add `assets/country_bboxes.json` placeholder file and register it in `pubspec.yaml`
  - _Requirements: 1.1, 1.2, 10.1_

- [x] 2. Implement core data models
  - [x] 2.0 Define `MapProvider` enum
    - Create `lib/src/models/map_provider.dart`
    - Define `enum MapProvider { googleMaps, osm }` — used by `Place`, `Route`, `MapController`, `PackageConfig`, and adapters throughout the package
    - Export from the barrel file
    - _Requirements: 2.1, 9.1, 9.2_

  - [x] 2.1 Implement `Coordinates` model
    - Create `lib/src/models/coordinates.dart`
    - Fields: `latitude` (double, range `[-90, 90]`), `longitude` (double, range `[-180, 180]`)
    - **Important:** Use a factory constructor (or a regular constructor with explicit range checks and `throw ArgumentError`) — a `const` constructor cannot perform validation; do NOT use `const Coordinates(this.latitude, this.longitude)` for the public constructor
    - The factory/regular constructor throws `ArgumentError` for out-of-range latitude or longitude values
    - Implement `toJson()`, `factory fromJson()`, `operator ==`, `hashCode`, `toString()`
    - _Requirements: 9.3_

  - [x]* 2.2 Write property test for `Coordinates` validity invariant
    - **Property 3: Coordinates Validity Invariant**
    - **Validates: Requirements 9.3**
    - In `test/property/models_property_test.dart`, define `arbitraryCoordinates` generator (lat ∈ [-90,90], lng ∈ [-180,180])
    - Use `rapid_check` `forAll` to assert constructor accepts valid inputs and rejects out-of-range values with `ArgumentError`

  - [x] 2.3 Implement `BoundingBox` model
    - Create `lib/src/models/bounding_box.dart`
    - Fields: `southwest` (Coordinates), `northeast` (Coordinates)
    - Implement `contains(Coordinates)`, `expand(double meters)` (approx meter-to-degree), `isValid()` (sw.lat ≤ ne.lat && sw.lng ≤ ne.lng)
    - Implement `toJson()`, `factory fromJson()`, `operator ==`, `hashCode`
    - _Requirements: 6.1, 7.2, 11.3_

  - [x]* 2.4 Write unit tests for `BoundingBox`
    - In `test/unit/models/bounding_box_test.dart`
    - Test `contains()` for interior, boundary, and exterior points
    - Test `isValid()` for valid and invalid sw/ne pairs
    - Test `expand()` at equator, at high latitudes (edge case)
    - _Requirements: 7.2_

  - [x] 2.5 Implement `Place`, `Route`, `RouteSegment`, `DirectionStep` models
    - Create `lib/src/models/place.dart`, `lib/src/models/route.dart`
    - `Place`: fields `id`, `name`, `address` (all non-null String), `coordinates`, `provider` (`MapProvider`)
    - `Route`: fields `id`, `segments` (List\<RouteSegment\>), `totalDistanceMeters`, `totalDurationSeconds` (both non-null double, 0 if unavailable), `provider`
    - `RouteSegment`: fields `path` (List\<Coordinates\>), `distanceMeters`, `durationSeconds`
    - `DirectionStep`: fields `instruction`, `distanceMeters`, `durationSeconds`
    - All models: `toJson()`, `factory fromJson()`, `operator ==`, `hashCode`
    - _Requirements: 9.1, 9.2, 9.4, 9.5_

  - [x]* 2.6 Write property tests for `Place` and `Route` JSON round-trips
    - **Property 1: Place JSON Round-Trip**
    - **Validates: Requirements 9.4**
    - **Property 2: Route JSON Round-Trip**
    - **Validates: Requirements 9.5**
    - In `test/property/models_property_test.dart`
    - Define `arbitraryPlace` and `arbitraryRoute` generators with `arbitraryCoordinates`
    - Assert `Place.fromJson(place.toJson()) == place` (double tolerance 1e-9)
    - Assert `Route.fromJson(route.toJson()) == route` (double tolerance 1e-9)

  - [x]* 2.7 Write property test for Place no-null string fields and Route no-null numeric fields
    - **Property 16: Place No-Null String Fields Invariant**
    - **Validates: Requirements 9.1**
    - **Property 17: Route No-Null Numeric Fields Invariant**
    - **Validates: Requirements 9.2**
    - In `test/property/models_property_test.dart`
    - Assert all `Place` string fields are non-null in generated instances
    - Assert all `Route` numeric fields are non-null doubles in generated instances

  - [x] 2.8 Implement remaining models: `CameraPosition`, `OfflineRegion`, `AdminUnit`, download types, `CacheStats`, widget config types
    - Create `lib/src/models/camera_position.dart`: fields `center`, `zoom` ([0,22]), `bearing` ([0,360)), `tilt` ([0,90]); `toJson`, `fromJson`
    - Create `lib/src/models/offline_region.dart`: `OfflineRegion` with `id`, `boundingBox`, `minZoom`, `maxZoom`, `totalSizeBytes`, `downloadTimestamp` (UTC), `trail?`, `trailName?`; define `Trail` typedef (`typedef Trail = List<Coordinates>`)
    - Create `lib/src/models/download_task.dart`: `DownloadProgress` (downloadedTiles, totalTiles, percentage [0,100]), sealed `DownloadEvent` with `DownloadComplete` and `DownloadError` subclasses, `DownloadTask` with `id`, `events` stream, `cancel()`
    - Create `lib/src/models/admin_unit.dart`: `AdminLevel` enum (province, district, municipality, localArea), `AdminUnit` with all fields per design; `toJson`, `fromJson`
    - Create `lib/src/models/cache_stats.dart`: `CacheStats` with `sizeBytes`, `tileCount`, `oldestTileTimestamp` (UTC ISO 8601 string); add `copyWith({int? sizeBytes, int? tileCount, String? oldestTileTimestamp})` method (required by the eviction implementation in `TileCacheImpl`)
    - Create `lib/src/config/map_widget_theme.dart`: `MapWidgetTheme`, `RoutePolylineStyle`, `AdminBoundaryStyle` with validated ranges per design; define and export compile-time **default constants** for each type so downstream widgets can fall back without null checks:
      - `MapWidgetTheme.defaults` — default control button color, size, border radius, attribution style
      - `RoutePolylineStyle.defaults` — default stroke color (blue), width (4.0), no dash pattern
      - `AdminBoundaryStyle.defaults` — default stroke color, width (1.0), fill color, fill opacity (0.15)
    - Define `TileKey` typedef: `typedef TileKey = ({int z, int x, int y})` in `lib/src/cache/tile_key.dart`; export from barrel; used by `TileCache.get/put` and referenced across cache and offline layers
    - _Requirements: 5.6, 6.2, 7.1, 8.1–8.3, 11.7–11.8_

- [x] 3. Implement exception hierarchy
  - Create `lib/src/exceptions/exceptions.dart`
  - Define abstract `FlutterMapsException implements Exception` with `String message`
  - Define `InitializationException`, `MapServiceException` (with `statusCode`, `provider`), `NoRouteFoundException` (with `origin`, `destination`), `ScopeViolationException` (with `violatingCoordinate`, `activeBoundingBox`) all extending `FlutterMapsException`
  - Add `toString()` overrides for each that include all relevant fields
  - Export all exception classes from the barrel file
  - _Requirements: 1.3, 1.7, 1.8, 1.9, 2.7, 3.3, 3.5, 4.3, 4.5, 11.5_

- [x] 4. Implement abstract interfaces
  - Create `lib/src/interfaces/map_provider_adapter.dart`: abstract `MapProviderAdapter` with `provider` getter, `fetchTile`, `searchPlaces`, `getRoute`, `getDirections` exactly as specified in design
  - Create `lib/src/interfaces/map_controller.dart`: abstract `MapController` with all methods from design (provider mgmt, camera, cache, offline, scoping)
  - Create `lib/src/interfaces/places_service.dart`: abstract `PlacesService` with `searchPlaces`; include Dart doc listing thrown exceptions
  - Create `lib/src/interfaces/routing_service.dart`: abstract `RoutingService` with `getRoute`, `getDirections`; include Dart doc listing thrown exceptions
  - Create `lib/src/interfaces/admin_boundary_service.dart`: abstract `AdminBoundaryService` with `getAdminUnits`
  - _Requirements: 3.1–3.4, 4.1–4.4, 11.7_

- [x] 5. Implement `PackageConfig` and validation
  - Create `lib/src/config/package_config.dart`
  - `PackageConfig` fields: `googleMapsApiKey?`, `defaultProvider` (`MapProvider`), `cacheTtl` (Duration), `cacheMaxSizeBytes` (int), `scopeCountry?` (CountryScope), `cacheStaleCallback?` (`CacheStaleCallback`)
  - Define `CacheStaleCallback` typedef: `typedef CacheStaleCallback = void Function(TileKey tileKey, int ageSeconds)` — invoked by `TileCache.get` when a stale tile is served because the network refresh failed (Req 5.3)
  - `CountryScope` with `countryCode` (ISO 3166-1 alpha-2 validated) and optional `adminLevels`
  - Implement `validate()`: check `cacheMaxSizeBytes` in [1, 10_737_418_240], `cacheTtl` in [1s, 365d], country code regex (`^[A-Z]{2}$`), API key presence when provider is GoogleMaps; throw `InitializationException` with field name in message for each violation
  - Apply defaults: `cacheMaxSizeBytes = 1_073_741_824`, `cacheTtl = Duration(seconds: 2_592_000)`
  - _Requirements: 1.1–1.7, 5.3, 11.1–11.2_

  - [x]* 5.1 Write property tests for `PackageConfig` validation
    - **Property 8: PackageConfig Validation Accepts Valid Ranges**
    - **Validates: Requirements 1.6**
    - **Property 9: PackageConfig Validation Rejects Out-of-Range Values**
    - **Validates: Requirements 1.7**
    - **Property 10: GoogleMaps Provider Requires API Key**
    - **Validates: Requirements 1.3**
    - **Property 15: Country Code Validation Accepts Only ISO 3166-1 Alpha-2 Format**
    - **Validates: Requirements 11.2**
    - In `test/property/validation_property_test.dart`
    - Use `rapid_check` to generate valid/invalid TTL, cacheMaxSize, and country code strings; assert throw/no-throw behavior

- [x] 6. Implement the LRU map data structure and tile cache
  - [x] 6.1 Implement `LruMap` generic data structure
    - Create `lib/src/cache/lru_map.dart`
    - Generic `LruMap<K, V>` backed by `LinkedHashMap`; supports `get`, `put`, `remove`, `evictLru`, `keys`, `length`
    - `get` promotes the accessed key to most-recently-used
    - _Requirements: 5.4_

  - [x]* 6.2 Write unit tests for `LruMap`
    - In `test/unit/cache/lru_map_test.dart`
    - Test eviction order: oldest unused key is evicted first
    - Test promotion: accessed keys move to end of eviction order
    - Test `evictLru` removes the correct key
    - _Requirements: 5.4_

  - [x] 6.3 Implement `TileCacheEntry` and `TileCache`
    - Create `lib/src/cache/tile_cache_entry.dart`: `TileCacheEntry` with `key` (`TileKey`), `sizeBytes`, `fetchedAt`, `lastAccessedAt`
    - Create `lib/src/cache/tile_cache.dart`: `TileCacheImpl implements TileCache`
    - Persistent storage: tile files at `flutter_maps_package/tiles/{z}/{x}/{y}.png`, SQLite index at `tile_index.db` (via `sqflite` and `path_provider`)
    - `get(TileKey key)`: read file, update `lastAccessedAt` in index, return bytes or null if missing; if tile age exceeds TTL attempt network refresh — on network failure serve stale bytes and invoke `PackageConfig.cacheStaleCallback(key, ageSeconds)` if non-null (Req 5.3)
    - `put(TileKey key, Uint8List bytes)`: call `_evictIfNeeded(bytes.length)`, write LZ4-compressed file, insert/update index row
    - `evictLru(bytesNeeded)`: loop querying least-recently-used row, delete file + index row, accumulate freed bytes; update `_stats` via `_stats.copyWith(sizeBytes: ..., tileCount: ...)` after each eviction
    - `clear()`: delete all tile files, truncate index, return freed bytes
    - `stats()`: query index for `SUM(size_bytes)`, `COUNT(*)`, `MIN(fetched_at)`; return as `CacheStats` with ISO 8601 UTC timestamp
    - Enforce minimum TTL of 60 seconds in TTL checks
    - _Requirements: 5.1–5.7_

  - [x]* 6.4 Write property tests for `TileCache`
    - **Property 4: Cache Size Invariant After Insertion**
    - **Validates: Requirements 5.4, 5.7**
    - **Property 5: Cache Clear Returns Freed Bytes**
    - **Validates: Requirements 5.5**
    - **Property 6: Cache Stats Timestamp Format**
    - **Validates: Requirements 5.6**
    - In `test/property/cache_property_test.dart`
    - Use in-memory or temp-dir SQLite for fast test execution
    - Generate `arbitraryCacheState` (random tiles summing to ≤ cacheMaxSize)
    - Assert `sizeBytes ≤ cacheMaxSizeBytes` after every `put`
    - Assert `clearCache()` return value equals pre-clear `sizeBytes`; post-clear stats show 0/0
    - Assert `oldestTileTimestamp` parses as valid ISO 8601 UTC

  - [x]* 6.5 Write unit tests for `TileCache` LRU and TTL behavior
    - In `test/unit/cache/tile_cache_test.dart`
    - Test LRU eviction order with multiple tiles
    - Test TTL: tiles within TTL served from cache; expired tiles trigger network refresh path
    - Test stale tile path: when network refresh fails, stale tile is served and `CacheStaleCallback` is invoked with correct tile key and age in seconds (Req 5.3)
    - Test `getCacheStats()` returns correct counts and timestamp
    - _Requirements: 5.2, 5.3, 5.4_

- [x] 7. Implement scope / country-boundary layer
  - [x] 7.1 Bundle and load `country_bboxes.json`
    - Populate `assets/country_bboxes.json` with ISO 3166-1 alpha-2 → BoundingBox lookup table
    - Create `lib/src/scope/country_bounding_box_provider.dart`: `CountryBoundingBoxProvider.forCode(String code)` loads and parses the asset, returns `BoundingBox?`
    - _Requirements: 11.3_

  - [x] 7.2 Implement `ScopeGuard`
    - Create `lib/src/scope/scope_guard.dart`
    - State: `_countryScopeBoundingBox` (set at init), `_activeBoundingBox` (admin filter or country)
    - `setCountryScope(CountryScope)`: load BoundingBox from `CountryBoundingBoxProvider`, set both fields
    - `setAdminFilter(AdminUnit?)`: set `_activeBoundingBox` to unit's BoundingBox or revert to `_countryScopeBoundingBox`
    - `checkCoordinate(Coordinates)`: throw `ScopeViolationException` if coordinate is outside `_activeBoundingBox`
    - `filterPlaces(List<Place>)`: return only places whose coordinates are inside `_activeBoundingBox`
    - `clampCameraPosition(CameraPosition)`: clamp center to `_activeBoundingBox` bounds; return clamped position unchanged if no scope is set
    - _Requirements: 11.3–11.6, 11.11–11.12_

  - [x]* 7.3 Write property tests for `ScopeGuard`
    - **Property 13: ScopeGuard Excludes Out-of-Scope Places**
    - **Validates: Requirements 11.3, 11.4**
    - **Property 14: ScopeViolationException for Out-of-Scope Routing Coordinates**
    - **Validates: Requirements 11.5**
    - In `test/property/scope_property_test.dart`
    - Generate random `BoundingBox` scopes and `List<Place>` with mixed in/out coordinates
    - Assert `filterPlaces` returns only in-scope places
    - Assert `checkCoordinate` throws `ScopeViolationException` for coordinates outside scope

  - [x]* 7.4 Write unit tests for `ScopeGuard`
    - In `test/unit/scope/scope_guard_test.dart`
    - Test `setAdminFilter(null)` reverts to country scope
    - Test `setAdminFilter(null)` with no country scope removes all restrictions
    - Test `clampCameraPosition` at boundary edges — ensure camera center stays within bounding box
    - _Requirements: 11.11–11.12_

- [x] 8. Implement Google Maps provider adapter
  - Create `lib/src/adapters/google_maps_adapter.dart`
  - `GoogleMapsAdapter implements MapProviderAdapter`, constructor takes `String apiKey` and injectable `http.Client`
  - `fetchTile(x, y, zoom)`: fetch from `https://maps.googleapis.com/maps/api/staticmap` via `google_maps_flutter` tile provider; return `Uint8List`
  - `searchPlaces(query, {boundingBox})`: call Google Places Text Search API; map JSON response to `List<Place>` using `_mapGooglePlace`; return empty list on no results
  - `getRoute(origin, destination)`: call Google Directions API; map to `Route`; throw `NoRouteFoundException` if no routes; throw `MapServiceException` on HTTP error
  - `getDirections(route)`: extract steps from cached directions response; map to `List<DirectionStep>`
  - `_request(Uri)`: wrap `http.get` with 30s timeout; on `TimeoutException` throw `MapServiceException(statusCode: 0)`; on HTTP 4xx/5xx throw `MapServiceException(statusCode: response.statusCode)`
  - `_mapGooglePlace`, `_mapGoogleRoute` pure mapping functions (no side-effects)
  - _Requirements: 3.1–3.5_

  - [x]* 8.1 Write unit tests for `GoogleMapsAdapter`
    - In `test/unit/adapters/google_maps_adapter_test.dart`
    - Mock `http.Client` using `mocktail`
    - Test `searchPlaces`: valid response → correct `List<Place>` with non-null String fields; empty JSON → empty list, no exception
    - Test `getRoute`: valid route JSON → `Route` with correct distance and duration; no-route JSON → throws `NoRouteFoundException` with origin and destination in message
    - Test `getDirections`: valid steps JSON → `List<DirectionStep>` with instruction, distance, duration
    - Test `_request` error paths: HTTP 400 → `MapServiceException(statusCode: 400)`; HTTP 500 → `MapServiceException(statusCode: 500)`; `TimeoutException` → `MapServiceException(statusCode: 0, message contains "timed out")`; `SocketException` → `MapServiceException(statusCode: 0)`
    - Test `_mapGooglePlace`: null/missing JSON fields → empty string (never null)
    - _Requirements: 3.1–3.5, 9.1_

- [x] 9. Implement OSM provider adapter
  - Create `lib/src/adapters/osm_adapter.dart`
  - `OSMAdapter implements MapProviderAdapter`, constructor takes optional base URLs and injectable `http.Client`
  - `fetchTile(x, y, zoom)`: fetch from `https://tile.openstreetmap.org/{z}/{x}/{y}.png`; return `Uint8List`
  - `searchPlaces(query, {boundingBox})`: call Nominatim `/search`; map JSON to `List<Place>` using `_mapNominatimResult`; return empty list on no results
  - `getRoute(origin, destination)`: call OSRM `/route/v1/driving/...`; map to `Route`; throw `NoRouteFoundException` if no routes; throw `MapServiceException` on HTTP error
  - `getDirections(route)`: parse OSRM steps from route; map to `List<DirectionStep>`
  - `_request(Uri)`: same 30s timeout pattern as `GoogleMapsAdapter`
  - `_mapNominatimResult`, `_mapOsrmRoute` pure mapping functions
  - _Requirements: 4.1–4.5, 4.7_

  - [x]* 9.1 Write unit tests for `OSMAdapter`
    - In `test/unit/adapters/osm_adapter_test.dart`
    - Mock `http.Client` using `mocktail`
    - Test `searchPlaces`: valid Nominatim JSON → correct `List<Place>`; empty JSON → empty list, no exception (Req 4.1)
    - Test `getRoute`: valid OSRM JSON → `Route` with correct distance and duration; no-route response → throws `NoRouteFoundException` (Req 4.3)
    - Test `getDirections`: OSRM steps JSON → `List<DirectionStep>` with instruction, distance, duration (Req 4.4)
    - Test 30s timeout: simulate timeout → `MapServiceException(statusCode: 0, message contains "timed out")` (Req 4.7)
    - Test `_mapNominatimResult`: lat/lon strings parsed to doubles; missing fields default to empty string
    - _Requirements: 4.1–4.5, 4.7, 9.1_

- [x] 10. Implement service layer
  - [x] 10.1 Implement `PlacesServiceImpl`
    - Create `lib/src/services/places_service_impl.dart`
    - Constructor takes `MapProviderAdapter` reference and `ScopeGuard`
    - `searchPlaces(query, {provider})`: select adapter by provider or active provider; call `adapter.searchPlaces(query, boundingBox: scopeGuard.activeBoundingBox)`; run result through `scopeGuard.filterPlaces`; return filtered list
    - _Requirements: 3.1, 4.1, 11.4_

  - [x]* 10.1.1 Write unit tests for `PlacesServiceImpl`
    - In `test/unit/services/places_service_test.dart`
    - Mock `MapProviderAdapter` and `ScopeGuard` using `mocktail`
    - Test: adapter returns 3 places, 2 in-scope → service returns only 2 after scope filter
    - Test: all results filtered out by scope → service returns empty list without throwing (Req 11.4, 11.13)
    - Test: adapter returns empty list → service returns empty list without throwing (Req 3.1, 4.1)
    - Test: adapter throws `MapServiceException` → service re-throws unchanged
    - Test: `adapter.searchPlaces` is called with `boundingBox` matching `scopeGuard.activeBoundingBox` (Req 11.4)
    - _Requirements: 3.1, 4.1, 11.4, 11.13_

  - [x] 10.2 Implement `RoutingServiceImpl`
    - Create `lib/src/services/routing_service_impl.dart`
    - Constructor takes `MapProviderAdapter` reference and `ScopeGuard`
    - `getRoute(origin, destination, {provider})`: call `scopeGuard.checkCoordinate` for origin and destination; call `adapter.getRoute`; return `Route`
    - `getDirections(route, {provider})`: call `adapter.getDirections(route)`; return `List<DirectionStep>`
    - _Requirements: 3.2–3.4, 4.2–4.4, 11.5_

  - [x]* 10.2.1 Write unit tests for `RoutingServiceImpl`
    - In `test/unit/services/routing_service_test.dart`
    - Mock `MapProviderAdapter` and `ScopeGuard` using `mocktail`
    - Test `getRoute`: both coordinates in-scope → delegates to adapter, returns `Route`
    - Test `getRoute`: origin out of scope → `ScopeViolationException` thrown before adapter is called (Req 11.5)
    - Test `getRoute`: destination out of scope → `ScopeViolationException` thrown before adapter is called (Req 11.5)
    - Test `getRoute`: adapter throws `NoRouteFoundException` → re-thrown unchanged (Req 3.3, 4.3)
    - Test `getRoute`: adapter throws `MapServiceException` → re-thrown unchanged (Req 3.5, 4.5)
    - Test `getDirections`: delegates to adapter; adapter throws `MapServiceException` → re-thrown
    - _Requirements: 3.2–3.5, 4.2–4.5, 11.5_

  - [x] 10.3 Implement `AdminBoundaryServiceImpl`
    - Create `lib/src/services/admin_boundary_service_impl.dart`
    - Constructor takes injectable `http.Client` and memory cache (`Map<String, List<AdminUnit>>`)
    - `getAdminUnits(countryCode, level)`: check memory cache; on miss, query Overpass API `https://overpass-api.de/api/interpreter`; parse OSM relations; map to `AdminUnit` list; store in cache; return list (empty list — not an exception — if country code has no boundary data or level is unsupported for that country, per Req 11.9–11.10)
    - Map `AdminLevel` enum to OSM `admin_level` tags (province→4, district→6, municipality→7, localArea→8)
    - _Requirements: 11.7–11.10_

  - [x]* 10.4 Write unit tests for `AdminBoundaryServiceImpl`
    - In `test/unit/services/admin_boundary_service_test.dart`
    - Mock `http.Client` to return a valid Overpass API response; assert returned list contains correct `AdminUnit` objects
    - Test empty-list-on-missing-country: mock returns empty Overpass response for unknown country code; assert `getAdminUnits` returns `[]` without throwing (Req 11.9)
    - Test empty-list-on-unsupported-level: mock returns empty relation list for a supported country but unsupported `AdminLevel`; assert `getAdminUnits` returns `[]` without throwing (Req 11.10)
    - Test in-memory cache hit: second call with same args must NOT make a second HTTP request
    - _Requirements: 11.7–11.10_

- [x] 11. Implement offline download pipeline
  - [x] 11.1 Implement `TileEstimator`
    - Create `lib/src/offline/tile_estimator.dart`
    - `tilesForZoom(BoundingBox, int zoom)`: Mercator projection formula per design
    - `totalTiles(BoundingBox, int minZoom, int maxZoom)`: sum over zoom levels
    - `estimatedBytes(BoundingBox, int minZoom, int maxZoom)`: `totalTiles * 15_360` (15 KB average)
    - `trailBoundingBox(Trail, double bufferMeters)`: implement the formula from design; assert trail is non-empty
    - _Requirements: 6.1, 7.2_

  - [x]* 11.1.1 Write unit tests for `TileEstimator`
    - In `test/unit/offline/tile_estimator_test.dart`
    - Test `tilesForZoom`: whole-world BoundingBox at zoom 0 → 1 tile; at zoom 1 → 4 tiles
    - Test `totalTiles`: sum across zoom range equals sum of individual `tilesForZoom` calls
    - Test `trailBoundingBox`: single-point trail + bufferMeters → bounding box contains the point; multi-point trail → every point is inside result; `bufferMeters = 1000` at equator → lat delta ≈ 0.009°
    - Test `estimatedBytes`: 100 tiles → 100 × 15_360 = 1_536_000 bytes
    - _Requirements: 6.1, 7.2_

  - [x]* 11.2 Write property test for `trailBoundingBox`
    - **Property 7: Trail BoundingBox Contains All Trail Points**
    - **Validates: Requirements 7.2**
    - In `test/property/cache_property_test.dart` (or separate file)
    - Define `arbitraryTrail` generator (non-empty list of valid coordinates)
    - Assert `trailBoundingBox(trail, buffer).contains(c)` for every `c` in trail where `buffer > 0`

  - [x]* 11.3 Write property test for zoom parameter validation
    - **Property 12: Zoom Parameter Validation**
    - **Validates: Requirements 6.1, 7.8, 11.14**
    - In `test/property/validation_property_test.dart`
    - Generate `arbitraryZoomPair` including out-of-range and inverted cases
    - Assert `ArgumentError` is thrown by `downloadRegion`, `downloadTrailRegion`, `downloadAdminRegion` for invalid pairs

  - [x] 11.4 Implement `DownloadTaskImpl` and `OfflineRegionManager`
    - Create `lib/src/offline/download_task_impl.dart`: `DownloadTaskImpl` wraps a `StreamController<DownloadEvent>`; `cancel()` sets a cancellation flag; tile loop checks flag between fetches; emits `DownloadProgress` per tile; on completion emits `DownloadComplete` or `DownloadError`; already-downloaded tiles are always retained in the cache even when cancelled or on network failure (Req 6.6)
    - Create `lib/src/offline/offline_region_manager.dart`: `OfflineRegionManager` uses SQLite (`offline_regions.db`) to persist `OfflineRegion` metadata
    - `downloadRegion(bbox, minZoom, maxZoom)`: validate zoom params (throw `ArgumentError` if outside [0,22] or minZoom > maxZoom); estimate tiles; check cache space (emit `DownloadError` if exceeded); create `DownloadTaskImpl`; start download loop in `Future.microtask`; retry persist up to 3× with 1s delay on failure; return `DownloadTask`
    - `downloadAdminRegion(unit, minZoom, maxZoom)`: validate zoom params with the **same** `ArgumentError` logic as `downloadRegion` (Req 11.14 — zoom range [0,22], minZoom ≤ maxZoom); delegate to `downloadRegion(unit.boundingBox, minZoom, maxZoom)`
    - `listOfflineRegions()`: query all rows from DB; deserialize to `List<OfflineRegion>`
    - `listTrailRegions()`: query rows where `trail IS NOT NULL`; regions created via `downloadRegion` (trail column NULL) must NOT appear in this list (Req 7.4)
    - `deleteOfflineRegion(regionId)`: query region, delete tile files, remove DB row, return freed bytes; throw `ArgumentError` if not found
    - Persist `trailName` in the `OfflineRegion` metadata row when provided via `downloadTrailRegion` (Req 7.3)
    - _Requirements: 6.1–6.9, 7.1–7.9, 11.14_

  - [x]* 11.5 Write unit tests for `OfflineRegionManager`
    - In `test/unit/services/offline_region_manager_test.dart`
    - Test download lifecycle: PENDING → RUNNING → COMPLETED
    - Test download cancellation: tiles already downloaded are retained in the cache after `cancel()` is called
    - Test retry logic: 3 retries with 1s delay; emit `DownloadError` on all failures
    - Test size pre-check: `DownloadError` emitted before download starts if size exceeded
    - Test `deleteOfflineRegion` with unknown ID throws `ArgumentError`
    - Test mid-download network failure (Req 6.6): simulate network error mid-loop; assert `DownloadError` is emitted, already-fetched tiles are retained in cache, and `OfflineRegion` metadata is NOT persisted to DB
    - Test `trailName` persistence (Req 7.3): call `downloadTrailRegion` with a non-empty `trailName`; after `DownloadComplete`, load the persisted `OfflineRegion` and assert `trailName` matches the provided value
    - Test `listTrailRegions` exclusion (Req 7.4): create one region via `downloadRegion` and one via `downloadTrailRegion`; assert `listTrailRegions()` returns only the trail region and not the plain region
    - Test `downloadAdminRegion` zoom validation (Req 11.14): assert `ArgumentError` is thrown when `minZoom` > `maxZoom` or either zoom is outside [0,22], matching behavior of `downloadRegion`
    - _Requirements: 6.3–6.8, 7.3, 7.4, 11.14_

  - [x]* 11.6 Write property test for `DownloadProgress` percentage range
    - **Property 11: DownloadProgress Percentage Is Always In [0, 100]**
    - **Validates: Requirements 6.2**
    - In `test/property/validation_property_test.dart`
    - Generate arbitrary total tile counts; simulate download task; assert every emitted `DownloadProgress.percentage` is in [0, 100]

  - [x]* 11.7 Write property test for `bufferMeters` validation
    - **Property 18: bufferMeters Validation**
    - **Validates: Requirements 7.6**
    - In `test/property/validation_property_test.dart`
    - Generate `bufferMeters <= 0` values; assert `downloadTrailRegion` throws `ArgumentError`

- [x] 12. Implement `MapControllerImpl`
  - Create `lib/src/controller/map_controller_impl.dart`
  - Constructor: receives `PackageConfig`, `Map<MapProvider, MapProviderAdapter> _adapters`, `TileCache`, `OfflineRegionManager`, `ScopeGuard`, `connectivity_plus` stream
  - Apply default provider from `PackageConfig.defaultProvider` during construction — set `_active = _adapters[config.defaultProvider]!` so the default provider from `PackageConfig` is active immediately on init (Req 2.6)
  - `setProvider(provider)`: if offline and provider is GoogleMaps, log warning and return; else update `_active` adapter and notify listeners; throw `InitializationException` if not yet initialized
  - `moveTo(position)`: call `scopeGuard.clampCameraPosition`; update internal state; notify listeners
  - `clearCache()`: delegate to `TileCache.clear()`
  - `getCacheStats()`: delegate to `TileCache.stats()`
  - `downloadRegion(bbox, minZoom, maxZoom)`: validate params; delegate to `OfflineRegionManager`
  - `downloadTrailRegion(trail, bufferMeters, minZoom, maxZoom)`: validate trail non-empty and `bufferMeters > 0`; call `TileEstimator.trailBoundingBox`; delegate to `OfflineRegionManager.downloadRegion`
  - `downloadAdminRegion(unit, minZoom, maxZoom)`: validate zoom params (same `ArgumentError` rules as `downloadRegion`); delegate to `OfflineRegionManager.downloadAdminRegion`
  - `listOfflineRegions / listTrailRegions / deleteOfflineRegion`: delegate to `OfflineRegionManager`
  - `setAdminFilter(unit)`: delegate to `ScopeGuard.setAdminFilter`
  - Wire `connectivity_plus` stream: on connection lost set `_offlineMode = true`; on connection restored set `_offlineMode = false` and re-check provider availability (if active provider is GoogleMaps and device is now online, confirm adapter is still set; if active provider is OSM and default provider is GoogleMaps and device is now online, log an informational message that GoogleMaps is now available — do NOT auto-switch, require explicit `setProvider` call)
  - _Requirements: 2.1–2.8, 5.5–5.6, 6.1–6.9, 7.1–7.9, 11.11–11.12, 11.14_

  - [x]* 12.1 Write unit tests for `MapControllerImpl`
    - In `test/unit/services/map_controller_test.dart`
    - Test `setProvider(GoogleMaps)` in offline mode: logs warning, retains OSM
    - Test `setProvider` before init: throws `InitializationException`
    - Test `downloadTrailRegion` with empty trail: throws `ArgumentError`
    - Test `downloadTrailRegion` with `bufferMeters <= 0`: throws `ArgumentError`
    - Test default provider is applied on construction: after creating `MapControllerImpl` with `defaultProvider: MapProvider.osm`, assert `activeProvider == MapProvider.osm` without calling `setProvider` (Req 2.6)
    - Test connectivity stream — going back online: mock the `connectivity_plus` stream to emit offline then online; assert `_offlineMode` transitions back to `false` and no auto-switch occurs
    - _Requirements: 2.4–2.5, 2.6, 2.7, 7.6–7.7_

- [x] 13. Implement `FlutterMapsPackage` singleton and initialization flow
  - Create `lib/flutter_maps_package.dart` (or update barrel to include `src/flutter_maps_package_init.dart`)
  - `FlutterMapsPackage._instance` static field; `initialize({required PackageConfig config})`: throw `InitializationException` if already initialized; call `config.validate()`; build adapters; init `TileCache`; init `OfflineRegionManager`; configure `ScopeGuard`; create `MapControllerImpl` (which applies the default provider from `config.defaultProvider`); set `_instance`; expose static getters `controller`, `places`, `routing`, `adminBoundaries`
  - `FlutterMapsPackage.reset()` annotated `@visibleForTesting` for test teardown
  - Throw `InitializationException` from service getters if `_instance == null`
  - _Requirements: 1.1–1.9, 2.6–2.8_

  - [x]* 13.1 Write unit tests for `FlutterMapsPackage` initialization
    - In `test/unit/services/flutter_maps_package_test.dart`
    - Test double-init throws `InitializationException` with "already initialized" message
    - Test accessing `controller` before init throws `InitializationException`
    - Test successful init with OSM default provider (no API key required)
    - Test init with GoogleMaps provider and empty API key throws `InitializationException`
    - _Requirements: 1.2, 1.3, 1.8, 1.9_

- [x] 14. Implement `MapWidget` and overlay sub-widgets
  - [x] 14.1 Implement `DefaultControls` widget
    - Create `lib/src/widgets/default_controls.dart`
    - Renders zoom-in, zoom-out, compass, and current-location buttons per `MapWidgetTheme`
    - Falls back to `MapWidgetTheme.defaults` when no theme is provided
    - Respects `showZoomControls`, `showCompassButton`, `showLocationButton` flags
    - Hides current-location button when location permission is denied
    - _Requirements: 3.6, 4.6, 8.1, 8.4–8.7_

  - [x] 14.2 Implement `TrailPolylineOverlay`
    - Create `lib/src/widgets/trail_polyline_overlay.dart`
    - Accepts `Trail` and `RoutePolylineStyle` (validated: strokeWidth [0.5, 20.0]); falls back to `RoutePolylineStyle.defaults` when not provided
    - For OSM provider: uses `flutter_map` `PolylineLayer`
    - For Google Maps provider: uses `google_maps_flutter` `Polyline`
    - _Requirements: 7.5, 8.3_

  - [x] 14.3 Implement `AdminBoundaryOverlay`
    - Create `lib/src/widgets/admin_boundary_overlay.dart`
    - Accepts `List<AdminUnit>` and `AdminBoundaryStyle` (validated: strokeWidth [0.5, 10.0], fillOpacity [0.0, 1.0]); falls back to `AdminBoundaryStyle.defaults` when not provided
    - For OSM provider: uses `flutter_map` `PolygonLayer`
    - For Google Maps provider: uses `CustomPainter` overlay
    - Polygons are non-interactive (no gesture detectors)
    - _Requirements: 11.13_

  - [x] 14.4 Implement `RegionSelectorOverlay`
    - Create `lib/src/widgets/region_selector_overlay.dart`
    - Renders semi-transparent draggable BoundingBox rectangle with corner resize handles and a pan handle
    - "Confirm" button invokes `onRegionSelected(BoundingBox)` callback; "Cancel" button dismisses
    - _Requirements: 6.11_

  - [x] 14.5 Implement `MapWidget`
    - Create `lib/src/widgets/map_widget.dart`
    - `StatefulWidget` with all parameters from design: `theme`, `markerBuilder`, `routePolylineStyle`, `adminBoundaryStyle`, `adminUnits`, `trail`, `showZoomControls`, `showCompassButton`, `showLocationButton`, `onMapTap`, `onCameraMove`, `regionSelectorMode`, `onRegionSelected`
    - `_buildProviderMap()`: switch on `_controller.activeProvider`; return `_GoogleMapShell` or `_OSMMapShell`
    - `_buildOverlays()`: conditionally include `TrailPolylineOverlay`, `AdminBoundaryOverlay`, `RegionSelectorOverlay`; pass `widget.routePolylineStyle ?? RoutePolylineStyle.defaults` and `widget.adminBoundaryStyle ?? AdminBoundaryStyle.defaults` to overlays
    - `_buildControls()`: render `DefaultControls`, passing `widget.theme ?? MapWidgetTheme.defaults`
    - `_buildMarker(context, place)`: try `markerBuilder`, fall back to `_DefaultMarker`, catch exceptions and log warning
    - Throw `InitializationException` in `initState` if `FlutterMapsPackage` not initialized
    - Wire `onMapTap` and `onCameraMove` callbacks to provider-specific gesture events
    - Camera movement must call `scopeGuard.clampCameraPosition` to ensure the camera cannot be panned outside the active country/admin BoundingBox (Req 11.6)
    - _Requirements: 2.8, 8.1–8.9, 11.6, 11.13_

  - [x]* 14.6 Write widget unit tests for `MapWidget` controls visibility and camera clamping
    - In `test/unit/models/map_widget_test.dart`
    - Test `showZoomControls: false` hides zoom buttons
    - Test `showCompassButton: false` hides compass
    - Test `showLocationButton: false` hides location button
    - Test `markerBuilder` exception is caught and default marker rendered
    - Test camera clamping (Req 11.6): configure a country scope BoundingBox; simulate a pan gesture that would move the camera outside the bounding box; assert the resulting `CameraPosition.center` is clamped to within the BoundingBox and `onCameraMove` is called with the clamped position
    - _Requirements: 8.4–8.7, 11.6_

- [x] 15. Checkpoint — Ensure all tests pass
  - Run `flutter test` and confirm all unit and property tests pass with zero failures
  - Ensure all lint issues are resolved (`flutter analyze`)
  - Ask the user if any questions arise.

- [x] 16. Write integration tests
  - [x] 16.1 Implement Google Maps integration tests with mock HTTP server
    - Create `test/integration/google_maps_integration_test.dart`
    - Use `shelf` to create a local mock HTTP server
    - Test: successful place search → correct `Place` objects
    - Test: HTTP 4xx → `MapServiceException` with correct status code
    - Test: HTTP 5xx → `MapServiceException` with correct status code
    - Test: empty results → empty list, no exception
    - Test: timeout simulation → `MapServiceException` with status 0
    - _Requirements: 3.1–3.5_

  - [x]* 16.2 Write property test for HTTP status code preservation
    - **Property 19: HTTP Error Code Preserved in MapServiceException**
    - **Validates: Requirements 3.5, 4.5**
    - In `test/property/validation_property_test.dart`
    - Use `arbitraryHttpStatusCode` generator (ints in [400, 599])
    - Mock adapter to return each status; assert `MapServiceException.statusCode` matches

  - [x] 16.3 Implement OSM integration tests with mock HTTP server
    - Create `test/integration/osm_integration_test.dart`
    - Mirror the Google Maps integration test coverage for Nominatim and OSRM endpoints
    - Test: `getRoute` with no route found → `NoRouteFoundException` with origin/destination in message
    - Test: timeout → `MapServiceException(statusCode: 0, message: contains 'timed out')` per requirement 4.7
    - _Requirements: 4.1–4.5, 4.7_

- [x] 17. Build the example app
  - [x] 17.1 Example app scaffold and navigation
    - Create `example/pubspec.yaml` with path dependency on parent package; add `flutter_maps_package` via path
    - Create `example/lib/main.dart`: calls `FlutterMapsPackage.initialize(config: PackageConfig(...))` in `main()` before `runApp`; renders a `MaterialApp` with `BottomNavigationBar` with 9 tabs linking to each feature screen; shows error `SnackBar` on `InitializationException`
    - Create directory `example/lib/screens/` and `example/lib/widgets/`
    - Create `example/lib/widgets/download_progress_bar.dart`: a reusable `LinearProgressIndicator` widget that consumes a `Stream<DownloadEvent>` and shows percentage and status text
    - _Requirements: 1.1, 1.2, 10.4_

  - [x] 17.2 Provider switch screen
    - Create `example/lib/screens/provider_switch_screen.dart`
    - Shows `MapWidget` with a `SegmentedButton` to toggle `MapProvider.googleMaps` ↔ `MapProvider.osm`
    - Calls `MapController.setProvider` on toggle; map re-renders with new provider tiles
    - Shows `SnackBar` when switching to GoogleMaps while offline (Req 2.4–2.5)
    - _Requirements: 2.1–2.5_

  - [x] 17.3 Place search screen
    - Create `example/lib/screens/place_search_screen.dart`
    - `TextField` + "Search" button; calls `PlacesService.searchPlaces` with active provider
    - `ListView` of results showing `name`, `address`, `coordinates`; "No results" empty state
    - Shows `MapServiceException` message in `SnackBar` on error
    - Tapping a result moves map camera to the place's coordinates
    - _Requirements: 3.1, 4.1_

  - [x] 17.4 Routing and directions screen
    - Create `example/lib/screens/routing_screen.dart`
    - Two coordinate input fields + "Get Route" button → calls `RoutingService.getRoute`, draws polyline on map
    - "Get Directions" button → calls `RoutingService.getDirections`, shows turn-by-turn steps in bottom sheet
    - Shows `NoRouteFoundException` and `ScopeViolationException` messages in `SnackBar`
    - _Requirements: 3.2–3.4, 4.2–4.4, 11.5_

  - [x] 17.5 Tile cache screen
    - Create `example/lib/screens/tile_cache_screen.dart`
    - Loads and displays `CacheStats` (size in MB, tile count, oldest tile timestamp) on screen load
    - "Clear Cache" button calls `clearCache()`, shows bytes freed in `SnackBar`
    - "Refresh Stats" button reloads stats
    - _Requirements: 5.5, 5.6_

  - [x] 17.6 Region download screen
    - Create `example/lib/screens/region_download_screen.dart`
    - Shows `MapWidget` with `regionSelectorMode: true` and draggable BoundingBox overlay
    - "Download Region" button calls `downloadRegion(selectedBBox, minZoom: 10, maxZoom: 15)`; shows `DownloadProgressBar` widget
    - Shows `DownloadComplete` size in `SnackBar`; shows `DownloadError` message (including size-exceeded error)
    - "List Regions" button shows `listOfflineRegions()` results with per-row delete button calling `deleteOfflineRegion`
    - _Requirements: 6.1–6.11_

  - [x] 17.7 Trail download screen
    - Create `example/lib/screens/trail_download_screen.dart`
    - Hard-codes a sample Nepal trail (5+ coordinates); renders it via `TrailPolylineOverlay`
    - "Download Trail Area" button calls `downloadTrailRegion(trail, bufferMeters: 500, minZoom: 12, maxZoom: 16)`; shows `DownloadProgressBar`
    - "List Trail Regions" button shows `listTrailRegions()` results
    - _Requirements: 7.1–7.5_

  - [x] 17.8 Widget theme screen
    - Create `example/lib/screens/widget_theme_screen.dart`
    - Live customization panel: `Slider` for `controlButtonSize` and `mapBorderRadius`; color swatch pickers for `controlButtonColor` and `RoutePolylineStyle.strokeColor`; `Slider` for `AdminBoundaryStyle.fillOpacity`; checkboxes for `showZoomControls`, `showCompassButton`, `showLocationButton`
    - Map widget rebuilds in real time as values change
    - _Requirements: 8.1–8.9_

  - [x] 17.9 Country scope screen
    - Create `example/lib/screens/country_scope_screen.dart`
    - `DropdownButton` to select `CountryScope` (Nepal `NP`, India `IN`, No scope)
    - Demonstrates camera clamping: user cannot pan outside selected country's bounding box
    - "Search Outside Country" button attempts a place search with an out-of-scope coordinate; shows `ScopeViolationException` message in `SnackBar`
    - _Requirements: 11.1–11.6_

  - [x] 17.10 Admin boundary screen
    - Create `example/lib/screens/admin_boundary_screen.dart`
    - Country code text field (default `NP`) + `DropdownButton` for `AdminLevel`
    - "Load Boundaries" button calls `AdminBoundaryService.getAdminUnits(countryCode, level)`; passes results to `MapWidget` as `adminUnits` for boundary overlay rendering
    - `ListView` below map lists AdminUnit `name`, `level`, `parentId`; tapping a row calls `MapController.setAdminFilter(unit)` to narrow scope
    - "Clear Filter" button calls `MapController.setAdminFilter(null)`
    - _Requirements: 11.7–11.15_

- [x] 18. Finalize documentation and barrel exports
  - [x] 18.1 Add Dart doc comments to all public APIs
    - Add `/// ...` doc comments to every public class, method, and property in `lib/src/`
    - Each method that throws a package exception must document the exception and condition in its doc comment
    - Run `dart doc` and confirm zero warnings
    - _Requirements: 10.3, 10.5_

  - [x] 18.2 Write `README.md` and `CHANGELOG.md`
    - `README.md`: installation instructions (pubspec dependency), quick-start code example (initialize, render `MapWidget`, switch provider, download offline region), links to API docs
    - `CHANGELOG.md`: initial version entry (`0.1.0`) with version identifier, summary of breaking changes (none for initial release), summary of new features
    - _Requirements: 10.1, 10.2_

  - [x] 18.3 Finalize barrel export file
    - `lib/flutter_maps_package.dart` exports: all models, all exceptions, all interfaces, `MapWidget`, `FlutterMapsPackage`, `PackageConfig`, `CountryScope`, `MapWidgetTheme`, `RoutePolylineStyle`, `AdminBoundaryStyle`, `AdminLevel`, `MapProvider`, `TileKey`, `CacheStaleCallback`
    - Do NOT export `src/` implementation classes that are not part of the public API
    - _Requirements: 10.3_

- [x] 19. Final checkpoint — Ensure all tests pass and documentation is complete
  - Run `flutter test` across unit, property, and integration test suites; confirm all pass
  - Run `flutter analyze` and resolve all warnings
  - Run `dart doc` and confirm zero warnings
  - Verify example app compiles with `flutter build apk --debug` (or `flutter build ios --debug --no-codesign`)
  - Ask the user if any questions arise.

---

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster MVP
- Each task references specific requirements for traceability
- Checkpoints (tasks 15, 19) ensure incremental validation before the next phase
- Property tests use `rapid_check` with a minimum of 100 iterations per property
- Unit tests use `mocktail` for mocking `http.Client` and other dependencies
- Integration tests use `shelf` for local mock HTTP servers — no real network calls in CI
- Google Maps tiles must NOT be cached per Google's Terms of Service; only OSM tiles are cached
- The `@visibleForTesting` `FlutterMapsPackage.reset()` method must be called in `tearDown` for any test that calls `initialize()`
- `CacheStats.copyWith` is required by `TileCacheImpl._evictIfNeeded`; it must be defined in Task 2.8 before Task 6.3 is implemented
- `TileKey` is a named record typedef defined in Task 2.8; it is used as the key type in `TileCache`, `TileCacheEntry`, and `CacheStaleCallback`
- `MapProvider` enum is defined in Task 2.0 so it is available to all subsequent model and interface definitions
- The `Coordinates` constructor conflict (const vs. validation) is resolved in Task 2.1 by using a factory/regular constructor — this is a design note, not a breaking change to the public API shape
- New adapter unit tests (8.1, 9.1) verify HTTP error handling, response mapping, and timeout behavior without making real network calls
- New service unit tests (10.1.1, 10.2.1) verify scope filtering and exception propagation in isolation
- The example app is structured as 9 dedicated screens (17.2–17.10), each demonstrating one feature area, so developers can navigate directly to the feature they need

---

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1"] },
    { "id": 1, "tasks": ["2.0", "3", "4"] },
    { "id": 2, "tasks": ["2.1", "5"] },
    { "id": 3, "tasks": ["2.2", "2.3", "5.1"] },
    { "id": 4, "tasks": ["2.4", "2.5", "6.1"] },
    { "id": 5, "tasks": ["2.6", "2.7", "2.8", "6.2", "6.3", "7.1"] },
    { "id": 6, "tasks": ["6.4", "6.5", "7.2", "8", "9", "8.1", "9.1"] },
    { "id": 7, "tasks": ["7.3", "7.4", "10.1", "10.2", "10.3", "11.1", "10.1.1", "10.2.1", "11.1.1"] },
    { "id": 8, "tasks": ["10.4", "11.2", "11.3", "11.4", "12"] },
    { "id": 9, "tasks": ["11.5", "11.6", "11.7", "12.1", "13"] },
    { "id": 10, "tasks": ["13.1", "14.1", "14.2", "14.3", "14.4"] },
    { "id": 11, "tasks": ["14.5"] },
    { "id": 12, "tasks": ["14.6", "16.1", "16.3"] },
    { "id": 13, "tasks": ["16.2", "17.1"] },
    { "id": 14, "tasks": ["17.2", "17.3", "17.4", "17.5", "17.6", "17.7", "17.8", "17.9", "17.10"] },
    { "id": 15, "tasks": ["18.1", "18.2", "18.3"] }
  ]
}
```
