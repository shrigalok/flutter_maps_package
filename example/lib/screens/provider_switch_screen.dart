import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

class ProviderSwitchScreen extends StatefulWidget {
  const ProviderSwitchScreen({super.key});
  @override
  State<ProviderSwitchScreen> createState() => _ProviderSwitchScreenState();
}

class _ProviderSwitchScreenState extends State<ProviderSwitchScreen> {
  MapProvider _current = MapProvider.osm;
  String? _message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Provider Switch')),
      body: Column(
        children: [
          // MapWidget fills most of the screen
          Expanded(
            child: MapWidget(
              provider: _current,
              showZoomControls: true,
              onMapTap: (coords) => setState(() =>
                _message = 'Tapped: ${coords.latitude.toStringAsFixed(4)}, ${coords.longitude.toStringAsFixed(4)}'
              ),
            ),
          ),
          // Provider toggle
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (_message != null) Text(_message!),
                const SizedBox(height: 8),
                SegmentedButton<MapProvider>(
                  segments: const [
                    ButtonSegment(value: MapProvider.osm, label: Text('OSM'), icon: Icon(Icons.map)),
                    ButtonSegment(value: MapProvider.googleMaps, label: Text('Google'), icon: Icon(Icons.g_mobiledata)),
                  ],
                  selected: {_current},
                  onSelectionChanged: (selected) async {
                    final provider = selected.first;
                    try {
                      await FlutterMapsPackage.controller.setProvider(provider);
                      setState(() { _current = provider; _message = null; });
                    } on InitializationException catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.message)),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
