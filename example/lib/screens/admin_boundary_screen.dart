import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

/// Demonstrates admin boundary loading, overlay rendering, and scoping. (Task 17.10)
class AdminBoundaryScreen extends StatefulWidget {
  const AdminBoundaryScreen({super.key});
  @override
  State<AdminBoundaryScreen> createState() => _AdminBoundaryScreenState();
}

class _AdminBoundaryScreenState extends State<AdminBoundaryScreen> {
  final _countryCtrl = TextEditingController(text: 'NP');
  AdminLevel _level = AdminLevel.province;
  List<AdminUnit> _units = [];
  AdminUnit? _activeFilter;
  bool _loading = false;
  String? _error;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final units = await FlutterMapsPackage.adminBoundaries.getAdminUnits(
        _countryCtrl.text.trim().toUpperCase(),
        _level,
      );
      setState(() {
        _units = units;
        _loading = false;
      });
      if (units.isEmpty) {
        setState(() => _error = 'No data for ${_countryCtrl.text}');
      }
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Error: $e';
      });
    }
  }

  Future<void> _setFilter(AdminUnit? unit) async {
    await FlutterMapsPackage.controller.setAdminFilter(unit);
    setState(() => _activeFilter = unit);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(unit != null
            ? 'Filtered to: ${unit.name}'
            : 'Filter cleared'),
      ));
    }
  }

  @override
  void dispose() {
    _countryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Boundaries'),
        actions: [
          if (_activeFilter != null)
            TextButton(
              onPressed: () => _setFilter(null),
              child: const Text('Clear Filter',
                  style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 2,
            child: MapWidget(
              adminUnits: _units,
              showZoomControls: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _countryCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Country Code (e.g. NP)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<AdminLevel>(
                      value: _level,
                      items: AdminLevel.values
                          .map((l) => DropdownMenuItem(
                              value: l, child: Text(l.name)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _level = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _load,
                    child: const Text('Load Boundaries'),
                  ),
                ),
                if (_loading) const LinearProgressIndicator(),
                if (_error != null)
                  Text(_error!,
                      style: const TextStyle(color: Colors.orange)),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: _units.isEmpty
                ? const Center(child: Text('No units loaded'))
                : ListView.builder(
                    itemCount: _units.length,
                    itemBuilder: (_, i) {
                      final u = _units[i];
                      return ListTile(
                        leading: Icon(Icons.apartment,
                            color: _activeFilter?.id == u.id
                                ? Colors.blue
                                : Colors.grey),
                        title: Text(u.name),
                        subtitle: Text(
                            '${u.level.name} • parent: ${u.parentId.isEmpty ? "—" : u.parentId}'),
                        onTap: () => _setFilter(u),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
