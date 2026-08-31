import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/features/channels/data/models/saved_channel.dart';
import 'package:safitube/features/channels/widgets/channel_grid_tile.dart';

void main() {
  // Mirrors the worst case that caused the RenderFlex overflow: a
  // 3-column layout on a ~360dp-wide phone (~109x152 tile) with a
  // long channel title wrapping to 2 lines.
  const tileWidth = 109.0;
  const longTitle = 'Very Long Channel Name That Wraps';

  SavedChannel channel({String title = longTitle}) => SavedChannel(
    channelId: 'id',
    title: title,
    logoUrl: '',
    bannerUrl: '',
    subscriberCount: 1234567,
    savedAt: DateTime.fromMillisecondsSinceEpoch(0),
  );

  Future<void> pumpTile(
    WidgetTester tester, {
    required double height,
    SavedChannel? savedChannel,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: tileWidth,
              height: height,
              child: ChannelGridTile(
                channel: savedChannel ?? channel(),
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('no overflow at 3-column grid tile size (109 x 152)', (
    tester,
  ) async {
    await pumpTile(tester, height: tileWidth / 0.72);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no overflow at old tighter tile size (109 x 133)', (
    tester,
  ) async {
    // Even at the previous, tighter height the tile must not throw;
    // the Flexible texts elide instead of overflowing.
    await pumpTile(tester, height: tileWidth / 0.82);
    expect(tester.takeException(), isNull);
  });

  testWidgets('title is rendered inside AutoSizeText', (tester) async {
    await pumpTile(tester, height: tileWidth / 0.72);
    expect(find.byType(AutoSizeText), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == longTitle,
      ),
      findsOneWidget,
    );
  });
}