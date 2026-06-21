import 'bounding_box.dart';

/// The administrative hierarchy level of an [AdminUnit].
enum AdminLevel {
  /// Province-level administrative unit.
  province,

  /// District-level administrative unit.
  district,

  /// Municipality-level administrative unit.
  municipality,

  /// Local area administrative unit.
  localArea,
}

/// Represents a named administrative boundary unit (province, district, etc.).
class AdminUnit {
  /// A unique identifier for this administrative unit.
  final String id;

  /// The human-readable name of this unit.
  final String name;

  /// The administrative level of this unit.
  final AdminLevel level;

  /// The [id] of the parent administrative unit.
  ///
  /// Empty string if this unit has no parent (e.g., top-level province).
  final String parentId;

  /// The geographic bounding box of this administrative unit.
  final BoundingBox boundingBox;

  const AdminUnit({
    required this.id,
    required this.name,
    required this.level,
    required this.parentId,
    required this.boundingBox,
  });

  /// Creates an [AdminUnit] from a JSON map.
  factory AdminUnit.fromJson(Map<String, dynamic> json) {
    return AdminUnit(
      id: json['id'] as String,
      name: json['name'] as String,
      level: AdminLevel.values.byName(json['level'] as String),
      parentId: json['parentId'] as String,
      boundingBox:
          BoundingBox.fromJson(json['boundingBox'] as Map<String, dynamic>),
    );
  }

  /// Converts this [AdminUnit] to a JSON map.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'level': level.name,
        'parentId': parentId,
        'boundingBox': boundingBox.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminUnit &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          level == other.level &&
          parentId == other.parentId &&
          boundingBox == other.boundingBox;

  @override
  int get hashCode => Object.hash(id, name, level, parentId, boundingBox);

  @override
  String toString() =>
      'AdminUnit(id: $id, name: $name, level: $level, '
      'parentId: $parentId, boundingBox: $boundingBox)';
}
