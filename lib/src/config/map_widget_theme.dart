import 'package:flutter/material.dart';

/// Visual theme configuration for the map widget's built-in controls.
class MapWidgetTheme {
  /// The background color of map control buttons (zoom, location, etc.).
  final Color? controlButtonColor;

  /// The size of map control buttons in logical pixels.
  final double? controlButtonSize;

  /// The border radius applied to the map widget container in logical pixels.
  final double? mapBorderRadius;

  /// The text style used for the map attribution label.
  final TextStyle? attributionTextStyle;

  const MapWidgetTheme({
    this.controlButtonColor,
    this.controlButtonSize,
    this.mapBorderRadius,
    this.attributionTextStyle,
  });

  /// Default [MapWidgetTheme] values used when no theme is provided.
  static const MapWidgetTheme defaults = MapWidgetTheme(
    controlButtonColor: Colors.white,
    controlButtonSize: 36.0,
    mapBorderRadius: 0.0,
    attributionTextStyle: TextStyle(fontSize: 10),
  );
}

/// Style configuration for route polylines rendered on the map.
class RoutePolylineStyle {
  /// The stroke color of the polyline.
  final Color strokeColor;

  /// The stroke width of the polyline in logical pixels, in [0.5, 20.0].
  final double strokeWidth;

  /// An optional dash pattern for the polyline (e.g. `[8, 4]` for dashes).
  ///
  /// `null` means a solid line.
  final List<double>? dashPattern;

  const RoutePolylineStyle({
    required this.strokeColor,
    required this.strokeWidth,
    this.dashPattern,
  });

  /// Default [RoutePolylineStyle] values.
  static const RoutePolylineStyle defaults = RoutePolylineStyle(
    strokeColor: Colors.blue,
    strokeWidth: 4.0,
  );
}

/// Style configuration for administrative boundary overlays on the map.
class AdminBoundaryStyle {
  /// The stroke color of the boundary outline.
  final Color strokeColor;

  /// The stroke width of the boundary outline in logical pixels, in [0.5, 10.0].
  final double strokeWidth;

  /// The fill color for the boundary area.
  final Color fillColor;

  /// The opacity of the fill color, in [0.0, 1.0].
  final double fillOpacity;

  const AdminBoundaryStyle({
    required this.strokeColor,
    required this.strokeWidth,
    required this.fillColor,
    required this.fillOpacity,
  });

  /// Default [AdminBoundaryStyle] values.
  static const AdminBoundaryStyle defaults = AdminBoundaryStyle(
    strokeColor: Colors.grey,
    strokeWidth: 1.0,
    fillColor: Colors.grey,
    fillOpacity: 0.15,
  );
}
