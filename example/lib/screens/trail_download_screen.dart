import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

/// Demonstrates trail-based offline region download. (Task 17.7)
class TrailDownloadScreen extends StatefulWidget {
  const TrailDownloadScreen({super.key});
  @override
  State<TrailDownloadScreen> createState() => _TrailDownloadScreenState();
}

class _TrailDownloadScreenState extends State<TrailDownloadScreen> {
  static final _trail = <Coordinates>[
    Coordinates(27.7172, 85.3240),
    Coordinates(27.7200, 85.3300),
    Coordinates(27.7250, 85.3350),
    Coordinates(27.7300, 85.3400),
    Coordinates(27.7350, 85.3450),
    Coordinates(27.7400, 85.3500),
  ];

  bool _downloading = false;
  String? _status;
  List<OfflineRegion> _trailRegions = [];

  @override
  void initState() {
    super.initState();
    _loadRegions();
  }

  Future<void> _download() async {
    setState(() {
      _downloading = true;
      _status = 'Downloading trail area...';
    });
    try {
      final task = FlutterMapsPackage.controller
          .downloadTrailRegion(_trail, 500, 12, 16);
      task.events.listen((event) {
        if (event is DownloadComplete) {
          if (mounted) {
            setState(() {
              _downloading = false;
              _status =
                  'Done! ${(event.region.totalSizeBytes / 1024).toStringAsFixed(1)} KB';
            });
          }
          _loadRegions();
        } else if (event is DownloadError) {
          if (mounted) {
            setState(() {
              _downloading = false;
              _status = 'Error: ${event.message}';
            });
          }
        }
      });
    } on ArgumentError catch (e) {
      setState(() {
        _downloading = false;
        _status = 'Invalid params: ${e.message}';
      });
    }
  }

  Future<void> _loadRegions() async {
    final regions =
        await FlutterMapsPackage.controller.listTrailRegions();
    if (mounted) setState(() => _trailRegions = regions);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trail Download')),
      body: Column(
        children: [
          Expanded(
            flex: 2,
            child: MapWidget(
              trail: _trail,
              routePolylineStyle: const RoutePolylineStyle(
                strokeColor: Colors.orange,
                strokeWidth: 3,
              ),
              showZoomControls: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                if (_status != null)
                  Text(_status!,
                      style: TextStyle(
                          color: _downloading ? Colors.blue : Colors.green)),
                if (_downloading) const LinearProgressIndicator(),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _downloading ? null : _download,
                        child: const Text('Download Trail Area'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _loadRegions,
                        child: const Text('List Trail Regions'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: _trailRegions.isEmpty
                ? const Center(child: Text('No trail regions downloaded yet'))
                : ListView.builder(
                    itemCount: _trailRegions.length,
                    itemBuilder: (_, i) {
                      final r = _trailRegions[i];
                      return ListTile(
                        leading: const Icon(Icons.route, color: Colors.orange),
                        title: Text(r.trailName ?? 'Trail Region'),
                        subtitle: Text(
                            '${r.trail?.length ?? 0} points • Zoom ${r.minZoom}–${r.maxZoom}'),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
