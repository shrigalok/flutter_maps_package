import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

class RegionDownloadScreen extends StatefulWidget {
  const RegionDownloadScreen({super.key});

  @override
  State<RegionDownloadScreen> createState() => _RegionDownloadScreenState();
}

class _RegionDownloadScreenState extends State<RegionDownloadScreen> {
  bool _selectorMode = false;
  BoundingBox? _selectedBBox;
  bool _downloading = false;
  List<OfflineRegion> _regions = [];
  String? _status;

  void _onRegionSelected(BoundingBox bbox) {
    setState(() {
      _selectedBBox = bbox;
      _selectorMode = false;
      _status = 'Region selected';
    });
  }

  Future<void> _download() async {
    if (_selectedBBox == null) return;
    setState(() {
      _downloading = true;
      _status = 'Downloading...';
    });
    final task = FlutterMapsPackage.controller.downloadRegion(
      _selectedBBox!,
      10,
      15,
    );
    task.events.listen((event) {
      if (event is DownloadComplete) {
        if (mounted) {
          setState(() {
            _downloading = false;
            _status = 'Download complete!';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Region downloaded!')),
          );
        }
        _loadRegions();
      } else if (event is DownloadError) {
        if (mounted) {
          setState(() {
            _downloading = false;
            _status = 'Error: ${event.message}';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(event.message)),
          );
        }
      }
    });
  }

  Future<void> _loadRegions() async {
    final regions =
        await FlutterMapsPackage.controller.listOfflineRegions();
    if (mounted) setState(() => _regions = regions);
  }

  Future<void> _delete(String id) async {
    try {
      final freed =
          await FlutterMapsPackage.controller.deleteOfflineRegion(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Freed ${(freed / 1024).toStringAsFixed(1)} KB'),
          ),
        );
      }
      _loadRegions();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _loadRegions();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Region Download')),
      body: Column(
        children: [
          Expanded(
            flex: 2,
            child: Stack(
              children: [
                MapWidget(
                  regionSelectorMode: _selectorMode,
                  onRegionSelected: _onRegionSelected,
                  showZoomControls: true,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                if (_status != null)
                  Text(
                    _status!,
                    style: TextStyle(
                      color: _downloading ? Colors.blue : Colors.green,
                    ),
                  ),
                if (_downloading) const LinearProgressIndicator(),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () =>
                            setState(() => _selectorMode = !_selectorMode),
                        child: Text(_selectorMode ? 'Cancel' : 'Select Region'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed:
                            (_selectedBBox == null || _downloading)
                                ? null
                                : _download,
                        child: const Text('Download'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _loadRegions,
                        child: const Text('Refresh'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: ListView.builder(
              itemCount: _regions.length,
              itemBuilder: (_, i) {
                final r = _regions[i];
                return ListTile(
                  title: Text('Region ${r.id.substring(0, 8)}'),
                  subtitle: Text(
                    'Zoom ${r.minZoom}–${r.maxZoom} • '
                    '${(r.totalSizeBytes / 1024).toStringAsFixed(1)} KB',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _delete(r.id),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
