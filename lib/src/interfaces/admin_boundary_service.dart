import '../models/admin_unit.dart';

/// Service for querying administrative boundary data.
abstract class AdminBoundaryService {
  /// Returns [AdminUnit] objects for [countryCode] at [level].
  ///
  /// [countryCode] should be an ISO 3166-1 alpha-2 code (e.g. `'US'`).
  ///
  /// Returns an empty list if the country or level has no data. Never throws.
  Future<List<AdminUnit>> getAdminUnits(String countryCode, AdminLevel level);
}
