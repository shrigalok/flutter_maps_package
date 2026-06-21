/// flutter_maps_package
///
/// A unified Flutter map package supporting both Google Maps and OpenStreetMap
/// (OSM) with offline tile caching, region downloads, trail-based downloads,
/// and administrative boundary scoping.
///
/// ## Getting Started
///
/// ```dart
/// await FlutterMapsPackage.initialize(
///   config: PackageConfig(
///     googleMapsApiKey: 'YOUR_API_KEY',
///     defaultProvider: MapProvider.osm,
///   ),
/// );
/// ```
library flutter_maps_package;

// Models
export 'src/models/map_provider.dart';
export 'src/models/coordinates.dart';
export 'src/models/bounding_box.dart';
export 'src/models/place.dart';
export 'src/models/route.dart';
export 'src/models/camera_position.dart';
export 'src/models/offline_region.dart';
export 'src/models/download_task.dart';
export 'src/models/admin_unit.dart';
export 'src/models/cache_stats.dart';

// Config
export 'src/config/map_widget_theme.dart';
export 'src/config/package_config.dart';

// Cache
export 'src/cache/tile_key.dart';
export 'src/cache/tile_cache.dart' show TileCache;
export 'src/cache/tile_cache_entry.dart';

// Exceptions
export 'src/exceptions/exceptions.dart';

// Interfaces
export 'src/interfaces/map_provider_adapter.dart';
export 'src/interfaces/map_controller.dart';
export 'src/interfaces/places_service.dart';
export 'src/interfaces/routing_service.dart';
export 'src/interfaces/admin_boundary_service.dart';

// Widgets
export 'src/widgets/map_widget.dart';

// Package entry-point
export 'src/flutter_maps_package_init.dart';
