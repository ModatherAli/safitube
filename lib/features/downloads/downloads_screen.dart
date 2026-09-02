import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import 'bloc/downloads_bloc.dart';
import 'bloc/downloads_event.dart';
import 'bloc/downloads_state.dart';
import 'data/download_paths.dart';
import 'data/models/download_item.dart';
import 'local_player_screen.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  static Route<void> route() {
    return MaterialPageRoute(builder: (context) => const DownloadsScreen());
  }

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  int _filterIndex = 0; // 0 = All, 1 = Videos, 2 = Audio

  List<DownloadItem> _applyFilter(List<DownloadItem> items) {
    if (_filterIndex == 1) {
      return items.where((i) => i.type == DownloadType.video).toList();
    }
    if (_filterIndex == 2) {
      return items.where((i) => i.type == DownloadType.audio).toList();
    }
    return items;
  }

  Future<void> _shareFile(BuildContext context, DownloadItem item) async {
    try {
      final path = await DownloadsPaths.resolve(item.filePath);
      final file = File(path);
      if (!await file.exists()) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('File not found on disk')));
        }
        return;
      }
      await SharePlus.instance.share(ShareParams(files: [XFile(path)], text: item.title));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to share: $e')));
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context, DownloadItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Download?'),
        content: Text('Delete "${item.title}" from your device?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete')),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<DownloadsBloc>().add(DownloadsDeleteRequested(item.key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: BlocBuilder<DownloadsBloc, DownloadsState>(
        builder: (context, state) {
          final allItems = state.items;
          final items = _applyFilter(allItems);

          if (allItems.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.cloud_download_outlined, size: 40, color: scheme.primary),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'No downloads yet',
                      style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Downloaded videos and audio will appear here for offline playback without ads or network access.',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              // Filter chips row
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    _FilterTab(
                      label: 'All (${allItems.length})',
                      isSelected: _filterIndex == 0,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _filterIndex = 0);
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterTab(
                      label:
                          'Videos (${allItems.where((i) => i.type == DownloadType.video).length})',
                      isSelected: _filterIndex == 1,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _filterIndex = 1);
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterTab(
                      label:
                          'Audio (${allItems.where((i) => i.type == DownloadType.audio).length})',
                      isSelected: _filterIndex == 2,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _filterIndex = 2);
                      },
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Items list
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          'No items matching this filter.',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: items.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return _DownloadTile(
                            item: item,
                            onTap: () {
                              if (item.isCompleted) {
                                Navigator.of(context).push(LocalPlayerScreen.route(item));
                              }
                            },
                            onPause: () => context.read<DownloadsBloc>().add(
                              DownloadsPauseRequested(item.key),
                            ),
                            onResume: () => context.read<DownloadsBloc>().add(
                              DownloadsResumeRequested(item.key),
                            ),
                            onShare: () => _shareFile(context, item),
                            onDelete: () => _confirmDelete(context, item),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({required this.label, required this.isSelected, required this.onTap});

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: isSelected ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _DownloadTile extends StatelessWidget {
  const _DownloadTile({
    required this.item,
    required this.onTap,
    required this.onPause,
    required this.onResume,
    required this.onShare,
    required this.onDelete,
  });

  final DownloadItem item;
  final VoidCallback onTap;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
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

  String _formatEta(int? seconds) {
    if (seconds == null || seconds <= 0) return '';
    if (seconds >= 3600) {
      final h = seconds ~/ 3600;
      final m = (seconds % 3600) ~/ 60;
      return '${h}h ${m}m left';
    }
    if (seconds >= 60) {
      final m = seconds ~/ 60;
      final s = seconds % 60;
      return '${m}m ${s}s left';
    }
    return '${seconds}s left';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    final showProgress =
        item.status == DownloadStatus.pending ||
        item.status == DownloadStatus.downloading ||
        item.status == DownloadStatus.merging;

    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: item.isCompleted ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Thumbnail
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 104,
                      height: 64,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedNetworkImage(
                            imageUrl: item.thumbnailUrl,
                            fit: BoxFit.cover,
                            errorWidget: (context, url, error) => Container(
                              color: scheme.surfaceContainerHighest,
                              child: const Icon(Icons.broken_image_rounded, size: 24),
                            ),
                          ),
                          Positioned(
                            bottom: 4,
                            right: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                item.type == DownloadType.video
                                    ? (item.formatLabel.isNotEmpty ? item.formatLabel : 'VIDEO')
                                    : 'AUDIO',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Title & info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.author.isNotEmpty ? item.author : 'YouTube',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.fileExtension.toUpperCase()} • ${_formatBytes(item.totalBytes > 0 ? item.totalBytes : item.receivedBytes)}',
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Trailing controls
                  if (showProgress)
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: item.status == DownloadStatus.pending
                          ? 'Cancel download'
                          : 'Pause download',
                      onPressed: onPause,
                    )
                  else if (item.status == DownloadStatus.paused)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.play_arrow_rounded),
                          tooltip: 'Resume download',
                          onPressed: onResume,
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          tooltip: 'Delete',
                          onPressed: onDelete,
                        ),
                      ],
                    )
                  else if (item.status == DownloadStatus.failed)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.refresh_rounded),
                          tooltip: 'Retry download',
                          onPressed: onResume,
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          tooltip: 'Delete',
                          onPressed: onDelete,
                        ),
                      ],
                    )
                  else
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded),
                      onSelected: (value) {
                        switch (value) {
                          case 'play':
                            onTap();
                            break;
                          case 'share':
                            onShare();
                            break;
                          case 'delete':
                            onDelete();
                            break;
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'play',
                          child: Row(
                            children: [
                              Icon(Icons.play_arrow_rounded, size: 18),
                              SizedBox(width: 8),
                              Text('Play Offline'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'share',
                          child: Row(
                            children: [
                              Icon(Icons.share_rounded, size: 18),
                              SizedBox(width: 8),
                              Text('Share / Open in App'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded, size: 18),
                              SizedBox(width: 8),
                              Text('Delete'),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),

              // Progress bar while queued/transferring/merging
              if (showProgress) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: item.status == DownloadStatus.downloading
                        ? item.progress
                        : null,
                    minHeight: 4,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      switch (item.status) {
                        DownloadStatus.pending => 'Queued…',
                        DownloadStatus.merging => 'Merging…',
                        DownloadStatus.downloading =>
                          '${(item.progress * 100).toInt()}%',
                        _ => '',
                      },
                      style: text.bodySmall?.copyWith(
                        fontSize: 11,
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      item.status == DownloadStatus.downloading
                          ? [
                              if (item.totalBytes > 0)
                                '${_formatBytes(item.receivedBytes)} / ${_formatBytes(item.totalBytes)}',
                              if (item.speedBytesPerSec > 0)
                                '${_formatBytes(item.speedBytesPerSec)}/s',
                              _formatEta(item.etaSeconds),
                            ].where((s) => s.isNotEmpty).join(' • ')
                          : item.totalBytes > 0
                              ? _formatBytes(item.totalBytes)
                              : '',
                      style: text.bodySmall?.copyWith(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],

              // Paused banner
              if (item.status == DownloadStatus.paused) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.pause_circle_outline_rounded,
                        size: 14, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Text(
                      'Paused${item.receivedBytes > 0 ? ' · ${_formatBytes(item.receivedBytes)} downloaded' : ''}',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],

              // Error display
              if (item.status == DownloadStatus.failed) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.error_outline_rounded, size: 14, color: scheme.error),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.error ?? 'Download failed',
                        style: TextStyle(
                          color: scheme.error,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
