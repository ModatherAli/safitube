import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../player/data/models/video_detail.dart';
import '../bloc/downloads_bloc.dart';
import '../bloc/downloads_event.dart';
import '../data/models/download_item.dart';

/// Modal bottom sheet allowing the user to select video or audio format &
/// quality, then dispatch a download request to [DownloadsBloc].
///
/// Video formats without a built-in audio track are paired with the best
/// compatible audio-only stream; the two are downloaded separately and
/// merged with FFmpeg, so every "Video" option produces a file with sound.
class DownloadSheet extends StatefulWidget {
  const DownloadSheet({super.key, required this.detail, this.downloadsBloc});

  final VideoDetail detail;
  final DownloadsBloc? downloadsBloc;

  static Future<void> show(
    BuildContext context, {
    required VideoDetail detail,
    DownloadsBloc? downloadsBloc,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DownloadSheet(
        detail: detail,
        downloadsBloc: downloadsBloc ?? context.read<DownloadsBloc>(),
      ),
    );
  }

  @override
  State<DownloadSheet> createState() => _DownloadSheetState();
}

class _DownloadSheetState extends State<DownloadSheet> {
  DownloadType _selectedType = DownloadType.video;
  DownloadFormat? _selectedFormat;

  @override
  void initState() {
    super.initState();
    _selectDefaultFormat();
  }

  void _selectDefaultFormat() {
    final formats = _currentFormats;
    _selectedFormat = formats.isNotEmpty ? formats.first : null;
  }

  /// Video formats sorted highest resolution first. Both muxed streams and
  /// video-only streams are offered; the latter get audio paired on start.
  List<DownloadFormat> get _videoFormats {
    final list = widget.detail.availableFormats
        .where((f) => f.isVideo)
        .toList();
    list.sort((a, b) {
      final hA = a.height ?? 0;
      final hB = b.height ?? 0;
      if (hA != hB) return hB.compareTo(hA);
      return b.bitrate.compareTo(a.bitrate);
    });
    // Skip redundant duplicate qualities of the same container at the same
    // resolution; keep the highest-bitrate one.
    final seen = <String>{};
    return list
        .where((f) => seen.add('${f.fileExtension}-${f.height}-${f.qualityLabel}'))
        .toList();
  }

  List<DownloadFormat> get _audioFormats {
    final list = widget.detail.availableFormats
        .where((f) => f.isAudioOnly)
        .toList();
    list.sort((a, b) => b.bitrate.compareTo(a.bitrate));
    return list;
  }

  List<DownloadFormat> get _currentFormats =>
      _selectedType == DownloadType.video ? _videoFormats : _audioFormats;

  /// Best audio-only stream compatible with [video]'s container so FFmpeg
  /// can mux without re-encoding (m4a → mp4, opus/webm → webm).
  DownloadFormat? _pairedAudio(DownloadFormat video) {
    final wantsOpus = video.fileExtension == 'webm';
    final candidates = _audioFormats.where((a) {
      final ext = a.fileExtension.toLowerCase();
      return wantsOpus ? (ext == 'webm' || ext == 'opus') : (ext == 'm4a' || ext == 'mp4' || ext == 'aac');
    }).toList();
    if (candidates.isEmpty) candidates.addAll(_audioFormats);
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.bitrate.compareTo(a.bitrate));
    return candidates.first;
  }

  void _startDownload() {
    final format = _selectedFormat;
    if (format == null) return;

    final bloc = widget.downloadsBloc ?? context.read<DownloadsBloc>();
    final audio = _selectedType == DownloadType.video
        ? _pairedAudio(format)
        : null;

    final request = DownloadRequest(
      videoId: widget.detail.videoId,
      title: widget.detail.title,
      author: widget.detail.author,
      thumbnailUrl: widget.detail.thumbnailUrl,
      type: _selectedType,
      format: DownloadFormatSnapshot(
        qualityLabel: format.qualityLabel.isNotEmpty
            ? format.qualityLabel
            : (_selectedType == DownloadType.video ? 'Standard' : 'Audio'),
        fileExtension: format.fileExtension.isNotEmpty
            ? format.fileExtension
            : (_selectedType == DownloadType.video ? 'mp4' : 'm4a'),
        url: format.url,
        sizeBytes: format.sizeBytes,
        itag: format.itag,
      ),
      audioFormat: audio == null
          ? null
          : DownloadFormatSnapshot(
              qualityLabel: _audioLabel(audio),
              fileExtension: audio.fileExtension,
              url: audio.url,
              sizeBytes: audio.sizeBytes,
              itag: audio.itag,
            ),
    );

    HapticFeedback.mediumImpact();
    bloc.add(DownloadsItemRequested(request));
    Navigator.of(context).pop();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Downloading "${widget.detail.title}" (${format.qualityLabel.isNotEmpty ? format.qualityLabel : format.fileExtension.toUpperCase()})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  String _audioLabel(DownloadFormat audio) {
    if (audio.qualityLabel.isNotEmpty) return audio.qualityLabel;
    final kbps = (audio.bitrate / 1000).round();
    return kbps > 0 ? '${kbps}kbps' : 'audio';
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '';
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '$bytes B';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final formats = _currentFormats;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.82),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header: thumbnail & title
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 80,
                      height: 52,
                      child: CachedNetworkImage(
                        imageUrl: widget.detail.thumbnailUrl,
                        fit: BoxFit.cover,
                        errorWidget: (context, url, error) => Container(
                          color: scheme.surfaceContainerHighest,
                          child: const Icon(Icons.broken_image_rounded, size: 20),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.detail.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.detail.author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // Type Selector: Video vs Audio
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: SegmentedButton<DownloadType>(
                segments: const [
                  ButtonSegment(
                    value: DownloadType.video,
                    label: Text('Video'),
                    icon: Icon(Icons.videocam_rounded, size: 18),
                  ),
                  ButtonSegment(
                    value: DownloadType.audio,
                    label: Text('Audio Only'),
                    icon: Icon(Icons.audiotrack_rounded, size: 18),
                  ),
                ],
                selected: {_selectedType},
                onSelectionChanged: (set) {
                  if (set.isNotEmpty && set.first != _selectedType) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedType = set.first;
                      _selectDefaultFormat();
                    });
                  }
                },
              ),
            ),

            // Formats List
            Flexible(
              child: formats.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28.0),
                      child: Center(
                        child: Text(
                          _selectedType == DownloadType.video
                              ? 'No downloadable video formats found.'
                              : 'No downloadable audio formats found.',
                          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      itemCount: formats.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final f = formats[index];
                        final isSelected = _selectedFormat == f;
                        final audio = _selectedType == DownloadType.video
                            ? _pairedAudio(f)
                            : null;
                        final sizeBytes =
                            f.sizeBytes + (audio?.sizeBytes ?? 0);
                        final sizeText = _formatBytes(sizeBytes);
                        final label = f.qualityLabel.isNotEmpty
                            ? f.qualityLabel
                            : (_selectedType == DownloadType.video
                                  ? '${f.height ?? 0}p'
                                  : 'Audio');
                        final hasBuiltInAudio = f.hasAudio;
                        final subtitle = _selectedType == DownloadType.video
                            ? '${f.fileExtension.toUpperCase()} · ${hasBuiltInAudio ? 'with sound' : 'merged with audio'}'
                            : '${f.fileExtension.toUpperCase()} · ${_audioLabel(f)}';

                        return InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedFormat = f);
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? scheme.primaryContainer.withValues(alpha: 0.4)
                                  : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected ? scheme.primary : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.radio_button_off_rounded,
                                  color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
                                  size: 20,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            label,
                                            style: text.titleSmall?.copyWith(
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                            ),
                                          ),
                                          if (!hasBuiltInAudio) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 5,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: scheme.tertiaryContainer.withValues(
                                                  alpha: 0.6,
                                                ),
                                                borderRadius: BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                'HD',
                                                style: text.labelSmall?.copyWith(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w700,
                                                  color: scheme.onTertiaryContainer,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        subtitle,
                                        style: text.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (sizeText.isNotEmpty)
                                  Text(
                                    sizeText,
                                    style: text.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Action Button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: FilledButton.icon(
                onPressed: _selectedFormat != null ? _startDownload : null,
                icon: const Icon(Icons.download_rounded, size: 20),
                label: Text(
                  _selectedType == DownloadType.video ? 'Download Video' : 'Download Audio',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
