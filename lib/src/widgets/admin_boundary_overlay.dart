import 'package:flutter/material.dart';
import '../config/map_widget_theme.dart';
import '../models/admin_unit.dart';

class _BoundaryPainter extends CustomPainter {
  final List<AdminUnit> units;
  final AdminBoundaryStyle style;
  final double minLat, maxLat, minLng, maxLng;

  _BoundaryPainter({
    required this.units,
    required this.style,
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = style.strokeColor
      ..strokeWidth = style.strokeWidth
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = style.fillColor.withValues(alpha: style.fillOpacity)
      ..style = PaintingStyle.fill;

    for (final unit in units) {
      final bbox = unit.boundingBox;
      // Approximate the bounding box as a rectangle
      final x1 =
          (bbox.southwest.longitude - minLng) / (maxLng - minLng) * size.width;
      final y1 =
          (maxLat - bbox.northeast.latitude) / (maxLat - minLat) * size.height;
      final x2 =
          (bbox.northeast.longitude - minLng) / (maxLng - minLng) * size.width;
      final y2 =
          (maxLat - bbox.southwest.latitude) / (maxLat - minLat) * size.height;

      final rect = Rect.fromLTRB(x1, y1, x2, y2);
      canvas.drawRect(rect, fillPaint);
      canvas.drawRect(rect, strokePaint);
    }
  }

  @override
  bool shouldRepaint(_BoundaryPainter old) =>
      old.units != units || old.style != style;
}

/// Non-interactive overlay rendering each [AdminUnit]'s bounding box as a
/// rectangle on top of the map using [CustomPaint].
class AdminBoundaryOverlay extends StatelessWidget {
  final List<AdminUnit> units;
  final AdminBoundaryStyle style;
  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;

  const AdminBoundaryOverlay({
    super.key,
    required this.units,
    AdminBoundaryStyle? style,
    this.minLat = -90,
    this.maxLat = 90,
    this.minLng = -180,
    this.maxLng = 180,
  }) : style = style ?? AdminBoundaryStyle.defaults;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BoundaryPainter(
        units: units,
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
