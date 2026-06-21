import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

/// Demonstrates live customization of [MapWidget] appearance. (Task 17.8)
class WidgetThemeScreen extends StatefulWidget {
  const WidgetThemeScreen({super.key});
  @override
  State<WidgetThemeScreen> createState() => _WidgetThemeScreenState();
}

class _WidgetThemeScreenState extends State<WidgetThemeScreen> {
  double _buttonSize = 36.0;
  double _borderRadius = 0.0;
  double _strokeWidth = 4.0;
  bool _showZoom = true;
  bool _showCompass = true;
  bool _showLocation = true;
  Color _buttonColor = Colors.white;
  Color _strokeColor = Colors.blue;

  static final _trail = <Coordinates>[
    Coordinates(27.7172, 85.3240),
    Coordinates(27.7250, 85.3350),
    Coordinates(27.7350, 85.3450),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Widget Theme')),
      body: Column(
        children: [
          Expanded(
            child: MapWidget(
              theme: MapWidgetTheme(
                controlButtonColor: _buttonColor,
                controlButtonSize: _buttonSize,
                mapBorderRadius: _borderRadius,
              ),
              trail: _trail,
              routePolylineStyle: RoutePolylineStyle(
                strokeColor: _strokeColor,
                strokeWidth: _strokeWidth,
              ),
              showZoomControls: _showZoom,
              showCompassButton: _showCompass,
              showLocationButton: _showLocation,
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                _slider('Button Size', _buttonSize, 20, 60,
                    (v) => setState(() => _buttonSize = v)),
                _slider('Border Radius', _borderRadius, 0, 24,
                    (v) => setState(() => _borderRadius = v)),
                _slider('Stroke Width', _strokeWidth, 0.5, 20,
                    (v) => setState(() => _strokeWidth = v)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _colorRow('Button Color', _buttonColor,
                        (c) => setState(() => _buttonColor = c),
                        [Colors.white, Colors.grey, Colors.blue]),
                    _colorRow('Stroke Color', _strokeColor,
                        (c) => setState(() => _strokeColor = c),
                        [Colors.blue, Colors.red, Colors.orange]),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _check('Zoom', _showZoom,
                        (v) => setState(() => _showZoom = v)),
                    _check('Compass', _showCompass,
                        (v) => setState(() => _showCompass = v)),
                    _check('Location', _showLocation,
                        (v) => setState(() => _showLocation = v)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _slider(String label, double val, double min, double max,
      ValueChanged<double> cb) {
    return Row(children: [
      SizedBox(
          width: 100,
          child: Text(label, style: const TextStyle(fontSize: 12))),
      Expanded(child: Slider(value: val, min: min, max: max, onChanged: cb)),
      SizedBox(
          width: 42,
          child: Text(val.toStringAsFixed(1),
              style: const TextStyle(fontSize: 12))),
    ]);
  }

  Widget _colorRow(String label, Color current, ValueChanged<Color> cb,
      List<Color> opts) {
    return Column(children: [
      Text(label, style: const TextStyle(fontSize: 11)),
      Row(
          children: opts
              .map((c) => GestureDetector(
                    onTap: () => cb(c),
                    child: Container(
                      margin: const EdgeInsets.all(3),
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: current == c ? Colors.black : Colors.grey,
                          width: current == c ? 2 : 1,
                        ),
                      ),
                    ),
                  ))
              .toList()),
    ]);
  }

  Widget _check(String label, bool val, ValueChanged<bool> cb) {
    return Row(children: [
      Text(label, style: const TextStyle(fontSize: 12)),
      Checkbox(value: val, onChanged: (v) => cb(v ?? val)),
    ]);
  }
}
