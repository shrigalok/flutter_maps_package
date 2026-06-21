import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart' as maps;

class RoutingScreen extends StatefulWidget {
  const RoutingScreen({super.key});
  @override
  State<RoutingScreen> createState() => _RoutingScreenState();
}

class _RoutingScreenState extends State<RoutingScreen> {
  final _originLat = TextEditingController(text: '27.7172');
  final _originLng = TextEditingController(text: '85.3240');
  final _destLat = TextEditingController(text: '28.2096');
  final _destLng = TextEditingController(text: '83.9856');

  maps.Route? _route;
  bool _loading = false;
  String? _error;

  Future<void> _getRoute() async {
    setState(() {
      _loading = true;
      _error = null;
      _route = null;
    });
    try {
      final origin = maps.Coordinates(
        double.parse(_originLat.text),
        double.parse(_originLng.text),
      );
      final dest = maps.Coordinates(
        double.parse(_destLat.text),
        double.parse(_destLng.text),
      );
      final route =
          await maps.FlutterMapsPackage.routing.getRoute(origin, dest);
      setState(() {
        _route = route;
        _loading = false;
      });
    } on maps.NoRouteFoundException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } on maps.ScopeViolationException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } on maps.MapServiceException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _getDirections() async {
    if (_route == null) return;
    setState(() => _loading = true);
    try {
      final steps =
          await maps.FlutterMapsPackage.routing.getDirections(_route!);
      setState(() => _loading = false);
      if (mounted) {
        showBottomSheet(
          context: context,
          builder: (_) => ListView.builder(
            shrinkWrap: true,
            itemCount: steps.length,
            itemBuilder: (_, i) => ListTile(
              leading: const Icon(Icons.turn_right),
              title: Text(steps[i].instruction),
              subtitle: Text(
                '${steps[i].distanceMeters.toStringAsFixed(0)}m • '
                '${steps[i].durationSeconds.toStringAsFixed(0)}s',
              ),
            ),
          ),
        );
      }
    } on maps.MapServiceException catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Routing')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Origin',
                style: TextStyle(fontWeight: FontWeight.bold)),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _originLat,
                  decoration: const InputDecoration(labelText: 'Lat'),
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _originLng,
                  decoration: const InputDecoration(labelText: 'Lng'),
                  keyboardType: TextInputType.number,
                ),
              ),
            ]),
            const SizedBox(height: 8),
            const Text('Destination',
                style: TextStyle(fontWeight: FontWeight.bold)),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _destLat,
                  decoration: const InputDecoration(labelText: 'Lat'),
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _destLng,
                  decoration: const InputDecoration(labelText: 'Lng'),
                  keyboardType: TextInputType.number,
                ),
              ),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _loading ? null : _getRoute,
                  child: const Text('Get Route'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: (_loading || _route == null)
                      ? null
                      : _getDirections,
                  child: const Text('Get Directions'),
                ),
              ),
            ]),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(8),
                child: LinearProgressIndicator(),
              ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            if (_route != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Distance: ${(_route!.totalDistanceMeters / 1000).toStringAsFixed(1)} km',
                        ),
                        Text(
                          'Duration: ${(_route!.totalDurationSeconds / 60).toStringAsFixed(0)} min',
                        ),
                        Text('Segments: ${_route!.segments.length}'),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _originLat.dispose();
    _originLng.dispose();
    _destLat.dispose();
    _destLng.dispose();
    super.dispose();
  }
}
