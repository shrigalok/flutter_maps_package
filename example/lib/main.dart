import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';
import 'map_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await FlutterMapsPackage.initialize(
      config: PackageConfig(
        googleMapsApiKey: const String.fromEnvironment(
          'GOOGLE_MAPS_API_KEY',
          defaultValue: 'YOUR_GOOGLE_MAPS_API_KEY',
        ),
        defaultProvider: MapProvider.osm,
      ),
    );
  } on InitializationException catch (e) {
    debugPrint('Init error: ${e.message}');
  }
  runApp(const MaterialApp(
    title: 'Maps App',
    debugShowCheckedModeBanner: false,
    home: MapApp(),
  ));
}
