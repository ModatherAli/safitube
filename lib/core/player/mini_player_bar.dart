import 'package:flutter/material.dart';

import '../di/injector.dart';
import '../router/app_router.dart';
import '../widgets/resilient_thumbnail.dart';
import 'playback_session.dart';

/// Floating bar shown above the bottom navigation while playback continues
/// with the player route closed. Tap re-expands the player; the close
/// button is the only full teardown of the session.
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final session = getIt<PlaybackSession>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        if (!session.isActive || !session.minimized) {
          return const SizedBox.shrink();
        }

        return Material(
          color: scheme.surfaceContainerHigh,
          elevation: 4,
          child: InkWell(
            onTap: () => context.openVideo(
              session.videoId!,
              title: session.title,
            ),
            child: SizedBox(
              height: 64,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 72,
                      height: 40,
                      child: ResilientThumbnail(
                        candidates: [
                          if (session.thumbnailUrl != null &&
                              session.thumbnailUrl!.isNotEmpty)
                            session.thumbnailUrl!,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.title ?? 'Playing',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (session.author != null &&
                            session.author!.isNotEmpty)
                          Text(
                            session.author!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: session.videoController?.value.isPlaying ?? false
                        ? 'Pause'
                        : 'Play',
                    icon: Icon(
                      (session.videoController?.value.isPlaying ?? false)
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    onPressed: session.togglePlayPause,
                  ),
                  IconButton(
                    tooltip: 'Close player',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: session.stop,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
