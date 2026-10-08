import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A network thumbnail that walks a candidate ladder when an image fails to
/// load, ending in a broken-image placeholder. Shared by every video /
/// channel / playlist surface in the app.
class ResilientThumbnail extends StatefulWidget {
  const ResilientThumbnail({
    super.key,
    required this.candidates,
    this.fit = BoxFit.cover,
  });

  /// Ordered URLs to try. The widget advances on each load error.
  final List<String> candidates;
  final BoxFit fit;

  @override
  State<ResilientThumbnail> createState() => _ResilientThumbnailState();
}

class _ResilientThumbnailState extends State<ResilientThumbnail> {
  int _currentIndex = 0;

  /// URL that already triggered an advance, so parent rebuilds (which
  /// re-invoke the errorWidget builder for the same failure) don't skip
  /// valid candidates.
  String? _failedUrl;

  @override
  void didUpdateWidget(ResilientThumbnail oldWidget) {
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
    final scheme = Theme.of(context).colorScheme;
    if (_currentIndex >= widget.candidates.length || widget.candidates.isEmpty) {
      return Container(
        color: scheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(
          Icons.image_outlined,
          size: 24,
          color: scheme.onSurfaceVariant,
        ),
      );
    }

    final url = widget.candidates[_currentIndex];
    return CachedNetworkImage(
      key: ValueKey(url),
      imageUrl: url,
      fit: widget.fit,
      placeholder: (context, url) =>
          Container(color: scheme.surfaceContainerHighest),
      errorWidget: (context, url, error) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _onError(url));
        return Container(color: scheme.surfaceContainerHighest);
      },
    );
  }
}
