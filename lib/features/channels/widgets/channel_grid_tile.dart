import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../data/models/saved_channel.dart';

class ChannelGridTile extends StatelessWidget {
  const ChannelGridTile({super.key, required this.channel, this.onTap});
  final SavedChannel channel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: Colors.grey[300],
                  child: CachedNetworkImage(
                    imageUrl: channel.logoUrl,
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    placeholder: (context, url) =>
                        const Icon(Icons.person, size: 32, color: Colors.grey),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.person, size: 32, color: Colors.grey),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              channel.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}