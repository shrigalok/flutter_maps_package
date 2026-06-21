import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/bounding_box.dart';
import '../models/coordinates.dart';

/// Loads country bounding boxes from the bundled asset.
class CountryBoundingBoxProvider {
  static Map<String, BoundingBox>? _cache;

  /// Returns the [BoundingBox] for the given ISO 3166-1 alpha-2 [code],
  /// or `null` if the code is not found in the bundled asset.
  static Future<BoundingBox?> forCode(String code) async {
    _cache ??= await _load();
    return _cache![code.toUpperCase()];
  }

  static Future<Map<String, BoundingBox>> _load() async {
    final jsonString =
        await rootBundle.loadString('assets/country_bboxes.json');
    final Map<String, dynamic> jsonMap =
        json.decode(jsonString) as Map<String, dynamic>;
    return jsonMap.map((key, value) {
      final map = value as Map<String, dynamic>;
      final sw = map['sw'] as Map<String, dynamic>;
      final ne = map['ne'] as Map<String, dynamic>;
      return MapEntry(
        key,
        BoundingBox(
          southwest: Coordinates(
            (sw['lat'] as num).toDouble(),
            (sw['lng'] as num).toDouble(),
          ),
          northeast: Coordinates(
            (ne['lat'] as num).toDouble(),
            (ne['lng'] as num).toDouble(),
          ),
        ),
      );
    });
  }
}
