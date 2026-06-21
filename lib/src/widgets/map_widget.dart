import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:latlong2/latlong.dart';

import '../config/map_widget_theme.dart';
import '../exceptions/exceptions.dart';
import '../flutter_maps_package_init.dart';
import '../interfaces/map_controller.dart' as pkg; // ignore: unused_import — kept for future use
import '../models/admin_unit.dart';
import '../models/bounding_box.dart';
import '../models/camera_position.dart';
import '../models/coordinates.dart';
import '../models/map_provider.dart'; // ignore: unused_import
import '../models/offline_region.dart';
import '../models/place.dart';
import 'admin_boundary_overlay.dart';
import 'default_controls.dart';
import 'region_selector_overlay.dart';
import 'trail_polyline_overlay.dart';

/// The main map widget that renders a live OSM tile map with optional overlays
/// and controls.
///
/// Before using [MapWidget], ensure [FlutterMapsPackage.initialize] has been
/// called. If the package is not initialized, [MapWidget] will display an
/// error message in place of the map.
///
/// ## Example
/// ```dart
/// MapWidget(
///   showZoomControls: true,
///   onMapTap: (coords) => print('Tapped: $coords'),
/// )
/// ```
class MapWidget extends StatefulWidget {
  /// Optional visual theme for the map's built-in controls.
  final MapWidgetTheme? theme;

  /// Custom builder for place markers.
  final Widget Function(BuildContext, Place)? markerBuilder;

  /// Style for the trail polyline overlay.
  final RoutePolylineStyle? routePolylineStyle;

  /// Style for the admin boundary overlay.
  final AdminBoundaryStyle? adminBoundaryStyle;

  /// Administrative boundary units to render as overlays.
  final List<AdminUnit>? adminUnits;

  /// Trail coordinates to render as a polyline overlay.
  final Trail? trail;

  /// Whether to show zoom-in and zoom-out buttons. Defaults to `true`.
  final bool showZoomControls;

  /// Whether to show the compass button. Defaults to `true`.
  final bool showCompassButton;

  /// Whether to show the location button. Defaults to `true`.
  final bool showLocationButton;

  /// Called with the tapped [Coordinates] when the user taps the map.
  final void Function(Coordinates)? onMapTap;

  /// Called with the new [CameraPosition] when the camera moves.
  final void Function(CameraPosition)? onCameraMove;

  /// When `true`, renders a [RegionSelectorOverlay].
  final bool regionSelectorMode;

  /// Called with the selected [BoundingBox] when the user confirms.
  final void Function(BoundingBox)? onRegionSelected;

  /// Explicit provider override. When set, the widget uses this provider
  /// instead of reading from [FlutterMapsPackage.controller].
  final MapProvider? provider;

  const MapWidget({
    super.key,
    this.provider,
    this.theme,
    this.markerBuilder,
    this.routePolylineStyle,
    this.adminBoundaryStyle,
    this.adminUnits,
    this.trail,
    this.showZoomControls = true,
    this.showCompassButton = true,
    this.showLocationButton = true,
    this.onMapTap,
    this.onCameraMove,
    this.regionSelectorMode = false,
    this.onRegionSelected,
  });

  @override
  State<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends State<MapWidget> {
  InitializationException? _initError;
  // ignore: unused_field
  pkg.MapController? _controller;

  // flutter_map controller for zoom/pan
  final _mapController = fm.MapController();
  double _zoom = 13.0;
  LatLng _center = const LatLng(27.7172, 85.3240); // Kathmandu default
  late MapProvider _currentProvider;

  @override
  void initState() {
    super.initState();
    _currentProvider = widget.provider ?? MapProvider.osm;
    try {
      _controller = FlutterMapsPackage.controller;
      if (widget.provider == null) {
        _currentProvider = _controller!.activeProvider;
      }
    } on InitializationException catch (e) {
      _initError = e;
    }
  }

  @override
  void didUpdateWidget(MapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.provider != null && widget.provider != _currentProvider) {
      setState(() => _currentProvider = widget.provider!);
    }
  }

  void _zoomIn() {
    setState(() {
      _zoom = (_zoom + 1).clamp(0.0, 22.0);
      _mapController.move(_center, _zoom);
    });
  }

  void _zoomOut() {
    setState(() {
      _zoom = (_zoom - 1).clamp(0.0, 22.0);
      _mapController.move(_center, _zoom);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_initError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            _initError!.message,
            style: const TextStyle(color: Colors.red),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final effectiveTheme = widget.theme ?? MapWidgetTheme.defaults;

    return Stack(
      children: [
        // 1. Live OSM tile map via flutter_map
        _buildProviderMap(),

        // 2. Trail polyline overlay
        if (widget.trail != null)
          TrailPolylineOverlay(
            trail: widget.trail!,
            style: widget.routePolylineStyle ?? RoutePolylineStyle.defaults,
          ),

        // 3. Admin boundary overlay
        if (widget.adminUnits != null && widget.adminUnits!.isNotEmpty)
          AdminBoundaryOverlay(
            units: widget.adminUnits!,
            style: widget.adminBoundaryStyle ?? AdminBoundaryStyle.defaults,
          ),

        // 4. Region selector overlay
        if (widget.regionSelectorMode)
          RegionSelectorOverlay(
            onRegionSelected: widget.onRegionSelected ?? (_) {},
            onCancel: () => setState(() {}),
          ),

        // 5. Default map controls (top-right)
        Positioned(
          top: 16,
          right: 16,
          child: DefaultControls(
            theme: effectiveTheme,
            showZoomControls: widget.showZoomControls,
            showCompassButton: widget.showCompassButton,
            showLocationButton: widget.showLocationButton,
            onZoomIn: _zoomIn,
            onZoomOut: _zoomOut,
          ),
        ),
      ],
    );
  }

  Widget _buildProviderMap() {
    // Determine which tile server to use based on active provider
    final isGoogle = _currentProvider == MapProvider.googleMaps;

    // Build trail polylines for flutter_map if a trail is provided
    final polylines = <fm.Polyline>[];
    if (widget.trail != null && widget.trail!.isNotEmpty) {
      final style = widget.routePolylineStyle ?? RoutePolylineStyle.defaults;
      polylines.add(fm.Polyline(
        points: widget.trail!
            .map((c) => LatLng(c.latitude, c.longitude))
            .toList(),
        color: style.strokeColor,
        strokeWidth: style.strokeWidth,
      ));
    }

    return fm.FlutterMap(
      mapController: _mapController,
      options: fm.MapOptions(
        initialCenter: _center,
        initialZoom: _zoom,
        onTap: (tapPosition, point) {
          widget.onMapTap
              ?.call(Coordinates(point.latitude, point.longitude));
        },
        onPositionChanged: (position, hasGesture) {
          _center = position.center;
          _zoom = position.zoom;
          if (hasGesture) {
            widget.onCameraMove?.call(CameraPosition(
              center: Coordinates(
                _center.latitude,
                _center.longitude,
              ),
              zoom: _zoom,
            ));
          }
        },
      ),
      children: [
        // Tile layer — OSM or Google Maps hybrid
        if (isGoogle) ...[
          fm.TileLayer(
            urlTemplate:
                'https://mt0.google.com/vt/lyrs=m&x={x}&y={y}&z={z}',
            userAgentPackageName: 'com.example.flutter_maps_package',
            maxZoom: 22,
          ),
        ] else ...[
          fm.TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.flutter_maps_package',
            maxZoom: 22,
          ),
          const fm.SimpleAttributionWidget(
            source: Text('© OpenStreetMap contributors'),
          ),
        ],
        // Trail polyline layer
        if (polylines.isNotEmpty)
          fm.PolylineLayer(polylines: polylines),
      ],
    );
  }

  /// Returns a marker widget for [place].
  // ignore: unused_element
  Widget _buildMarker(BuildContext context, Place place) {
    try {
      final custom = widget.markerBuilder?.call(context, place);
      if (custom != null) return custom;
    } catch (e) {
      debugPrint('[MapWidget] markerBuilder threw: $e');
    }
    return const Icon(Icons.location_pin, color: Colors.red, size: 36);
  }
}
