import '../config/package_config.dart';
import '../exceptions/exceptions.dart';
import '../models/admin_unit.dart';
import '../models/bounding_box.dart';
import '../models/camera_position.dart';
import '../models/coordinates.dart';
import '../models/place.dart';
import 'country_bounding_box_provider.dart';

/// Holds and enforces the current geographic restriction.
///
/// A [ScopeGuard] is configured with a country scope via [setCountryScope],
/// and optionally narrowed to a specific administrative unit via
/// [setAdminFilter]. All enforcement methods ([checkCoordinate],
/// [filterPlaces], [clampCameraPosition]) operate against the
/// [activeBoundingBox].
class ScopeGuard {
  /// The bounding box loaded for the configured country scope.
  BoundingBox? _countryScopeBoundingBox;

  /// The currently active bounding box used for enforcement.
  ///
  /// Set to the admin-unit bounding box when an admin filter is active,
  /// otherwise equals [_countryScopeBoundingBox].
  BoundingBox? _activeBoundingBox;

  /// The currently active bounding box, or `null` if no scope is configured.
  BoundingBox? get activeBoundingBox => _activeBoundingBox;

  /// Configures a country-level scope by loading the bounding box for
  /// [scope.countryCode] from [CountryBoundingBoxProvider].
  ///
  /// Both [_countryScopeBoundingBox] and [_activeBoundingBox] are set to the
  /// loaded bounding box. If the country code is not found in the asset,
  /// both fields are set to `null`, effectively removing any scope restriction.
  Future<void> setCountryScope(CountryScope scope) async {
    final bbox = await CountryBoundingBoxProvider.forCode(scope.countryCode);
    _countryScopeBoundingBox = bbox;
    _activeBoundingBox = bbox;
  }

  /// Narrows the active scope to [unit]'s bounding box, or reverts to the
  /// country-level scope when [unit] is `null`.
  ///
  /// Passing `null` removes the admin filter and restores
  /// [_countryScopeBoundingBox] as the active box (which may itself be `null`
  /// if no country scope has been configured).
  void setAdminFilter(AdminUnit? unit) {
    if (unit != null) {
      _activeBoundingBox = unit.boundingBox;
    } else {
      _activeBoundingBox = _countryScopeBoundingBox;
    }
  }

  /// Throws a [ScopeViolationException] if [c] is outside the
  /// [activeBoundingBox].
  ///
  /// Does nothing when no scope is active ([activeBoundingBox] is `null`).
  void checkCoordinate(Coordinates c) {
    if (_activeBoundingBox != null && !_activeBoundingBox!.contains(c)) {
      throw ScopeViolationException(
        message:
            'Coordinate $c is outside the active scope $_activeBoundingBox',
        violatingCoordinate: c,
        activeBoundingBox: _activeBoundingBox!,
      );
    }
  }

  /// Returns only the places whose coordinates fall within the
  /// [activeBoundingBox].
  ///
  /// Returns [places] unchanged when no scope is active.
  List<Place> filterPlaces(List<Place> places) {
    if (_activeBoundingBox == null) return places;
    return places
        .where((p) => _activeBoundingBox!.contains(p.coordinates))
        .toList();
  }

  /// Returns a [CameraPosition] whose center is clamped to the
  /// [activeBoundingBox].
  ///
  /// Returns [position] unchanged when no scope is active.
  CameraPosition clampCameraPosition(CameraPosition position) {
    if (_activeBoundingBox == null) return position;

    final lat = position.center.latitude.clamp(
      _activeBoundingBox!.southwest.latitude,
      _activeBoundingBox!.northeast.latitude,
    );
    final lng = position.center.longitude.clamp(
      _activeBoundingBox!.southwest.longitude,
      _activeBoundingBox!.northeast.longitude,
    );

    return CameraPosition(
      center: Coordinates(lat, lng),
      zoom: position.zoom,
      bearing: position.bearing,
      tilt: position.tilt,
    );
  }
}
