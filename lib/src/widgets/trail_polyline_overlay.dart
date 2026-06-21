import 'package:flutter/material.dart';
import '../config/map_widget_theme.dart';
import '../models/offline_region.dart';

/// A CustomPainter that draws a polyline trail on a canvas.
class _TrailPainter extends CustomPainter {
  final Trail trail;
  final RoutePolylineStyle style;
  // Bounding box of the viewport (for coordinate → pixel conversion)
  final double minLat, maxLat, minLng, maxLng;

  _TrailPainter({
    required this.trail,
    required this.style,
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (trail.length < 2) return;

    final paint = Paint()
      ..color = style.strokeColor
      ..strokeWidth = style.strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    bool first = true;
    for (final coord in trail) {
      // Convert lat/lng to canvas pixel
      final x = (coord.longitude - minLng) / (maxLng - minLng) * size.width;
      final y = (maxLat - coord.latitude) / (maxLat - minLat) * size.height;
      if (first) {
        path.moveTo(x, y);
        first = false;
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_TrailPainter oldDelegate) =>
      oldDelegate.trail != trail || oldDelegate.style != style;
}

/// Renders a trail coordinate list as a polyline using [CustomPaint].
///
/// This widget is intended to be stacked on top of the provider map widget
/// using a [Stack].
class TrailPolylineOverlay extends StatelessWidget {
  /// The ordered list of coordinates defining the trail.
  final Trail trail;

  /// The style for the polyline. Falls back to [RoutePolylineStyle.defaults].
  final RoutePolylineStyle style;

  /// The geographic bounds of the currently visible map viewport.
  /// Used to map lat/lng coordinates to canvas pixels.
  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;

  const TrailPolylineOverlay({
    super.key,
    required this.trail,
    RoutePolylineStyle? style,
    this.minLat = -90,
    this.maxLat = 90,
    this.minLng = -180,
    this.maxLng = 180,
  }) : style = style ?? RoutePolylineStyle.defaults;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TrailPainter(
        trail: trail,
        style: style,
        minLat: minLat,
        maxLat: maxLat,
        minLng: minLng,
        maxLng: maxLng,
      ),
      child: const SizedBox.expand(),
    );
  }
}
