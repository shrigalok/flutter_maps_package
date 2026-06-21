import 'package:collection/collection.dart';

import 'bounding_box.dart';
import 'coordinates.dart';

/// An ordered list of [Coordinates] representing a trail path.
typedef Trail = List<Coordinates>;

/// Represents a downloaded offline map region.
class OfflineRegion {
  /// A unique identifier for this region.
  final String id;

  /// The geographic bounding box of this region.
  final BoundingBox boundingBox;

  /// The minimum zoom level included in this region.
  final int minZoom;

  /// The maximum zoom level included in this region.
  final int maxZoom;

  /// The total size of all downloaded tiles for this region, in bytes.
  final int totalSizeBytes;

  /// The UTC timestamp when this region was downloaded.
  final DateTime downloadTimestamp;

  /// The trail path for trail-based regions, or `null` for bounding-box regions.
  final Trail? trail;

  /// The name of the trail, or `null` for non-trail regions.
  final String? trailName;

  const OfflineRegion({
    required this.id,
    required this.boundingBox,
    required this.minZoom,
    required this.maxZoom,
    required this.totalSizeBytes,
    required this.downloadTimestamp,
    this.trail,
    this.trailName,
  });

  /// Creates an [OfflineRegion] from a JSON map.
  ///
  /// [downloadTimestamp] is parsed from an ISO 8601 string and treated as UTC.
  factory OfflineRegion.fromJson(Map<String, dynamic> json) {
    final trailJson = json['trail'] as List<dynamic>?;
    return OfflineRegion(
      id: json['id'] as String,
      boundingBox:
          BoundingBox.fromJson(json['boundingBox'] as Map<String, dynamic>),
      minZoom: json['minZoom'] as int,
      maxZoom: json['maxZoom'] as int,
      totalSizeBytes: json['totalSizeBytes'] as int,
      downloadTimestamp: DateTime.parse(
        json['downloadTimestamp'] as String,
      ).toUtc(),
      trail: trailJson
          ?.map((e) => Coordinates.fromJson(e as Map<String, dynamic>))
          .toList(),
      trailName: json['trailName'] as String?,
    );
  }

  /// Converts this [OfflineRegion] to a JSON map.
  ///
  /// [downloadTimestamp] is serialised as a UTC ISO 8601 string.
  Map<String, dynamic> toJson() => {
        'id': id,
        'boundingBox': boundingBox.toJson(),
        'minZoom': minZoom,
        'maxZoom': maxZoom,
        'totalSizeBytes': totalSizeBytes,
        'downloadTimestamp': downloadTimestamp.toUtc().toIso8601String(),
        'trail': trail?.map((c) => c.toJson()).toList(),
        'trailName': trailName,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OfflineRegion &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          boundingBox == other.boundingBox &&
          minZoom == other.minZoom &&
          maxZoom == other.maxZoom &&
          totalSizeBytes == other.totalSizeBytes &&
          downloadTimestamp == other.downloadTimestamp &&
          const ListEquality<Coordinates>().equals(trail, other.trail) &&
          trailName == other.trailName;

  @override
  int get hashCode => Object.hash(
        id,
        boundingBox,
        minZoom,
        maxZoom,
        totalSizeBytes,
        downloadTimestamp,
        const ListEquality<Coordinates>().hash(trail),
        trailName,
      );

  @override
  String toString() =>
      'OfflineRegion(id: $id, boundingBox: $boundingBox, '
      'minZoom: $minZoom, maxZoom: $maxZoom, '
      'totalSizeBytes: $totalSizeBytes, '
      'downloadTimestamp: $downloadTimestamp, '
      'trail: ${trail?.length} points, trailName: $trailName)';
}
