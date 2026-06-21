import 'package:flutter/material.dart';
import '../config/map_widget_theme.dart';

/// A widget that renders the map's built-in control buttons in a column
/// positioned at the top-right corner of the map.
///
/// Supports zoom in/out, compass, and location controls, each individually
/// toggleable via the show* flags.
class DefaultControls extends StatelessWidget {
  /// The visual theme applied to the control buttons.
  final MapWidgetTheme theme;

  /// Whether to show zoom-in and zoom-out buttons.
  final bool showZoomControls;

  /// Whether to show the compass button.
  final bool showCompassButton;

  /// Whether to show the location button.
  final bool showLocationButton;

  /// Whether location permission has been granted.
  ///
  /// The location button is only rendered when both [showLocationButton] and
  /// [locationPermissionGranted] are `true`.
  final bool locationPermissionGranted;

  /// Called when the zoom-in button is tapped.
  final VoidCallback? onZoomIn;

  /// Called when the zoom-out button is tapped.
  final VoidCallback? onZoomOut;

  /// Called when the compass button is tapped.
  final VoidCallback? onCompass;

  /// Called when the location button is tapped.
  final VoidCallback? onLocation;

  const DefaultControls({
    super.key,
    MapWidgetTheme? theme,
    this.showZoomControls = true,
    this.showCompassButton = true,
    this.showLocationButton = true,
    this.locationPermissionGranted = true,
    this.onZoomIn,
    this.onZoomOut,
    this.onCompass,
    this.onLocation,
  }) : theme = theme ?? MapWidgetTheme.defaults;

  @override
  Widget build(BuildContext context) {
    final buttonColor = theme.controlButtonColor ?? Colors.white;
    final buttonSize = theme.controlButtonSize ?? 36.0;

    final buttons = <Widget>[];

    if (showZoomControls) {
      buttons.add(_ControlButton(
        icon: Icons.add,
        onTap: onZoomIn,
        color: buttonColor,
        size: buttonSize,
      ));
      buttons.add(const SizedBox(height: 4));
      buttons.add(_ControlButton(
        icon: Icons.remove,
        onTap: onZoomOut,
        color: buttonColor,
        size: buttonSize,
      ));
    }

    if (showCompassButton) {
      if (buttons.isNotEmpty) buttons.add(const SizedBox(height: 4));
      buttons.add(_ControlButton(
        icon: Icons.explore,
        onTap: onCompass,
        color: buttonColor,
        size: buttonSize,
      ));
    }

    if (showLocationButton && locationPermissionGranted) {
      if (buttons.isNotEmpty) buttons.add(const SizedBox(height: 4));
      buttons.add(_ControlButton(
        icon: Icons.my_location,
        onTap: onLocation,
        color: buttonColor,
        size: buttonSize,
      ));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: buttons,
    );
  }
}

/// A single square icon button styled as a map control.
class _ControlButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final double size;

  const _ControlButton({
    required this.icon,
    required this.onTap,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: BoxConstraints.tight(Size(size, size)),
        icon: Icon(icon, size: size * 0.55),
        onPressed: onTap,
        tooltip: _tooltip,
      ),
    );
  }

  String? get _tooltip {
    switch (icon) {
      case Icons.add:
        return 'Zoom in';
      case Icons.remove:
        return 'Zoom out';
      case Icons.explore:
        return 'Compass';
      case Icons.my_location:
        return 'My location';
      default:
        return null;
    }
  }
}
