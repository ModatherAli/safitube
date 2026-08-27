import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// Singleton provider for YoutubeExplode.
/// Sharing instance avoids multiple YoutubeHttpClient allocations.
class YoutubeClient {
  YoutubeClient._();
  static final YoutubeExplode instance = YoutubeExplode();
}
