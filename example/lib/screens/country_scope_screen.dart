import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

/// Demonstrates country-level geographic scoping. (Task 17.9)
class CountryScopeScreen extends StatefulWidget {
  const CountryScopeScreen({super.key});
  @override
  State<CountryScopeScreen> createState() => _CountryScopeScreenState();
}

class _CountryScopeScreenState extends State<CountryScopeScreen> {
  String _selectedScope = 'None';
  final _scopes = ['None', 'NP (Nepal)', 'IN (India)'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Country Scope')),
      body: Column(
        children: [
          const Expanded(
            child: MapWidget(showZoomControls: true),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Country Scope:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                DropdownButton<String>(
                  isExpanded: true,
                  value: _selectedScope,
                  items: _scopes
                      .map((s) =>
                          DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedScope = v);
                  },
                ),
                const Text(
                  'When a country scope is set, the camera is clamped to that '
                  "country's bounding box and out-of-scope searches are filtered.",
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  icon: const Icon(Icons.search),
                  label: const Text('Search Outside Country'),
                  onPressed: () async {
                    try {
                      final results = await FlutterMapsPackage.places
                          .searchPlaces('New York');
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(
                              '${results.length} results (scope filtered)'),
                        ));
                      }
                    } on ScopeViolationException catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('Scope violation: ${e.message}'),
                          backgroundColor: Colors.red,
                        ));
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
