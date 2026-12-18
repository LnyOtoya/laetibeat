import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/playback/laetibeat_audio_handler.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/player/player_provider.dart';

class _MutablePlayerNotifier extends PlayerNotifier {
  _MutablePlayerNotifier(this.initialState);

  final PlayerState initialState;

  @override
  PlayerState build() => initialState;

  void update(PlayerState next) {
    state = next;
  }
}

rust.UiTrack _track(String source) {
  return rust.UiTrack(
    id: 'same-id',
    title: 'Track',
    artist: 'Artist',
    album: 'Album',
    albumArtist: 'Artist',
    albumId: 'album-1',
    artistId: 'artist-1',
    duration: '1:00',
    durationSeconds: BigInt.from(60),
    path: '',
    source: source,
    sourceId: source,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'media item refreshes on source identity and engine duration changes',
    () async {
      final notifier = _MutablePlayerNotifier(
        PlayerState(
          queue: <rust.UiTrack>[_track('netease')],
          duration: const Duration(minutes: 1),
        ),
      );
      final container = ProviderContainer(
        overrides: [playerProvider.overrideWith(() => notifier)],
      );
      final handler = LaetibeatAudioHandler(container);
      final items = <MediaItem?>[];
      final subscription = handler.mediaItem.listen(items.add);
      addTearDown(() async {
        await subscription.cancel();
        await handler.disposeHandler();
        container.dispose();
      });

      await Future<void>.delayed(Duration.zero);
      expect(items.last?.extras?['source'], 'netease');

      notifier.update(
        PlayerState(
          queue: <rust.UiTrack>[_track('netease')],
          duration: const Duration(minutes: 3),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(items.last?.duration, const Duration(minutes: 3));

      notifier.update(
        PlayerState(
          queue: <rust.UiTrack>[_track('qq')],
          duration: const Duration(minutes: 3),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(items.last?.extras?['source'], 'qq');
    },
  );
}
