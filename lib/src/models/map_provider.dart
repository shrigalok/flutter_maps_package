/// Enumerates the supported map providers.
///
/// Used by [Place], [Route], [MapController], [PackageConfig], and the
/// provider-specific adapters to identify which backend is in use.
enum MapProvider {
  /// Google Maps backend (requires a valid API key).
  googleMaps,

  /// OpenStreetMap backend (no API key required).
  osm,
}
