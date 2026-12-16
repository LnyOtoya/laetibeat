import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

rust.UiTrack _track(int index) => rust.UiTrack(
  id: 'track-$index',
  title: 'Track $index',
  artist: 'Artist $index',
  album: 'Album',
  albumArtist: 'Artist',
  albumId: 'album',
  artistId: 'artist',
  duration: '1:00',
  durationSeconds: BigInt.from(60),
  path: '',
  source: 'local',
  sourceId: 'local',
);

class _FakeQueueNotifier extends PlayerNotifier {
  @override
  PlayerState build() => PlayerState(
    queue: <rust.UiTrack>[_track(0), _track(1), _track(2), _track(3)],
    currentIndex: 2,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'queue removal, play-next and reorder keep current track stable',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          playerProvider.overrideWith(_FakeQueueNotifier.new),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(playerProvider.notifier);

      notifier.removeFromQueue(0);
      expect(
        container.read(playerProvider).queue.map((track) => track.id),
        <String>['track-1', 'track-2', 'track-3'],
      );
      expect(container.read(playerProvider).currentIndex, 1);
      expect(container.read(playerProvider).current?.id, 'track-2');

      notifier.moveToNextInQueue(0);
      expect(
        container.read(playerProvider).queue.map((track) => track.id),
        <String>['track-2', 'track-1', 'track-3'],
      );
      expect(container.read(playerProvider).current?.id, 'track-2');

      notifier.reorderQueue(2, 0);
      expect(
        container.read(playerProvider).queue.map((track) => track.id),
        <String>['track-3', 'track-2', 'track-1'],
      );
      expect(container.read(playerProvider).current?.id, 'track-2');
      expect(container.read(playerProvider).currentIndex, 1);
    },
  );
}
