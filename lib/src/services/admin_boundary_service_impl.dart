import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../interfaces/admin_boundary_service.dart';
import '../models/admin_unit.dart';
import '../models/bounding_box.dart';
import '../models/coordinates.dart';

/// Concrete implementation of [AdminBoundaryService] that fetches administrative
/// boundary data from the Overpass API and caches results in memory.
class AdminBoundaryServiceImpl implements AdminBoundaryService {
  final http.Client _httpClient;
  final Map<String, List<AdminUnit>> _cache;

  /// Maps [AdminLevel] values to their corresponding OSM `admin_level` tags.
  static const Map<AdminLevel, int> _osmAdminLevel = {
    AdminLevel.province: 4,
    AdminLevel.district: 6,
    AdminLevel.municipality: 7,
    AdminLevel.localArea: 8,
  };

  static const String _overpassUrl =
      'https://overpass-api.de/api/interpreter';

  AdminBoundaryServiceImpl({
    http.Client? httpClient,
    Map<String, List<AdminUnit>>? cache,
  })  : _httpClient = httpClient ?? http.Client(),
        _cache = cache ?? {};

  @override
  Future<List<AdminUnit>> getAdminUnits(
    String countryCode,
    AdminLevel level,
  ) async {
    final cacheKey = '${countryCode.toUpperCase()}_${level.name}';

    // Return cached result if available.
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey]!;
    }

    final osmLevel = _osmAdminLevel[level];
    if (osmLevel == null) {
      return [];
    }

    final query = '''
[out:json][timeout:60];
area["ISO3166-1"="${countryCode.toUpperCase()}"][admin_level="2"]->.country;
relation(area.country)["boundary"="administrative"]["admin_level"="$osmLevel"];
out body;
>;
out skel qt;
''';

    try {
      final response = await _httpClient.post(
        Uri.parse(_overpassUrl),
        body: 'data=${Uri.encodeComponent(query)}',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
        },
      );

      if (response.statusCode != 200) {
        return [];
      }

      final Map<String, dynamic> json =
          jsonDecode(response.body) as Map<String, dynamic>;

      final elements = json['elements'];
      if (elements == null || elements is! List) {
        return [];
      }

      final units = <AdminUnit>[];

      for (final element in elements) {
        if (element is! Map<String, dynamic>) continue;
        if (element['type'] != 'relation') continue;

        final tags = element['tags'];
        final name =
            (tags is Map<String, dynamic> ? tags['name'] as String? : null) ??
                '';

        final bounds = element['bounds'];
        if (bounds is! Map<String, dynamic>) continue;

        final minlat = (bounds['minlat'] as num?)?.toDouble();
        final minlon = (bounds['minlon'] as num?)?.toDouble();
        final maxlat = (bounds['maxlat'] as num?)?.toDouble();
        final maxlon = (bounds['maxlon'] as num?)?.toDouble();

        if (minlat == null || minlon == null || maxlat == null || maxlon == null) {
          continue;
        }

        final boundingBox = BoundingBox(
          southwest: Coordinates(minlat, minlon),
          northeast: Coordinates(maxlat, maxlon),
        );

        units.add(AdminUnit(
          id: element['id'].toString(),
          name: name,
          parentId: '',
          level: level,
          boundingBox: boundingBox,
        ));
      }

      _cache[cacheKey] = units;
      return units;
    } catch (_) {
      // On any error (HTTP error, parse error, no results) return empty list
      // without throwing — satisfies Req 11.9–11.10.
      return [];
    }
  }
}
