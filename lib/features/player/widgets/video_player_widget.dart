import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';

import '../../../core/player/playback_session.dart';

/// Renders the shared [PlaybackSession] — the player surface for both the
/// streaming player screen and the offline local player. All controller
/// lifecycle (init, quality switch, resume, wakelock, progress) lives in
/// the session; this widget is only a view.
class SessionPlayerView extends StatelessWidget {
  const SessionPlayerView({super.key, required this.session});

  final PlaybackSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        switch (session.status) {
          case PlaybackStatus.idle:
          case PlaybackStatus.loading:
            return AspectRatio(
              aspectRatio: 16 / 9,
              child: const ColoredBox(
                color: Colors.black,
                child: Center(
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              ),
            );
          case PlaybackStatus.failed:
            return _ErrorPanel(session: session);
          case PlaybackStatus.ready:
            final video = session.videoController!;
            final aspectRatio = video.value.aspectRatio == 0
                ? 16 / 9
                : video.value.aspectRatio;
            return AspectRatio(
              aspectRatio: aspectRatio,
              child: Chewie(controller: session.chewie!),
            );
        }
      },
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.session});

  final PlaybackSession session;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white70,
                  size: 36,
                ),
                const SizedBox(height: 10),
                Text(
                  session.errorMessage ?? 'Playback failed.',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: session.retry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Retry stream'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
