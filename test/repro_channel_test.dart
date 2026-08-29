import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:safitube/core/youtube/youtube_client.dart';

void main() {
  test('repro channel detail error', () async {
    final yt = YoutubeClient.instance;
    const id = 'UCX6OQ3DkcsbYNE6H8uQQuVA';

    try {
      final ch = await yt.channels.get(id);
      // ignore: avoid_print
      print('CHANNELS.GET OK: ${ch.title} logo=${ch.logoUrl} banner=${ch.bannerUrl} subs=${ch.subscribersCount}');
    } catch (e, s) {
      // ignore: avoid_print
      print('CHANNELS.GET ERROR: $e');
      // ignore: avoid_print
      print(s.toString().split('\n').take(8).join('\n'));
    }

    try {
      final about = await yt.channels.getAboutPage(id);
      // ignore: avoid_print
      print('ABOUT OK: title=${about.title} desc=${about.description?.substring(0, 40)}');
    } catch (e, s) {
      // ignore: avoid_print
      print('ABOUT ERROR: $e');
      // ignore: avoid_print
      print(s.toString().split('\n').take(8).join('\n'));
    }
  });
}