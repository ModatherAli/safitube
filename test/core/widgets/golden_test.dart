import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/core/theme/app_theme.dart';
import 'package:safitube/core/widgets/state_views.dart';
import 'package:safitube/domain/entities/search_item.dart';
import 'package:safitube/features/home/widgets/video_tile.dart';

void main() {
  const video = VideoSearchItem(
    videoId: 'abc123',
    title: 'A video title that is long enough to wrap to two lines',
    author: 'Channel Name',
    channelId: 'UC1',
    viewCount: 7340000,
    durationLabel: '12:34',
    thumbnailUrl: '',
    uploadDateLabel: '2 days ago',
  );

  testWidgets('VideoTile renders without crashing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: VideoTile(item: video)),
      ),
    );
    await tester.pump();
    expect(find.byType(VideoTile), findsOneWidget);
  });

  testWidgets('ErrorView renders without crashing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: const ErrorView(message: 'Network error — check your connection.'),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ErrorView), findsOneWidget);
  });

  testWidgets('EmptyState renders without crashing', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: const EmptyState(title: 'No results', hint: 'Try another search.'),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(EmptyState), findsOneWidget);
  });
}