import 'dart:async';

import '../models/download_task.dart';
import '../models/offline_region.dart';

/// Internal implementation that drives a tile download loop.
///
/// Wraps two broadcast stream controllers:
/// - [progressStream]: emits [DownloadProgress] updates as tiles are fetched.
/// - [events]: emits [DownloadEvent] ([DownloadComplete] or [DownloadError]).
///
/// Not exported from the public barrel — consumers interact through the
/// [DownloadTask] returned by [toDownloadTask].
class DownloadTaskImpl {
  /// The unique identifier for this download task.
  final String id;

  final StreamController<DownloadEvent> _eventController =
      StreamController<DownloadEvent>.broadcast();

  final StreamController<DownloadProgress> _progressController =
      StreamController<DownloadProgress>.broadcast();

  bool _cancelled = false;

  DownloadTaskImpl(this.id);

  /// The stream of [DownloadEvent]s ([DownloadComplete], [DownloadError]).
  Stream<DownloadEvent> get events => _eventController.stream;

  /// The stream of [DownloadProgress] updates.
  Stream<DownloadProgress> get progressStream => _progressController.stream;

  /// Whether [cancel] has been called.
  bool get isCancelled => _cancelled;

  /// Signals the download loop to stop after the current tile.
  ///
  /// Already-cached tiles are retained.
  Future<void> cancel() async {
    _cancelled = true;
  }

  /// Emits a [DownloadProgress] update onto [progressStream].
  void emitProgress(int downloaded, int total) {
    if (_progressController.isClosed) return;
    final pct =
        total > 0 ? ((downloaded / total) * 100).round().clamp(0, 100) : 0;
    _progressController.add(DownloadProgress(
      downloadedTiles: downloaded,
      totalTiles: total,
      percentage: pct,
    ));
  }

  /// Emits [DownloadComplete] and closes both streams.
  void emitComplete(OfflineRegion region) {
    if (_eventController.isClosed) return;
    _eventController.add(DownloadComplete(region));
    _eventController.close();
    _progressController.close();
  }

  /// Emits [DownloadError] and closes both streams.
  void emitError(String message) {
    if (_eventController.isClosed) return;
    _eventController.add(DownloadError(message));
    _eventController.close();
    _progressController.close();
  }

  /// Wraps this impl in the public-facing [DownloadTask].
  DownloadTask toDownloadTask() {
    return DownloadTask(
      id: id,
      events: events,
      progressStream: progressStream,
      cancelFn: cancel,
    );
  }
}
