import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../data/models/search_item.dart';

class VideoTile extends StatelessWidget {
  const VideoTile({super.key, required this.item, this.onTap});
  final VideoSearchItem item;
  final VoidCallback? onTap;

  static List<String> _getThumbnailCandidates(String videoId, String mainUrl) {
    return [
      if (mainUrl.isNotEmpty) mainUrl,
      'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
      'https://img.youtube.com/vi/$videoId/hqdefault.jpg',
      'https://img.youtube.com/vi/$videoId/mqdefault.jpg',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final thumbnails = _getThumbnailCandidates(item.videoId, item.thumbnailUrl);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail container
            SizedBox(
              width: 148,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _ResilientThumbnail(
                        candidates: thumbnails,
                        surfaceContainer: scheme.surfaceContainerHighest,
                        iconColor: scheme.onSurfaceVariant,
                      ),
                      if (item.durationLabel.isNotEmpty)
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.durationLabel,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ),
                      if (item.isLive)
                        Positioned(
                          left: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.error,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.circle,
                                  size: 6,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'LIVE',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Video details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _subTitle(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _subTitle() {
    final parts = <String>[];
    if (item.viewCount > 0) {
      parts.add(_formatViews(item.viewCount));
    }
    if (item.uploadDateLabel != null && item.uploadDateLabel!.isNotEmpty) {
      parts.add(item.uploadDateLabel!);
    }
    return parts.join(' • ');
  }

  String _formatViews(int views) {
    if (views >= 1000000) {
      return '${_compact(views / 1000000)}M views';
    }
    if (views >= 1000) {
      return '${_compact(views / 1000)}K views';
    }
    return '$views views';
  }

  /// Drops a trailing ".0" so 7000000 shows as "7M" instead of "7.0M".
  String _compact(double value) {
    final fixed = value.toStringAsFixed(1);
    return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }
}

class _ResilientThumbnail extends StatefulWidget {
  const _ResilientThumbnail({
    required this.candidates,
    required this.surfaceContainer,
    required this.iconColor,
  });

  final List<String> candidates;
  final Color surfaceContainer;
  final Color iconColor;

  @override
  State<_ResilientThumbnail> createState() => _ResilientThumbnailState();
}

class _ResilientThumbnailState extends State<_ResilientThumbnail> {
  int _currentIndex = 0;

  /// URL that already triggered an advance, so parent rebuilds (which
  /// re-invoke the errorWidget builder for the same failure) don't skip
  /// valid candidates.
  String? _failedUrl;

  @override
  void didUpdateWidget(_ResilientThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.candidates, widget.candidates)) {
      _currentIndex = 0;
      _failedUrl = null;
    }
  }

  void _onError(String url) {
    if (_failedUrl == url) return;
    _failedUrl = url;
    if (mounted) {
      setState(() => _currentIndex++);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_currentIndex >= widget.candidates.length) {
      return Container(
        color: widget.surfaceContainer,
        child: Icon(
          Icons.broken_image_outlined,
          size: 24,
          color: widget.iconColor,
        ),
      );
    }

    final url = widget.candidates[_currentIndex];
    return CachedNetworkImage(
      key: ValueKey(url),
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (context, url) => Container(color: widget.surfaceContainer),
      errorWidget: (context, url, error) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _onError(url));
        return Container(color: widget.surfaceContainer);
      },
    );
  }
}
