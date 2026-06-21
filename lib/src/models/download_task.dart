import 'offline_region.dart';

/// Tracks the progress of an in-progress tile download.
class DownloadProgress {
  /// The number of tiles that have been downloaded so far.
  final int downloadedTiles;

  /// The total number of tiles to download.
  final int totalTiles;

  /// The download completion percentage, in [0, 100].
  final int percentage;

  const DownloadProgress({
    required this.downloadedTiles,
    required this.totalTiles,
    required this.percentage,
  });

  @override
  String toString() =>
      'DownloadProgress(downloadedTiles: $downloadedTiles, '
      'totalTiles: $totalTiles, percentage: $percentage)';
}

/// Base class for events emitted during a tile region download.
sealed class DownloadEvent {}

/// Emitted when a download completes successfully.
class DownloadComplete extends DownloadEvent {
  /// The [OfflineRegion] that was downloaded.
  final OfflineRegion region;

  DownloadComplete(this.region);

  @override
  String toString() => 'DownloadComplete(region: $region)';
}

/// Emitted when a download fails.
class DownloadError extends DownloadEvent {
  /// A human-readable error message describing what went wrong.
  final String message;

  DownloadError(this.message);

  @override
  String toString() => 'DownloadError(message: $message)';
}

/// Represents an in-progress or cancellable tile download operation.
class DownloadTask {
  /// The unique identifier for this download task.
  final String id;

  final Stream<DownloadEvent> _events;
  final Stream<DownloadProgress> _progressStream;
  final Future<void> Function() _cancelFn;

  DownloadTask({
    required this.id,
    required Stream<DownloadEvent> events,
    required Stream<DownloadProgress> progressStream,
    required Future<void> Function() cancelFn,
  })  : _events = events,
        _progressStream = progressStream,
        _cancelFn = cancelFn;

  /// The stream of [DownloadEvent]s emitted during the download.
  Stream<DownloadEvent> get events => _events;

  /// The stream of [DownloadProgress] updates emitted as tiles are fetched.
  Stream<DownloadProgress> get progressStream => _progressStream;

  /// Cancels the download.
  Future<void> cancel() => _cancelFn();

  @override
  String toString() => 'DownloadTask(id: $id)';
}
