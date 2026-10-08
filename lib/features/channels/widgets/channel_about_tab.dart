import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../domain/entities/channel.dart';

/// About tab: description, stats and links.
class ChannelAboutTabView extends StatelessWidget {
  const ChannelAboutTabView({super.key, required this.detail});

  final ChannelDetail detail;

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Description Card
        if (detail.description.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'About Channel',
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    detail.description,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Channel Stats Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stats & Info',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (detail.subscriberCountLabel.isNotEmpty)
                  ChannelRowInfo(
                    icon: Icons.people_outline_rounded,
                    label: 'Subscribers',
                    value: detail.subscriberCountLabel,
                  ),
                if (detail.videoCountLabel.isNotEmpty) ...[
                  const Divider(height: 16),
                  ChannelRowInfo(
                    icon: Icons.video_library_outlined,
                    label: 'Videos',
                    value: detail.videoCountLabel,
                  ),
                ],
                if (detail.handle.isNotEmpty) ...[
                  const Divider(height: 16),
                  ChannelRowInfo(
                    icon: Icons.alternate_email_rounded,
                    label: 'Handle',
                    value: detail.handle,
                  ),
                ],
                if (detail.country != null && detail.country!.isNotEmpty) ...[
                  const Divider(height: 16),
                  ChannelRowInfo(
                    icon: Icons.public_outlined,
                    label: 'Country',
                    value: detail.country!,
                  ),
                ],
              ],
            ),
          ),
        ),

        // Links Card
        if (detail.links.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Links',
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final link in detail.links)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.link_rounded, color: scheme.primary),
                      title: Text(
                        link.title,
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        link.url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      onTap: () => _openUrl(link.url),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ChannelRowInfo extends StatelessWidget {
  const ChannelRowInfo({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Text(
          label,
          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const Spacer(),
        Text(
          value,
          style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
