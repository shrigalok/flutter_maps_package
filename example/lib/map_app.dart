import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart' as maps;
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:latlong2/latlong.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Colour constants
// ─────────────────────────────────────────────────────────────────────────────

const _blue = Color(0xFF1976D2);
const _amber = Color(0xFFFF6F00);

// ─────────────────────────────────────────────────────────────────────────────
// MapApp
// ─────────────────────────────────────────────────────────────────────────────

class MapApp extends StatefulWidget {
  const MapApp({super.key});
  @override
  State<MapApp> createState() => _MapAppState();
}

class _MapAppState extends State<MapApp> {
  // ── map state ──────────────────────────────────────────────────────────────
  maps.MapProvider _activeProvider = maps.MapProvider.osm;
  final _mapController = fm.MapController();
  double _zoom = 13.0;
  LatLng _center = const LatLng(27.7172, 85.3240);

  // ── overlay state ──────────────────────────────────────────────────────────
  List<fm.Marker> _searchMarkers = [];
  List<fm.Polyline> _routePolylines = [];
  List<fm.Polygon> _adminPolygons = [];

  // ── search ─────────────────────────────────────────────────────────────────
  final _searchController = TextEditingController();
  List<maps.Place> _searchResults = [];
  bool _searchLoading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ─── tile URL ───────────────────────────────────────────────────────────────
  String get _tileUrl => _activeProvider == maps.MapProvider.googleMaps
      ? 'https://mt0.google.com/vt/lyrs=m&x={x}&y={y}&z={z}'
      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  // ─────────────────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          _buildMap(),
          _buildSearchBar(context),
          _buildTopRightControls(context),
          _buildZoomControls(),
          _buildBottomFABs(context),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 1. FULL-SCREEN MAP
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildMap() {
    return fm.FlutterMap(
      mapController: _mapController,
      options: fm.MapOptions(
        initialCenter: _center,
        initialZoom: _zoom,
        onPositionChanged: (pos, _) {
          _center = pos.center;
          _zoom = pos.zoom;
        },
      ),
      children: [
        fm.TileLayer(
          urlTemplate: _tileUrl,
          userAgentPackageName: 'com.example.maps_app',
          maxZoom: 22,
        ),
        if (_activeProvider == maps.MapProvider.osm)
          const fm.SimpleAttributionWidget(
            source: Text('© OpenStreetMap contributors'),
          ),
        if (_routePolylines.isNotEmpty)
          fm.PolylineLayer(polylines: _routePolylines),
        if (_adminPolygons.isNotEmpty)
          fm.PolygonLayer(polygons: _adminPolygons),
        if (_searchMarkers.isNotEmpty)
          fm.MarkerLayer(markers: _searchMarkers),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 2. TOP SEARCH BAR
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildSearchBar(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 56, // leave room for top-right controls
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 0),
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search places…',
                prefixIcon: const Icon(Icons.search, color: _blue),
                suffixIcon: _searchLoading
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _doSearch(context),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _doSearch(BuildContext context) async {
    final q = _searchController.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _searchLoading = true;
      _searchResults = [];
    });
    try {
      final results = await maps.FlutterMapsPackage.places.searchPlaces(q);
      setState(() {
        _searchResults = results;
        _searchLoading = false;
      });
      if (!context.mounted) return;
      if (results.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No results for "$q"')),
        );
        return;
      }
      _showSearchResults(context);
    } on maps.MapServiceException catch (e) {
      setState(() => _searchLoading = false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      setState(() => _searchLoading = false);
    }
  }

  void _showSearchResults(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.4,
        minChildSize: 0.2,
        maxChildSize: 0.85,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${_searchResults.length} result(s)',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: _searchResults.length,
                itemBuilder: (_, i) {
                  final place = _searchResults[i];
                  return ListTile(
                    leading: const Icon(Icons.place, color: _blue),
                    title: Text(place.name),
                    subtitle: Text(
                      place.address.isNotEmpty
                          ? place.address
                          : '${place.coordinates.latitude.toStringAsFixed(4)}, '
                              '${place.coordinates.longitude.toStringAsFixed(4)}',
                    ),
                    onTap: () {
                      final ll = LatLng(
                        place.coordinates.latitude,
                        place.coordinates.longitude,
                      );
                      _mapController.move(ll, 15);
                      setState(() {
                        _center = ll;
                        _zoom = 15;
                        _searchMarkers = [
                          ..._searchMarkers,
                          fm.Marker(
                            point: ll,
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.location_pin,
                              color: Colors.red,
                              size: 36,
                            ),
                          ),
                        ];
                      });
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 3. TOP-RIGHT CONTROLS
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildTopRightControls(BuildContext context) {
    return Positioned(
      top: 0,
      right: 8,
      child: SafeArea(
        child: Column(
          children: [
            _floatingIconButton(
              icon: _activeProvider == maps.MapProvider.osm
                  ? Icons.layers
                  : Icons.map,
              tooltip: 'Toggle layer',
              onPressed: () => _toggleProvider(context),
            ),
            const SizedBox(height: 8),
            _floatingIconButton(
              icon: Icons.settings,
              tooltip: 'Settings',
              onPressed: () => _showSettingsSheet(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleProvider(BuildContext context) async {
    final next = _activeProvider == maps.MapProvider.osm
        ? maps.MapProvider.googleMaps
        : maps.MapProvider.osm;
    try {
      await maps.FlutterMapsPackage.controller.setProvider(next);
    } catch (_) {
      // controller might not reflect UI state — ignore and still update UI
    }
    setState(() => _activeProvider = next);
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 4. ZOOM CONTROLS
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildZoomControls() {
    return Positioned(
      right: 8,
      top: 0,
      bottom: 0,
      child: Align(
        alignment: Alignment.centerRight,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _floatingIconButton(
              icon: Icons.add,
              tooltip: 'Zoom in',
              onPressed: () {
                final newZoom = (_zoom + 1).clamp(0.0, 22.0);
                _mapController.move(_center, newZoom);
                setState(() => _zoom = newZoom);
              },
            ),
            const SizedBox(height: 8),
            _floatingIconButton(
              icon: Icons.remove,
              tooltip: 'Zoom out',
              onPressed: () {
                final newZoom = (_zoom - 1).clamp(0.0, 22.0);
                _mapController.move(_center, newZoom);
                setState(() => _zoom = newZoom);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 5. BOTTOM FEATURE FABs
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildBottomFABs(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 24,
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _fabButton(
              icon: Icons.download_for_offline,
              label: 'Offline',
              color: _blue,
              onPressed: () => _showOfflineSheet(context),
            ),
            const SizedBox(width: 12),
            _fabButton(
              icon: Icons.directions_car,
              label: 'Route',
              color: _blue,
              onPressed: () => _showRoutingSheet(context),
            ),
            const SizedBox(width: 12),
            _fabButton(
              icon: Icons.storage,
              label: 'Cache',
              color: _blue,
              onPressed: () => _showCacheSheet(context),
            ),
            const SizedBox(width: 12),
            _fabButton(
              icon: Icons.apartment,
              label: 'Admin',
              color: _blue,
              onPressed: () => _showAdminSheet(context),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 6. SETTINGS BOTTOM SHEET
  // ─────────────────────────────────────────────────────────────────────────────

  void _showSettingsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _SettingsSheet(
        activeProvider: _activeProvider,
        onProviderChanged: (p) => setState(() => _activeProvider = p),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 7. OFFLINE DOWNLOAD SHEET
  // ─────────────────────────────────────────────────────────────────────────────

  void _showOfflineSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _OfflineSheet(
        currentCenter: _center,
        currentZoom: _zoom,
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 8. ROUTING SHEET
  // ─────────────────────────────────────────────────────────────────────────────

  void _showRoutingSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _RoutingSheet(
        onRouteLoaded: (polylines) {
          setState(() => _routePolylines = polylines);
        },
        onMoveTo: (ll) {
          _mapController.move(ll, 12);
          setState(() {
            _center = ll;
            _zoom = 12;
          });
        },
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 9. CACHE STATS SHEET
  // ─────────────────────────────────────────────────────────────────────────────

  void _showCacheSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => const _CacheSheet(),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 10. ADMIN BOUNDARIES SHEET
  // ─────────────────────────────────────────────────────────────────────────────

  void _showAdminSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _AdminSheet(
        onMoveTo: (ll) {
          _mapController.move(ll, 10);
          setState(() {
            _center = ll;
            _zoom = 10;
          });
        },
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _floatingIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      color: Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Tooltip(
            message: tooltip,
            child: Icon(icon, color: _blue, size: 22),
          ),
        ),
      ),
    );
  }

  Widget _fabButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      color: color,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// SETTINGS SHEET
// ═════════════════════════════════════════════════════════════════════════════

class _SettingsSheet extends StatefulWidget {
  final maps.MapProvider activeProvider;
  final ValueChanged<maps.MapProvider> onProviderChanged;

  const _SettingsSheet({
    required this.activeProvider,
    required this.onProviderChanged,
  });

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late maps.MapProvider _provider;
  double _cacheMb = 512;
  String _cacheTtl = '24h';
  final _countryCtrl = TextEditingController(text: 'NP');
  bool _clearing = false;

  static const _ttlOptions = ['1h', '6h', '24h', '7d', '30d'];

  @override
  void initState() {
    super.initState();
    _provider = widget.activeProvider;
  }

  @override
  void dispose() {
    _countryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(20),
        children: [
          _sheetHandle(),
          const SizedBox(height: 4),
          _sheetTitle('Settings'),
          const SizedBox(height: 16),

          // Provider
          const Text('Map Provider',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SegmentedButton<maps.MapProvider>(
            segments: const [
              ButtonSegment(
                value: maps.MapProvider.osm,
                label: Text('OSM'),
                icon: Icon(Icons.map),
              ),
              ButtonSegment(
                value: maps.MapProvider.googleMaps,
                label: Text('Google'),
                icon: Icon(Icons.layers),
              ),
            ],
            selected: {_provider},
            onSelectionChanged: (s) =>
                setState(() => _provider = s.first),
          ),
          const SizedBox(height: 20),

          // Cache size
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Cache Max Size',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              Text('${_cacheMb.toInt()} MB',
                  style: const TextStyle(color: _blue)),
            ],
          ),
          Slider(
            value: _cacheMb,
            min: 100,
            max: 2048,
            divisions: 38,
            activeColor: _blue,
            onChanged: (v) => setState(() => _cacheMb = v),
          ),
          const SizedBox(height: 12),

          // Cache TTL
          const Text('Cache TTL',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _cacheTtl,
            decoration: _inputDeco(),
            items: _ttlOptions
                .map((t) => DropdownMenuItem(
                      value: t,
                      child: Text(_ttlLabel(t)),
                    ))
                .toList(),
            onChanged: (v) => setState(() => _cacheTtl = v ?? _cacheTtl),
          ),
          const SizedBox(height: 16),

          // Country scope
          const Text('Country Scope',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _countryCtrl,
            decoration:
                _inputDeco(hint: 'ISO code, e.g. NP'),
            textCapitalization: TextCapitalization.characters,
          ),
          const SizedBox(height: 24),

          // Apply
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: () {
              widget.onProviderChanged(_provider);
              debugPrint(
                'Settings applied: provider=$_provider, '
                'cacheMb=${_cacheMb.toInt()}, ttl=$_cacheTtl, '
                'country=${_countryCtrl.text}',
              );
              Navigator.pop(context);
            },
            child: const Text('Apply'),
          ),
          const SizedBox(height: 12),

          // Clear cache
          OutlinedButton.icon(
            icon: _clearing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_forever, color: Colors.red),
            label: const Text('Clear Cache',
                style: TextStyle(color: Colors.red)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.red),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _clearing ? null : () => _clearCache(context),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _clearCache(BuildContext context) async {
    setState(() => _clearing = true);
    try {
      final freed = await maps.FlutterMapsPackage.controller.clearCache();
      setState(() => _clearing = false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            'Freed ${(freed / 1024 / 1024).toStringAsFixed(1)} MB'),
      ));
    } catch (e) {
      setState(() => _clearing = false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  String _ttlLabel(String ttl) {
    switch (ttl) {
      case '1h':
        return '1 hour';
      case '6h':
        return '6 hours';
      case '24h':
        return '24 hours';
      case '7d':
        return '7 days';
      case '30d':
        return '30 days';
      default:
        return ttl;
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// OFFLINE DOWNLOAD SHEET
// ═════════════════════════════════════════════════════════════════════════════

class _OfflineSheet extends StatefulWidget {
  final LatLng currentCenter;
  final double currentZoom;

  const _OfflineSheet({
    required this.currentCenter,
    required this.currentZoom,
  });

  @override
  State<_OfflineSheet> createState() => _OfflineSheetState();
}

class _OfflineSheetState extends State<_OfflineSheet> {
  double _minZoom = 10;
  double _maxZoom = 14;
  bool _downloading = false;
  double _progress = 0;
  String? _status;
  List<maps.OfflineRegion> _regions = [];

  maps.BoundingBox get _viewportBBox {
    // Create a ~0.5 degree bounding box around the current center
    const delta = 0.25;
    final lat = widget.currentCenter.latitude;
    final lng = widget.currentCenter.longitude;
    return maps.BoundingBox(
      southwest: maps.Coordinates(lat - delta, lng - delta),
      northeast: maps.Coordinates(lat + delta, lng + delta),
    );
  }

  int get _estimatedTiles {
    int total = 0;
    final bbox = _viewportBBox;
    for (int z = _minZoom.toInt(); z <= _maxZoom.toInt(); z++) {
      final lat1 = bbox.southwest.latitude;
      final lng1 = bbox.southwest.longitude;
      final lat2 = bbox.northeast.latitude;
      final lng2 = bbox.northeast.longitude;
      final x1 = ((lng1 + 180) / 360 * (1 << z)).floor();
      final x2 = ((lng2 + 180) / 360 * (1 << z)).floor();
      final y1 = _latToTile(lat2, z);
      final y2 = _latToTile(lat1, z);
      total += ((x2 - x1 + 1).abs() * (y2 - y1 + 1).abs());
    }
    return total;
  }

  int _latToTile(double lat, int zoom) {
    final latRad = lat * math.pi / 180;
    final n = 1 << zoom;
    final y = ((1.0 - math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) / 2.0 * n).floor();
    return y.clamp(0, n - 1);
  }

  @override
  void initState() {
    super.initState();
    _loadRegions();
  }

  Future<void> _loadRegions() async {
    try {
      final regions =
          await maps.FlutterMapsPackage.controller.listOfflineRegions();
      if (mounted) setState(() => _regions = regions);
    } catch (_) {}
  }

  Future<void> _download() async {
    setState(() {
      _downloading = true;
      _progress = 0;
      _status = 'Starting download…';
    });

    final task = maps.FlutterMapsPackage.controller.downloadRegion(
      _viewportBBox,
      _minZoom.toInt(),
      _maxZoom.toInt(),
    );

    task.progressStream.listen((progress) {
      if (!mounted) return;
      setState(() {
        _progress = progress.percentage / 100.0;
        _status = 'Downloading… ${progress.percentage}%';
      });
    });

    task.events.listen((event) {
      if (!mounted) return;
      if (event is maps.DownloadComplete) {
        setState(() {
          _downloading = false;
          _progress = 1;
          _status = 'Download complete!';
        });
        _loadRegions();
      } else if (event is maps.DownloadError) {
        setState(() {
          _downloading = false;
          _status = 'Error: ${event.message}';
        });
      }
    });
  }

  Future<void> _deleteRegion(String id) async {
    try {
      final freed =
          await maps.FlutterMapsPackage.controller.deleteOfflineRegion(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Freed ${(freed / 1024).toStringAsFixed(1)} KB'),
      ));
      _loadRegions();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bbox = _viewportBBox;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      minChildSize: 0.35,
      maxChildSize: 0.9,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(20),
        children: [
          _sheetHandle(),
          const SizedBox(height: 4),
          _sheetTitle('Offline Download'),
          const SizedBox(height: 12),

          // Viewport info
          _infoCard(
            'Current Viewport',
            'SW: ${bbox.southwest.latitude.toStringAsFixed(3)}, '
                '${bbox.southwest.longitude.toStringAsFixed(3)}\n'
                'NE: ${bbox.northeast.latitude.toStringAsFixed(3)}, '
                '${bbox.northeast.longitude.toStringAsFixed(3)}',
          ),
          const SizedBox(height: 16),

          // Min zoom
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Min Zoom',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              Text(_minZoom.toInt().toString(),
                  style: const TextStyle(color: _blue)),
            ],
          ),
          Slider(
            value: _minZoom,
            min: 5,
            max: 18,
            divisions: 13,
            activeColor: _blue,
            onChanged: _downloading
                ? null
                : (v) => setState(() {
                      _minZoom = v;
                      if (_maxZoom < _minZoom) _maxZoom = _minZoom;
                    }),
          ),

          // Max zoom
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Max Zoom',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              Text(_maxZoom.toInt().toString(),
                  style: const TextStyle(color: _blue)),
            ],
          ),
          Slider(
            value: _maxZoom,
            min: 5,
            max: 18,
            divisions: 13,
            activeColor: _blue,
            onChanged: _downloading
                ? null
                : (v) => setState(() {
                      _maxZoom = v;
                      if (_minZoom > _maxZoom) _minZoom = _maxZoom;
                    }),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Estimated tiles: ~$_estimatedTiles',
              style:
                  const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),

          if (_downloading) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: _downloading && _progress == 0.0 ? null : _progress,
              color: _blue,
              backgroundColor: Colors.blue[50],
            ),
            const SizedBox(height: 4),
          ],
          if (_status != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                _status!,
                style: TextStyle(
                  color: _status!.startsWith('Error') ? Colors.red : Colors.green,
                  fontSize: 13,
                ),
              ),
            ),
          const SizedBox(height: 12),

          ElevatedButton.icon(
            icon: const Icon(Icons.download),
            label: Text(_downloading ? 'Downloading…' : 'Download Region'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _downloading ? Colors.grey : _amber,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _downloading ? null : _download,
          ),

          if (_regions.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text('Downloaded Regions',
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 8),
            ..._regions.map((r) => Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    leading: const Icon(Icons.offline_pin, color: _blue),
                    title: Text('Region ${r.id.substring(0, 8)}'),
                    subtitle: Text(
                      'Zoom ${r.minZoom}–${r.maxZoom} • '
                      '${(r.totalSizeBytes / 1024).toStringAsFixed(1)} KB',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _deleteRegion(r.id),
                    ),
                  ),
                )),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// ROUTING SHEET
// ═════════════════════════════════════════════════════════════════════════════

class _RoutingSheet extends StatefulWidget {
  final ValueChanged<List<fm.Polyline>> onRouteLoaded;
  final ValueChanged<LatLng> onMoveTo;

  const _RoutingSheet({
    required this.onRouteLoaded,
    required this.onMoveTo,
  });

  @override
  State<_RoutingSheet> createState() => _RoutingSheetState();
}

class _RoutingSheetState extends State<_RoutingSheet> {
  final _startLat = TextEditingController(text: '27.7172');
  final _startLng = TextEditingController(text: '85.3240');
  final _endLat = TextEditingController(text: '28.2096');
  final _endLng = TextEditingController(text: '83.9856');

  maps.Route? _route;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _startLat.dispose();
    _startLng.dispose();
    _endLat.dispose();
    _endLng.dispose();
    super.dispose();
  }

  Future<void> _getRoute() async {
    setState(() {
      _loading = true;
      _error = null;
      _route = null;
    });
    try {
      final origin = maps.Coordinates(
        double.parse(_startLat.text),
        double.parse(_startLng.text),
      );
      final dest = maps.Coordinates(
        double.parse(_endLat.text),
        double.parse(_endLng.text),
      );
      final route =
          await maps.FlutterMapsPackage.routing.getRoute(origin, dest);
      setState(() {
        _route = route;
        _loading = false;
      });

      // Build polylines for the map
      final polylines = route.segments
          .where((s) => s.path.isNotEmpty)
          .map((s) => fm.Polyline(
                points: s.path
                    .map((c) => LatLng(c.latitude, c.longitude))
                    .toList(),
                color: Colors.red,
                strokeWidth: 4,
              ))
          .toList();
      widget.onRouteLoaded(polylines);

      // Move map to midpoint
      if (route.segments.isNotEmpty &&
          route.segments.first.path.isNotEmpty) {
        final mid = route.segments.first.path.first;
        widget.onMoveTo(LatLng(mid.latitude, mid.longitude));
      }
    } on maps.NoRouteFoundException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } on maps.MapServiceException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      minChildSize: 0.35,
      maxChildSize: 0.9,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(20),
        children: [
          _sheetHandle(),
          const SizedBox(height: 4),
          _sheetTitle('Route Planner'),
          const SizedBox(height: 16),

          const Text('Start',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _startLat,
                decoration: _inputDeco(hint: 'Latitude'),
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _startLng,
                decoration: _inputDeco(hint: 'Longitude'),
                keyboardType: TextInputType.number,
              ),
            ),
          ]),
          const SizedBox(height: 14),

          const Text('End',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _endLat,
                decoration: _inputDeco(hint: 'Latitude'),
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _endLng,
                decoration: _inputDeco(hint: 'Longitude'),
                keyboardType: TextInputType.number,
              ),
            ),
          ]),
          const SizedBox(height: 20),

          ElevatedButton.icon(
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.directions),
            label: Text(_loading ? 'Calculating…' : 'Get Route'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _loading ? null : _getRoute,
          ),

          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: const TextStyle(color: Colors.red, fontSize: 13)),
          ],

          if (_route != null) ...[
            const SizedBox(height: 16),
            _infoCard(
              'Route Info',
              'Distance: ${(_route!.totalDistanceMeters / 1000).toStringAsFixed(1)} km\n'
                  'Duration: ${(_route!.totalDurationSeconds / 60).toStringAsFixed(0)} min\n'
                  'Segments: ${_route!.segments.length}',
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// CACHE STATS SHEET
// ═════════════════════════════════════════════════════════════════════════════

class _CacheSheet extends StatefulWidget {
  const _CacheSheet();

  @override
  State<_CacheSheet> createState() => _CacheSheetState();
}

class _CacheSheetState extends State<_CacheSheet> {
  maps.CacheStats? _stats;
  bool _loading = false;
  bool _clearing = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final stats =
          await maps.FlutterMapsPackage.controller.getCacheStats();
      setState(() {
        _stats = stats;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _message = 'Error: $e';
      });
    }
  }

  Future<void> _clearCache(BuildContext context) async {
    setState(() => _clearing = true);
    try {
      final freed =
          await maps.FlutterMapsPackage.controller.clearCache();
      setState(() {
        _clearing = false;
        _message =
            'Freed ${(freed / 1024 / 1024).toStringAsFixed(2)} MB';
      });
      await _loadStats();
    } catch (e) {
      setState(() {
        _clearing = false;
        _message = 'Error: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sheetHandle(),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sheetTitle('Cache Stats'),
              IconButton(
                icon: const Icon(Icons.refresh, color: _blue),
                onPressed: _loading ? null : _loadStats,
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (_loading) const LinearProgressIndicator(),

          if (_stats != null) ...[
            _statRow('Size',
                '${(_stats!.sizeBytes / 1024 / 1024).toStringAsFixed(2)} MB'),
            _statRow('Tile count', '${_stats!.tileCount}'),
            _statRow(
              'Oldest tile',
              _stats!.oldestTileTimestamp.isNotEmpty
                  ? _stats!.oldestTileTimestamp
                  : 'N/A',
            ),
          ],

          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(
              _message!,
              style: TextStyle(
                color: _message!.startsWith('Error')
                    ? Colors.red
                    : Colors.green,
              ),
            ),
          ],

          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: _clearing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.delete_forever),
            label: const Text('Clear Cache'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _clearing ? null : () => _clearCache(context),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(
                  fontWeight: FontWeight.w500, fontSize: 14)),
          Text(value, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// ADMIN BOUNDARIES SHEET
// ═════════════════════════════════════════════════════════════════════════════

class _AdminSheet extends StatefulWidget {
  final ValueChanged<LatLng> onMoveTo;

  const _AdminSheet({required this.onMoveTo});

  @override
  State<_AdminSheet> createState() => _AdminSheetState();
}

class _AdminSheetState extends State<_AdminSheet> {
  final _countryCtrl = TextEditingController(text: 'NP');
  maps.AdminLevel _level = maps.AdminLevel.province;
  List<maps.AdminUnit> _units = [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _countryCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _units = [];
    });
    try {
      final units =
          await maps.FlutterMapsPackage.adminBoundaries.getAdminUnits(
        _countryCtrl.text.trim().toUpperCase(),
        _level,
      );
      setState(() {
        _units = units;
        _loading = false;
        if (units.isEmpty) _error = 'No units found.';
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      minChildSize: 0.35,
      maxChildSize: 0.9,
      builder: (ctx, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.all(20),
        children: [
          _sheetHandle(),
          const SizedBox(height: 4),
          _sheetTitle('Admin Boundaries'),
          const SizedBox(height: 16),

          Row(children: [
            Expanded(
              child: TextField(
                controller: _countryCtrl,
                decoration: _inputDeco(hint: 'Country code (e.g. NP)'),
                textCapitalization: TextCapitalization.characters,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<maps.AdminLevel>(
                initialValue: _level,
                decoration: _inputDeco(),
                items: maps.AdminLevel.values
                    .map((l) => DropdownMenuItem(
                          value: l,
                          child: Text(_levelLabel(l)),
                        ))
                    .toList(),
                onChanged: (v) =>
                    setState(() => _level = v ?? _level),
              ),
            ),
          ]),
          const SizedBox(height: 16),

          ElevatedButton.icon(
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.search),
            label: Text(_loading ? 'Loading…' : 'Load'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _loading ? null : _load,
          ),

          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: TextStyle(
                    color: _error == 'No units found.'
                        ? Colors.orange
                        : Colors.red,
                    fontSize: 13)),
          ],

          if (_units.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('${_units.length} unit(s)',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            ..._units.map((u) => Card(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  child: ListTile(
                    leading: const Icon(Icons.location_city, color: _blue),
                    title: Text(u.name),
                    subtitle: Text(_levelLabel(u.level)),
                    onTap: () {
                      final center = LatLng(
                        (u.boundingBox.southwest.latitude +
                                u.boundingBox.northeast.latitude) /
                            2,
                        (u.boundingBox.southwest.longitude +
                                u.boundingBox.northeast.longitude) /
                            2,
                      );
                      widget.onMoveTo(center);
                      Navigator.pop(ctx);
                    },
                  ),
                )),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  String _levelLabel(maps.AdminLevel level) {
    switch (level) {
      case maps.AdminLevel.province:
        return 'Province';
      case maps.AdminLevel.district:
        return 'District';
      case maps.AdminLevel.municipality:
        return 'Municipality';
      case maps.AdminLevel.localArea:
        return 'Local Area';
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// SHARED HELPERS  (file-level functions so all sheets can use them)
// ═════════════════════════════════════════════════════════════════════════════

Widget _sheetHandle() => Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );

Widget _sheetTitle(String title) => Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
    );

Widget _infoCard(String title, String body) => Card(
      elevation: 0,
      color: Colors.blue[50],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 4),
            Text(body,
                style: const TextStyle(fontSize: 13, height: 1.5)),
          ],
        ),
      ),
    );

InputDecoration _inputDeco({String? hint}) => InputDecoration(
      hintText: hint,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
    );
