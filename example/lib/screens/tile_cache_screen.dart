import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

class TileCacheScreen extends StatefulWidget {
  const TileCacheScreen({super.key});
  @override
  State<TileCacheScreen> createState() => _TileCacheScreenState();
}

class _TileCacheScreenState extends State<TileCacheScreen> {
  CacheStats? _stats;
  bool _loading = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() { _loading = true; _message = null; });
    try {
      final stats = await FlutterMapsPackage.controller.getCacheStats();
      setState(() { _stats = stats; _loading = false; });
    } catch (e) {
      setState(() { _loading = false; _message = 'Error: $e'; });
    }
  }

  Future<void> _clearCache() async {
    setState(() { _loading = true; _message = null; });
    try {
      final freed = await FlutterMapsPackage.controller.clearCache();
      setState(() { _loading = false; _message = 'Freed ${(freed / 1024).toStringAsFixed(1)} KB'; });
      await _loadStats();
    } catch (e) {
      setState(() { _loading = false; _message = 'Error: $e'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tile Cache'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loading ? null : _loadStats, tooltip: 'Refresh Stats'),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_loading) const LinearProgressIndicator(),
            if (_message != null) Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_message!, style: const TextStyle(color: Colors.green)),
            ),
            if (_stats != null) Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Cache Statistics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(),
                  _statRow('Size', '${(_stats!.sizeBytes / 1024 / 1024).toStringAsFixed(2)} MB'),
                  _statRow('Tiles', '${_stats!.tileCount}'),
                  _statRow('Oldest tile', _stats!.oldestTileTimestamp.isNotEmpty ? _stats!.oldestTileTimestamp : 'N/A'),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              icon: const Icon(Icons.delete_forever),
              label: const Text('Clear Cache'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              onPressed: _loading ? null : _clearCache,
            ),
          ],
        ),
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(value),
        ],
      ),
    );
  }
}
