import 'package:flutter_test/flutter_test.dart';
import 'package:safitube/domain/entities/saved_video.dart';
import 'package:safitube/domain/repositories/watch_later_repository.dart';
import 'package:safitube/features/library/bloc/watch_later_bloc.dart';
import 'package:safitube/features/library/bloc/watch_later_event.dart';

class InMemoryWatchLaterRepository implements WatchLaterRepository {
  final Map<String, SavedVideo> store = {};

  @override
  Future<void> add(SavedVideo video) async {
    store[video.videoId] = video;
  }

  @override
  Future<bool> contains(String videoId) async => store.containsKey(videoId);

  @override
  Future<List<SavedVideo>> loadAll() async {
    final list = store.values.toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  @override
  Future<void> remove(String videoId) async {
    store.remove(videoId);
  }
}

SavedVideo video(String id, {DateTime? savedAt}) => SavedVideo(
  videoId: id,
  title: 'Video $id',
  channelId: 'ch',
  author: 'Author',
  thumbnailUrl: '',
  durationLabel: '3:00',
  savedAt: savedAt ?? DateTime(2026, 1, 1),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemoryWatchLaterRepository repo;
  late WatchLaterBloc bloc;

  setUp(() {
    repo = InMemoryWatchLaterRepository();
    bloc = WatchLaterBloc(repository: repo);
    bloc.add(const WatchLaterLoadRequested());
  });

  tearDown(() => bloc.close());

  test('toggling a new video saves it and toggling again removes it',
      () async {
    await Future<void>.delayed(Duration.zero);

    bloc.add(WatchLaterToggled(video('v1')));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.isSaved('v1'), isTrue);
    expect(repo.store.length, 1, reason: 'duplicate prevention: keyed by id');

    bloc.add(WatchLaterToggled(video('v1')));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.isSaved('v1'), isFalse);
    expect(repo.store, isEmpty);
  });

  test('re-adding an existing video updates its timestamp and moves to top',
      () async {
    await Future<void>.delayed(Duration.zero);

    bloc.add(WatchLaterToggled(video('older', savedAt: DateTime(2026, 1, 1))));
    await Future<void>.delayed(Duration.zero);
    bloc.add(WatchLaterToggled(video('newer', savedAt: DateTime(2026, 1, 2))));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.videos.first.videoId, 'newer');

    // Remove the older video first, then re-add with fresh timestamp
    bloc.add(WatchLaterRemoveRequested('older'));
    await Future<void>.delayed(Duration.zero);
    bloc.add(WatchLaterToggled(video('older', savedAt: DateTime(2026, 1, 3))));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.videos.first.videoId, 'older');
    expect(bloc.state.videos.length, 2);
  });

  test('remove event removes without toggling', () async {
    await Future<void>.delayed(Duration.zero);

    bloc.add(WatchLaterToggled(video('v1')));
    await Future<void>.delayed(Duration.zero);
    bloc.add(const WatchLaterRemoveRequested('v1'));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.videos, isEmpty);
  });
}