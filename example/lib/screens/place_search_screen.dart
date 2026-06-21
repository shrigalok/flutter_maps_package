import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

class PlaceSearchScreen extends StatefulWidget {
  const PlaceSearchScreen({super.key});
  @override
  State<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends State<PlaceSearchScreen> {
  final _controller = TextEditingController();
  List<Place> _results = [];
  bool _loading = false;
  String? _error;

  Future<void> _search() async {
    final query = _controller.text.trim();
    if (query.isEmpty) return;
    setState(() { _loading = true; _error = null; _results = []; });
    try {
      final places = await FlutterMapsPackage.places.searchPlaces(query);
      setState(() { _results = places; _loading = false; });
      if (places.isEmpty) {
        setState(() => _error = 'No results found for "$query"');
      }
    } on MapServiceException catch (e) {
      setState(() { _error = e.message; _loading = false; });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Place Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Search places...',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _search, child: const Text('Search')),
              ],
            ),
          ),
          if (_loading) const CircularProgressIndicator(),
          if (_error != null) Padding(
            padding: const EdgeInsets.all(8),
            child: Text(_error!, style: const TextStyle(color: Colors.orange)),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _results.length,
              itemBuilder: (context, i) {
                final place = _results[i];
                return ListTile(
                  leading: const Icon(Icons.place),
                  title: Text(place.name),
                  subtitle: Text(place.address.isNotEmpty ? place.address : '${place.coordinates.latitude.toStringAsFixed(4)}, ${place.coordinates.longitude.toStringAsFixed(4)}'),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Selected: ${place.name}')),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
