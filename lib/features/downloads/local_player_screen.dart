import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/di/injector.dart';
import '../../core/player/playback_session.dart';
import '../player/widgets/video_player_widget.dart';
import 'bloc/downloads_bloc.dart';
import 'bloc/downloads_event.dart';
import '../../../data/downloads/download_paths.dart';
import '../../domain/entities/download.dart';

/// Screen for playing downloaded video or audio files offline.
class LocalPlayerScreen extends StatelessWidget {
  const LocalPlayerScreen({super.key, required this.item});

  final DownloadItem item;

  Future<void> _share(BuildContext context, String path) async {
    try {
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to share file: $e')));
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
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
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Download deleted'), duration: Duration(seconds: 2)),
      );
    }
  }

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

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        // Keep local playback running in the mini-player after back.
        if (didPop) getIt<PlaybackSession>().minimize();
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(
          item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        actions: [
          FutureBuilder<String>(
            future: DownloadsPaths.resolve(item.filePath),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Share / Open in other app',
                icon: const Icon(Icons.share_rounded),
                onPressed: () => _share(context, snapshot.data!),
              );
            },
          ),
          IconButton(
            tooltip: 'Delete download',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _confirmDelete(context),
          ),
        ],
      ),
      body: FutureBuilder<String>(
        future: DownloadsPaths.resolve(item.filePath),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline_rounded, size: 48, color: scheme.error),
                    const SizedBox(height: 12),
                    Text(
                      'Failed to locate file path',
                      style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            );
          }

          final resolvedPath = snapshot.data!;
          final fileExists = File(resolvedPath).existsSync();

          if (!fileExists) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.broken_image_outlined, size: 48, color: scheme.error),
                    const SizedBox(height: 12),
                    Text(
                      'File missing from storage',
                      style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'The local file may have been moved or deleted.',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => _confirmDelete(context),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Remove from Downloads'),
                    ),
                  ],
                ),
              ),
            );
          }

          // Bind the shared playback session to this local file. Idempotent:
          // rebuilding with the same item is a no-op.
          final session = getIt<PlaybackSession>();
          schedulePlayback(() {
            session.load(
              id: 'local:${item.key}',
              filePath: resolvedPath,
              title: item.title,
              author: item.author,
              thumbnailUrl: item.thumbnailUrl,
            );
          });

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              // Player
              Container(
                color: Colors.black,
                child: SessionPlayerView(session: session),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      item.title,
                      style: text.titleMedium?.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Author
                    if (item.author.isNotEmpty)
                      Text(
                        item.author,
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    const SizedBox(height: 14),

                    // Metadata chips row
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Chip(
                          icon: item.type == DownloadType.video
                              ? Icons.videocam_rounded
                              : Icons.audiotrack_rounded,
                          label: item.type == DownloadType.video ? 'Video' : 'Audio',
                          color: scheme.primaryContainer,
                          textColor: scheme.onPrimaryContainer,
                        ),
                        if (item.formatLabel.isNotEmpty)
                          _Chip(
                            label: item.formatLabel,
                            color: scheme.surfaceContainerHighest,
                            textColor: scheme.onSurfaceVariant,
                          ),
                        if (item.fileExtension.isNotEmpty)
                          _Chip(
                            label: item.fileExtension.toUpperCase(),
                            color: scheme.surfaceContainerHighest,
                            textColor: scheme.onSurfaceVariant,
                          ),
                        if (item.totalBytes > 0)
                          _Chip(
                            icon: Icons.storage_rounded,
                            label: _formatBytes(item.totalBytes),
                            color: scheme.surfaceContainerHighest,
                            textColor: scheme.onSurfaceVariant,
                          ),
                        if (item.completedAt != null)
                          _Chip(
                            icon: Icons.calendar_today_rounded,
                            label: _formatDate(item.completedAt),
                            color: scheme.surfaceContainerHighest,
                            textColor: scheme.onSurfaceVariant,
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Actions Row
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () => _share(context, resolvedPath),
                            icon: const Icon(Icons.share_rounded, size: 18),
                            label: const Text('Open / Share'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: () => _confirmDelete(context),
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          label: const Text('Delete'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color, required this.textColor, this.icon});

  final String label;
  final Color color;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: textColor), const SizedBox(width: 4)],
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor),
          ),
        ],
      ),
    );
  }
}
