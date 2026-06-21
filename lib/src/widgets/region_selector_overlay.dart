import 'package:flutter/material.dart';
import '../models/bounding_box.dart';
import '../models/coordinates.dart';

/// A [StatefulWidget] that renders a draggable/resizable bounding-box
/// selection UI on top of a map.
///
/// When the user taps **Confirm**, [onRegionSelected] is called with the
/// selected [BoundingBox]. Tapping **Cancel** calls [onCancel].
///
/// The overlay maps normalised fractional positions (0–1) within the widget
/// area to geographic coordinates defined by [minLat]/[maxLat] and
/// [minLng]/[maxLng].
///
/// Requirement 6.11
class RegionSelectorOverlay extends StatefulWidget {
  /// Called with the selected [BoundingBox] when the user confirms.
  final void Function(BoundingBox) onRegionSelected;

  /// Called when the user cancels the selection.
  final VoidCallback onCancel;

  /// Minimum latitude of the visible map extent (default -90).
  final double minLat;

  /// Maximum latitude of the visible map extent (default 90).
  final double maxLat;

  /// Minimum longitude of the visible map extent (default -180).
  final double minLng;

  /// Maximum longitude of the visible map extent (default 180).
  final double maxLng;

  const RegionSelectorOverlay({
    super.key,
    required this.onRegionSelected,
    required this.onCancel,
    this.minLat = -90,
    this.maxLat = 90,
    this.minLng = -180,
    this.maxLng = 180,
  });

  @override
  State<RegionSelectorOverlay> createState() => _RegionSelectorOverlayState();
}

class _RegionSelectorOverlayState extends State<RegionSelectorOverlay> {
  // Normalised fractional positions within the widget (0.0–1.0).
  double _left = 0.2;
  double _top = 0.2;
  double _right = 0.8;
  double _bottom = 0.8;

  /// Converts the current fractional selection to a [BoundingBox].
  ///
  /// Screen y increases downward, so the south-west latitude corresponds to
  /// the bottom edge and the north-east latitude to the top edge.
  BoundingBox _toBBox(Size size) {
    final sw = Coordinates(
      widget.maxLat - _bottom * (widget.maxLat - widget.minLat),
      widget.minLng + _left * (widget.maxLng - widget.minLng),
    );
    final ne = Coordinates(
      widget.maxLat - _top * (widget.maxLat - widget.minLat),
      widget.minLng + _right * (widget.maxLng - widget.minLng),
    );
    return BoundingBox(southwest: sw, northeast: ne);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final l = _left * w;
        final t = _top * h;
        final r = _right * w;
        final b = _bottom * h;

        return Stack(
          children: [
            // Semi-transparent dim over the entire overlay area.
            const ColoredBox(
              color: Color(0x44000000),
              child: SizedBox.expand(),
            ),

            // Draggable selection rectangle.
            Positioned(
              left: l,
              top: t,
              width: r - l,
              height: b - t,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    final dx = details.delta.dx / w;
                    final dy = details.delta.dy / h;
                    _left = (_left + dx).clamp(0.0, _right - 0.05);
                    _top = (_top + dy).clamp(0.0, _bottom - 0.05);
                    _right = (_right + dx).clamp(_left + 0.05, 1.0);
                    _bottom = (_bottom + dy).clamp(_top + 0.05, 1.0);
                  });
                },
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ),

            // Confirm and Cancel action buttons.
            Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () =>
                        widget.onRegionSelected(_toBBox(Size(w, h))),
                    child: const Text('Confirm'),
                  ),
                  const SizedBox(width: 16),
                  OutlinedButton(
                    onPressed: widget.onCancel,
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
