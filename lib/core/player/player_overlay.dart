import 'package:flutter/material.dart';

import 'playback_session.dart';

/// Widget passed to Chewie's `overlay` slot: renders above the video in
/// BOTH normal and fullscreen, giving the double-tap seek and the
/// end-of-playback replay button parity across modes.
class PlaybackOverlay extends StatelessWidget {
  const PlaybackOverlay({super.key, required this.session});

  final PlaybackSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            return Stack(
              fit: StackFit.expand,
              children: [
                // Double-tap seek (+10s right half, -10s left half). Only a
                // double-tap recognizer is registered, so single taps fall
                // through to Chewie's controls.
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onDoubleTapDown: (details) => _onDoubleTapDown(
                      details,
                      size,
                    ),
                  ),
                ),

                if (session.seekDelta != null)
                  Center(child: _SeekIndicator(delta: session.seekDelta!)),

                if (session.ended)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black54,
                      child: Center(
                        child: TextButton.icon(
                          onPressed: session.replay,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.black38,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                          ),
                          icon: const Icon(Icons.replay_rounded, size: 26),
                          label: const Text(
                            'Replay',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  void _onDoubleTapDown(TapDownDetails details, Size size) {
    if (size.width <= 0) return;
    final forward = details.localPosition.dx > size.width / 2;
    session.seekBy(forward ? 10 : -10);
  }
}

/// Animated seek indicator shown on double-tap (+10s / -10s).
class _SeekIndicator extends StatelessWidget {
  const _SeekIndicator({required this.delta});
  final int delta;

  @override
  Widget build(BuildContext context) {
    final forward = delta > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            forward ? Icons.forward_10_rounded : Icons.replay_10_rounded,
            color: Colors.white,
            size: 26,
          ),
          const SizedBox(width: 6),
          Text(
            '${forward ? '+' : '-'}10s',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
