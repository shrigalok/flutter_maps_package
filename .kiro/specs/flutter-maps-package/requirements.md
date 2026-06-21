# Requirements Document

## Introduction

A Flutter package (`flutter_maps_package`) that provides a unified map interface supporting both Google Maps and OpenStreetMaps (OSM). The package allows developers to integrate interactive maps with full online feature parity (places search, routing, directions) and robust offline support through OSM tile caching and pre-downloadable map regions. Developers can configure the map provider, cache limits, API keys, and UI widget appearance at startup and runtime.

## Glossary

- **Package**: The `flutter_maps_package` Flutter library being built.
- **Developer**: The app developer integrating the Package into their Flutter application.
- **End_User**: The human user of the Flutter app that uses the Package.
- **MapWidget**: The Flutter widget exported by the Package that renders the map.
- **MapController**: The programmatic interface used by the Developer to control map state, provider, and features.
- **MapProvider**: The selected map tile and data provider; either `GoogleMaps` or `OSM`.
- **GoogleMaps**: Google Maps platform, providing online tiles, places, routing, and directions via Google APIs.
- **OSM**: OpenStreetMap, providing open-source map tiles and data; the only provider supported in offline mode.
- **TileCache**: The local on-device storage of OSM map tiles for offline use.
- **CacheTTL**: The developer-configured time-to-live duration after which cached tiles are considered stale.
- **CacheMaxSize**: The developer-configured maximum disk space allocated to the TileCache; defaults to 1,073,741,824 bytes (1 GB).
- **OfflineRegion**: A rectangular geographic area defined by bounding coordinates that has been pre-downloaded for offline use.
- **Trail**: A sequence of geographic coordinates representing a route or path (e.g., hiking trail) used to derive an OfflineRegion.
- **BoundingBox**: An axis-aligned rectangle defined by southwest and northeast coordinate pairs representing a geographic area.
- **PlacesService**: The component of the Package that handles place search queries.
- **RoutingService**: The component of the Package that computes routes and directions between coordinates.
- **PackageConfig**: The developer-provided configuration object passed at Package initialization containing API keys, default provider, cache settings, widget defaults, and optional country scope.
- **CountryScope**: A configuration value containing an ISO 3166-1 alpha-2 country code used to restrict Package operations to a specific country's geographic extent.
- **AdminLevel**: An enumeration of supported administrative subdivision levels: `province`, `district`, `municipality`, and `localArea`.
- **AdminUnit**: A geographic administrative unit returned by `AdminBoundaryService`, containing an identifier, name, level, parent identifier, and bounding box.
- **AdminBoundaryService**: The component of the Package that retrieves administrative boundary data for a given country and level.
- **ScopeViolationException**: An exception thrown when a coordinate supplied to a Package operation falls outside the configured `CountryScope` or active `AdminUnit` boundary.

---

## Requirements

### Requirement 1: Package Initialization and Configuration

**User Story:** As a Developer, I want to configure the Package at startup with API keys and default settings, so that I can control package behavior without modifying it throughout the app.

#### Acceptance Criteria

1. THE Package SHALL expose a `PackageConfig` class that accepts a Google Maps API key, a default `MapProvider`, a `CacheTTL`, and a `CacheMaxSize`.
2. WHEN the Developer calls `FlutterMapsPackage.initialize(config: PackageConfig)`, THE Package SHALL apply all provided settings before any MapWidget is rendered.
3. IF the Developer does not provide a Google Maps API key and the default `MapProvider` is `GoogleMaps`, THEN THE Package SHALL throw an `InitializationException` whose message indicates that a Google Maps API key is required when using the GoogleMaps provider.
4. WHERE the Developer does not specify a `CacheMaxSize`, THE Package SHALL default the `CacheMaxSize` to 1,073,741,824 bytes (1 GB).
5. WHERE the Developer does not specify a `CacheTTL`, THE Package SHALL default the `CacheTTL` to 30 days (2,592,000 seconds).
6. THE `PackageConfig` SHALL validate that `CacheMaxSize` is a positive integer in the range 1–10,737,418,240 bytes and that `CacheTTL` is a positive duration in the range 1 second–365 days.
7. IF either `CacheMaxSize` or `CacheTTL` is outside its valid range, THEN THE Package SHALL throw an `InitializationException` whose message identifies the invalid field and its valid range.
8. IF `FlutterMapsPackage.initialize` is called when the Package is already initialized, THEN THE Package SHALL throw an `InitializationException` whose message indicates that the Package has already been initialized.
9. IF a MapWidget is rendered before `FlutterMapsPackage.initialize` has completed successfully, THEN THE Package SHALL throw an `InitializationException` whose message indicates that the Package must be initialized before use.

---

### Requirement 2: Map Provider Selection

**User Story:** As a Developer, I want to choose between Google Maps and OpenStreetMaps as the map provider, so that I can match the provider to my app's licensing and offline requirements.

#### Acceptance Criteria

1. WHEN the Developer calls `MapController.setProvider(provider)`, THE `MapController` SHALL switch the active provider to the specified `MapProvider` value and the MapWidget SHALL re-render using tiles from the new provider.
2. WHEN the Developer sets the `MapProvider` to `GoogleMaps`, THE MapWidget SHALL render tiles and data from Google Maps.
3. WHEN the Developer sets the `MapProvider` to `OSM`, THE MapWidget SHALL render tiles and data from OpenStreetMaps.
4. WHILE the device is in offline mode, THE Package SHALL restrict the available `MapProvider` to `OSM` only.
5. WHILE the device is in offline mode, IF the Developer calls `setProvider(GoogleMaps)`, THEN THE Package SHALL log a warning message indicating that GoogleMaps is unavailable offline and retain `OSM` as the active provider without changing any map state.
6. WHERE the Developer specifies a default `MapProvider` in `PackageConfig`, THE Package SHALL set the active provider to that value when `FlutterMapsPackage.initialize` completes.
7. IF `MapController.setProvider` is called before `FlutterMapsPackage.initialize` has completed, THEN THE Package SHALL throw an `InitializationException` and leave the provider state unchanged.
8. THE MapWidget SHALL not render any map tiles until `FlutterMapsPackage.initialize` has completed successfully and a `MapProvider` is set.

---

### Requirement 3: Online Map Features — Google Maps

**User Story:** As a Developer, I want access to Google Maps features including place search, routing, and directions, so that I can build full-featured navigation experiences using Google's data.

#### Acceptance Criteria

1. WHEN the Developer calls `PlacesService.searchPlaces(query: String, provider: GoogleMaps)`, THE PlacesService SHALL return a list of `Place` objects containing name, address, and coordinates sourced from the Google Places API; IF the query returns no results, THE PlacesService SHALL return an empty list without throwing an exception.
2. WHEN the Developer calls `RoutingService.getRoute(origin: Coordinates, destination: Coordinates, provider: GoogleMaps)` and a valid route exists, THE RoutingService SHALL return a `Route` object containing an ordered list of coordinates, total distance in meters, and total duration in seconds sourced from the Google Directions API.
3. IF `RoutingService.getRoute` is called with `provider: GoogleMaps` and no route can be found between the given coordinates, THEN THE RoutingService SHALL throw a `NoRouteFoundException` with a message indicating the origin and destination.
4. WHEN the Developer calls `RoutingService.getDirections(route: Route, provider: GoogleMaps)`, THE RoutingService SHALL return an ordered list of `DirectionStep` objects each containing instruction text, distance in meters, and duration in seconds.
5. IF the Google Maps API returns an HTTP error response or a network or transport failure occurs, THEN THE Package SHALL throw a `MapServiceException` containing the HTTP status code (or 0 for non-HTTP failures) and the provider error message.
6. WHILE the MapWidget is active with `MapProvider` set to `GoogleMaps`, THE MapWidget SHALL display zoom-in, zoom-out, compass, and current-location controls where platform location permissions are granted; WHERE location permission has been denied, THE MapWidget SHALL hide the current-location control.

---

### Requirement 4: Online Map Features — OpenStreetMaps

**User Story:** As a Developer, I want access to OpenStreetMaps features equivalent to Google Maps, so that I can build full-featured navigation experiences using open-source data.

#### Acceptance Criteria

1. WHEN the Developer calls `PlacesService.searchPlaces(query: String, provider: OSM)`, THE PlacesService SHALL return a list of `Place` objects containing name, address, and coordinates sourced from the Nominatim geocoding API; IF the query returns no results, THE PlacesService SHALL return an empty list without throwing an exception.
2. WHEN the Developer calls `RoutingService.getRoute(origin: Coordinates, destination: Coordinates, provider: OSM)` and a valid route exists, THE RoutingService SHALL return a `Route` object containing an ordered list of coordinates, total distance in meters, and total duration in seconds sourced from the OSRM routing API.
3. IF `RoutingService.getRoute` is called with `provider: OSM` and no route can be found between the given coordinates, THEN THE RoutingService SHALL throw a `NoRouteFoundException` with a message indicating the origin and destination.
4. WHEN the Developer calls `RoutingService.getDirections(route: Route, provider: OSM)`, THE RoutingService SHALL return an ordered list of `DirectionStep` objects each containing instruction text, distance in meters, and duration in seconds.
5. IF the OSM API returns an HTTP error response or a network or transport failure occurs, THEN THE Package SHALL throw a `MapServiceException` containing the HTTP status code (or 0 for non-HTTP failures) and the provider error message.
6. WHILE the MapWidget is active with `MapProvider` set to `OSM`, THE MapWidget SHALL display zoom-in, zoom-out, compass, and current-location controls where platform location permissions are granted; WHERE location permission has been denied, THE MapWidget SHALL hide the current-location control.
7. IF `RoutingService.getRoute` or `RoutingService.getDirections` does not receive a response within 30 seconds, THEN THE Package SHALL throw a `MapServiceException` with status code 0 and a message indicating a request timeout.

---

### Requirement 5: Offline Tile Caching

**User Story:** As a Developer, I want OSM tiles to be cached on-device for a configurable period and size, so that previously viewed map areas remain accessible when the device is offline.

#### Acceptance Criteria

1. WHEN a map tile fetch completes while the device is online and `MapProvider` is `OSM`, THE TileCache SHALL store the fetched tile to local storage before the tile is rendered.
2. WHEN a tile is requested and a valid cached copy exists with an age less than or equal to the `CacheTTL` (minimum 60 seconds, maximum 2,592,000 seconds), THE Package SHALL serve the tile from the TileCache without making a network request.
3. WHEN a tile is requested and the cached copy has exceeded the `CacheTTL`, THE Package SHALL attempt to refresh the tile from the network within 30 seconds; IF the network is unavailable or the refresh times out, THEN THE Package SHALL serve the stale tile and invoke the `CacheStaleCallback` with the tile coordinates and the age of the stale tile in seconds.
4. WHEN the TileCache size would exceed `CacheMaxSize` after adding a new tile, THE Package SHALL evict the least-recently-used tiles until sufficient space exists, then store the new tile.
5. THE `MapController` SHALL expose a `clearCache()` method that removes all tiles from the TileCache and returns the number of bytes freed as an integer; WHEN the TileCache is already empty, `clearCache()` SHALL return 0.
6. THE `MapController` SHALL expose a `getCacheStats()` method that returns current cache size in bytes, tile count, and oldest tile timestamp expressed in UTC ISO 8601 format.
7. THE `PackageConfig` SHALL accept a `CacheMaxSize` in the range 1,048,576–2,147,483,648 bytes; WHERE the Developer does not specify `CacheMaxSize`, THE Package SHALL default it to 1,073,741,824 bytes (1 GB).

---

### Requirement 6: Offline Region Download

**User Story:** As a Developer, I want to allow downloading a rectangular map region by bounding coordinates, so that the End_User can access that area fully offline.

#### Acceptance Criteria

1. THE `MapController` SHALL expose a `downloadRegion(boundingBox: BoundingBox, minZoom: int, maxZoom: int)` method that initiates download of all OSM tiles within the BoundingBox for the specified zoom range; IF `minZoom` or `maxZoom` is outside the range 0–22, or if `minZoom` > `maxZoom`, THEN THE Package SHALL throw an `ArgumentError` with a message identifying the invalid parameter.
2. WHEN `downloadRegion` is called with valid parameters, THE Package SHALL return a `DownloadTask` object that emits progress events as a stream of `DownloadProgress` values containing downloaded tile count, total tile count, and percentage complete as an integer in the range 0–100.
3. WHEN all tiles in a `downloadRegion` call are saved successfully, THE Package SHALL emit a `DownloadComplete` event on the `DownloadTask` stream and persist the OfflineRegion metadata to local storage.
4. IF emitting `DownloadComplete` or persisting OfflineRegion metadata fails, THEN THE Package SHALL retry up to 3 times with a 1-second delay between attempts; IF all 3 retries fail, THEN THE Package SHALL emit a `DownloadError` event with a message indicating the failure reason.
5. IF the estimated total size of tiles to be downloaded would cause the TileCache to exceed `CacheMaxSize`, THEN THE Package SHALL emit a `DownloadError` event before downloading begins, with a message stating the estimated download size and the current `CacheMaxSize` limit.
6. IF a network failure occurs during an active `downloadRegion` download, THEN THE Package SHALL emit a `DownloadError` event, preserve all tiles already downloaded to the TileCache, and leave any partially completed OfflineRegion metadata unpersisted.
7. THE `MapController` SHALL expose a `listOfflineRegions()` method that returns a list of persisted `OfflineRegion` objects each containing the BoundingBox, zoom range, total size in bytes, and download timestamp.
8. THE `MapController` SHALL expose a `deleteOfflineRegion(regionId: String)` method that removes all tiles and metadata for the specified OfflineRegion and returns the bytes freed; IF the `regionId` does not match any persisted OfflineRegion, THEN THE Package SHALL throw an `ArgumentError` with a message indicating the unknown region identifier.
9. WHILE the device is offline and the End_User views a map area covered by a downloaded OfflineRegion, THE Package SHALL serve all tiles from the TileCache without making network requests.
10. WHILE the device is online and a requested tile exists in the TileCache within the `CacheTTL`, THE Package SHALL serve the tile from the TileCache rather than fetching it from the network.
11. THE MapWidget SHALL expose a `regionSelector` UI mode that displays a draggable and resizable BoundingBox overlay on the map; WHEN the End_User confirms the selection, THE MapWidget SHALL invoke the Developer-provided callback with the selected BoundingBox as the argument.

---

### Requirement 7: Trail-Based Offline Map Download

**User Story:** As a Developer, I want to download map data for a geographic area surrounding a trail defined by coordinates, so that End_Users can navigate trails fully offline.

#### Acceptance Criteria

1. THE `MapController` SHALL expose a `downloadTrailRegion(trail: Trail, bufferMeters: double, minZoom: int, maxZoom: int)` method where `Trail` is a non-empty list of `Coordinates` objects.
2. WHEN `downloadTrailRegion` is called with a valid `Trail` and `bufferMeters`, THE Package SHALL compute a BoundingBox that encompasses all trail coordinates expanded by `bufferMeters` on each side, then initiate a `downloadRegion` call with that BoundingBox and the provided zoom range.
3. WHEN the trail region download completes, THE Package SHALL persist the OfflineRegion with the original `Trail` coordinate list attached; WHERE the Developer provides a non-empty `trailName` string, THE Package SHALL include it in the persisted metadata.
4. THE `MapController` SHALL expose a `listTrailRegions()` method that returns only OfflineRegion objects that were created via `downloadTrailRegion`; regions created via `downloadRegion` SHALL NOT appear in this list.
5. WHERE the Developer provides a `Trail` to the `MapWidget`, THE MapWidget SHALL render the trail coordinates as a polyline overlay on the map.
6. IF the `bufferMeters` value is less than or equal to zero, THEN THE Package SHALL throw an `ArgumentError` with a message indicating that `bufferMeters` must be a positive value.
7. IF the `Trail` list is empty, THEN THE Package SHALL throw an `ArgumentError` with a message indicating that the trail must contain at least one coordinate.
8. IF `minZoom` or `maxZoom` is outside the range 0–22, or if `minZoom` > `maxZoom`, THEN THE Package SHALL throw an `ArgumentError` with a message identifying the invalid zoom parameter.
9. IF `downloadTrailRegion` fails after initiating the underlying `downloadRegion` call, THE Package SHALL propagate the `DownloadError` event from the underlying `DownloadTask` stream without modification.

---

### Requirement 8: Customizable Map Widgets

**User Story:** As a Developer, I want to customize the map widget's appearance and controls, so that the map integrates with my app's design system.

#### Acceptance Criteria

1. THE `MapWidget` SHALL accept an optional `MapWidgetTheme` parameter containing properties for control button colors, control button size, map border radius, and attribution text style; WHERE `MapWidgetTheme` is not provided, THE MapWidget SHALL render with default theme values.
2. THE `MapWidget` SHALL accept an optional `markerBuilder` callback of type `Widget Function(BuildContext, Place)` that the Package calls to render each place marker; WHERE `markerBuilder` is null or returns null, THE MapWidget SHALL render a default marker widget; IF `markerBuilder` throws an exception, THE MapWidget SHALL catch the exception, log a warning, and render the default marker widget.
3. THE `MapWidget` SHALL accept an optional `routePolylineStyle` parameter containing stroke color, stroke width (in logical pixels, minimum 0.5, maximum 20.0), and dash pattern for rendering route overlays; WHERE `routePolylineStyle` is not provided, THE MapWidget SHALL render route overlays with default style values.
4. THE `MapWidget` SHALL accept optional boolean flags `showZoomControls`, `showCompassButton`, and `showLocationButton` that individually show or hide the corresponding default controls; WHERE a flag is not provided, THE MapWidget SHALL default each flag to `true`.
5. IF `showZoomControls` is `false`, THEN THE MapWidget SHALL hide the default zoom-in and zoom-out control buttons.
6. IF `showCompassButton` is `false`, THEN THE MapWidget SHALL hide the default compass button.
7. IF `showLocationButton` is `false`, THEN THE MapWidget SHALL hide the default current-location button.
8. THE `MapWidget` SHALL accept an optional `onMapTap` callback of type `void Function(Coordinates)?` that, when non-null, is invoked with the tapped map coordinates when the End_User taps the map; WHERE `onMapTap` is null, THE MapWidget SHALL perform no action on tap.
9. THE `MapWidget` SHALL accept an optional `onCameraMove` callback of type `void Function(CameraPosition)?` that, when non-null, is invoked with the updated camera position as the End_User pans or zooms the map; WHERE `onCameraMove` is null, THE MapWidget SHALL perform no action on camera movement.

---

### Requirement 9: Data Model Consistency Across Providers

**User Story:** As a Developer, I want the Package to return consistent data types regardless of which provider is active, so that I can write provider-agnostic application code.

#### Acceptance Criteria

1. THE PlacesService SHALL return `Place` objects with fields `id` (String), `name` (String), `address` (String), `coordinates` (Coordinates), and `provider` (MapProvider) regardless of whether `GoogleMaps` or `OSM` is the active provider; WHERE a provider cannot supply a value for a String field, THE Package SHALL set that field to an empty string rather than null.
2. THE RoutingService SHALL return `Route` objects with fields `id` (String), `segments` (List\<RouteSegment\>), `totalDistanceMeters` (double), `totalDurationSeconds` (double), and `provider` (MapProvider) regardless of whether `GoogleMaps` or `OSM` is the active provider; WHERE a provider cannot supply a value for a numeric field, THE Package SHALL set that field to 0 rather than null.
3. THE Package SHALL expose a `Coordinates` model with `latitude` (double, range −90 to 90) and `longitude` (double, range −180 to 180) fields used consistently across all APIs.
4. WHEN a `Place` object returned by `PlacesService.searchPlaces` is serialized to JSON and deserialized back, THE resulting `Place` SHALL be equal to the original, with double fields considered equal within a tolerance of 1×10⁻⁹.
5. WHEN a `Route` object returned by `RoutingService.getRoute` is serialized to JSON and deserialized back, THE resulting `Route` SHALL be equal to the original, with double fields considered equal within a tolerance of 1×10⁻⁹.

---

### Requirement 10: Developer Documentation

**User Story:** As a Developer, I want comprehensive documentation covering setup, configuration, and all Package features, so that I can integrate the Package correctly without consulting source code.

#### Acceptance Criteria

1. THE Package SHALL include a `README.md` file containing installation instructions, a quick-start code example that runs without additional configuration steps beyond those listed in the README, and links to full API documentation.
2. THE Package SHALL include a `CHANGELOG.md` file where each published version entry contains a version identifier, a summary of breaking changes, and a summary of new features.
3. THE Package SHALL include Dart doc comments on every public class, method, and property following the `dart doc` format such that running `dart doc` generates complete API documentation with zero warnings.
4. THE Package SHALL include at least one executable example Flutter app in the `example/` directory that invokes and reaches a visible result state for provider switching, offline region download, trail region download, and custom widget theming with at least two distinct configurable visual properties.
5. IF a public method explicitly throws or re-throws an exception type, THEN THE Package SHALL document that exception type and the conditions under which it is thrown in the method's Dart doc comment.

---

### Requirement 11: Country and Administrative Boundary Scoping

**User Story:** As a Developer, I want to restrict the Package to operate within a specific country and its administrative subdivisions, so that my app only exposes map data, place search, and routing within that geographic scope.

#### Acceptance Criteria

1. THE `PackageConfig` SHALL accept an optional `scopeCountry` parameter of type `CountryScope` containing a required ISO 3166-1 alpha-2 country code (e.g., `"NP"` for Nepal) and an optional list of `AdminLevel` filter values.
2. THE `PackageConfig` SHALL validate that the `scopeCountry` country code is a two-character uppercase string matching the ISO 3166-1 alpha-2 format; IF the value does not match, THEN THE Package SHALL throw an `InitializationException` whose message identifies the invalid country code.
3. WHERE the Developer provides a `scopeCountry` in `PackageConfig`, THE Package SHALL restrict all tile rendering, place search results, and routing computations to coordinates that fall within the axis-aligned BoundingBox of the specified country.
4. WHEN `PlacesService.searchPlaces` is called and `scopeCountry` is set, THE PlacesService SHALL append the country scope as a filter to all provider API requests and SHALL exclude any result whose coordinates fall outside the country's axis-aligned BoundingBox; IF all results are excluded by the scope filter, THE PlacesService SHALL return an empty list without throwing an exception.
5. WHEN `RoutingService.getRoute` is called and `scopeCountry` is set, IF any of the origin, destination, or intermediate waypoint coordinates fall outside the country's axis-aligned BoundingBox, THEN THE RoutingService SHALL throw a `ScopeViolationException` with a message identifying which coordinate is out of scope.
6. WHEN the End_User pans or zooms the MapWidget and `scopeCountry` is set, THE MapWidget SHALL clamp the camera viewport so that it does not extend beyond the country's axis-aligned BoundingBox and SHALL NOT request or render tiles outside that boundary.
7. THE Package SHALL expose an `AdminBoundaryService` with a `getAdminUnits(countryCode: String, level: AdminLevel)` method that returns a list of `AdminUnit` objects for the specified country and administrative level; valid `AdminLevel` values SHALL be the enumeration `province`, `district`, `municipality`, and `localArea`.
8. WHEN `AdminBoundaryService.getAdminUnits` is called with a valid `countryCode` and `AdminLevel`, THE `AdminBoundaryService` SHALL return a list of `AdminUnit` objects each containing `id` (String), `name` (String), `level` (AdminLevel), `parentId` (String, empty string if the unit has no parent), and `boundingBox` (BoundingBox).
9. WHEN `AdminBoundaryService.getAdminUnits` is called with a `countryCode` for which no boundary data is available, THE `AdminBoundaryService` SHALL return an empty list without throwing an exception.
10. IF `AdminBoundaryService.getAdminUnits` is called with an `AdminLevel` not supported for the specified country, THEN THE `AdminBoundaryService` SHALL return an empty list without throwing an exception.
11. WHEN the Developer calls `MapController.setAdminFilter(unit: AdminUnit)` with a non-null `AdminUnit`, THE Package SHALL restrict tile rendering, place search results, and routing computations to the `AdminUnit`'s BoundingBox for all subsequent operations until `setAdminFilter` is called again.
12. WHEN the Developer calls `MapController.setAdminFilter(null)`, THE Package SHALL revert the active geographic restriction to the `scopeCountry` BoundingBox if `scopeCountry` is set, or remove all geographic restrictions if `scopeCountry` is not set.
13. WHERE the Developer provides a non-empty `AdminUnit` list to the `MapWidget`, THE MapWidget SHALL render each unit's boundary as a non-interactive polygon overlay using a Developer-configurable `adminBoundaryStyle` containing stroke color, stroke width (minimum 0.5, maximum 10.0 logical pixels), and fill color with opacity in the range 0.0–1.0; WHERE `adminBoundaryStyle` is not provided, THE MapWidget SHALL render boundaries with default style values.
14. THE `MapController` SHALL expose a `downloadAdminRegion(unit: AdminUnit, minZoom: int, maxZoom: int)` method that initiates an offline tile download for the BoundingBox of the specified `AdminUnit`; IF `minZoom` or `maxZoom` is outside the range 0–22, or if `minZoom` > `maxZoom`, THEN THE Package SHALL throw an `ArgumentError` with a message identifying the invalid parameter; IF the estimated download size would cause the TileCache to exceed `CacheMaxSize`, THEN THE Package SHALL emit a `DownloadError` event before downloading begins with a message stating the estimated size and current limit.
15. WHERE the Developer does not provide a `scopeCountry` in `PackageConfig`, THE Package SHALL apply no geographic restriction and SHALL operate as specified in Requirements 1–10.
