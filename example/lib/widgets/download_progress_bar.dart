import 'package:flutter/material.dart';
import 'package:flutter_maps_package/flutter_maps_package.dart';

class DownloadProgressBar extends StatelessWidget {
  final Stream<DownloadEvent> events;
  const DownloadProgressBar({super.key, required this.events});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DownloadEvent>(
      stream: events,
      builder: (context, snapshot) {
        final event = snapshot.data;
        if (event == null) return const SizedBox.shrink();
        if (event is DownloadComplete) {
          return const Text('Download complete!',
              style: TextStyle(color: Colors.green));
        }
        if (event is DownloadError) {
          return Text('Error: ${event.message}',
              style: const TextStyle(color: Colors.red));
        }
        return const LinearProgressIndicator();
      },
    );
  }
}
