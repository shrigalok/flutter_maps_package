/// A unique key identifying a map tile by its zoom level and tile coordinates.
///
/// - `z`: the zoom level
/// - `x`: the tile column index
/// - `y`: the tile row index
typedef TileKey = ({int z, int x, int y});
