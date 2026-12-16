import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/providers/playback_backend_provider.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/features/settings/fade_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlaybackBackend implements PlaybackBackend {
  final _position = StreamController<Duration>.broadcast(sync: true);
  final _duration = StreamController<Duration>.broadcast(sync: true);
  final _playing = StreamController<bool>.broadcast(sync: true);
  final _completed = StreamController<void>.broadcast(sync: true);
  final List<double> volumes = <double>[];
  int playCount = 0;
  int pauseCount = 0;

  @override
  Stream<Duration> get positionStream => _position.stream;
  @override
  Stream<Duration> get durationStream => _duration.stream;
  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<void> get completedStream => _completed.stream;
  @override
  Stream<PlaybackPhase> get phaseStream => const Stream<PlaybackPhase>.empty();
  @override
  Stream<Duration> get bufferedPositionStream => const Stream<Duration>.empty();
  @override
  Stream<String> get errorStream => const Stream<String>.empty();
  @override
  Stream<AudioDeviceInfo> get audioDeviceStream =>
      const Stream<AudioDeviceInfo>.empty();
  @override
  Stream<List<AudioDeviceInfo>> get audioDevicesStream =>
      const Stream<List<AudioDeviceInfo>>.empty();
  @override
  Stream<AudioParamsInfo> get audioParamsStream =>
      const Stream<AudioParamsInfo>.empty();
  @override
  Stream<double?> get audioBitrateStream => const Stream<double?>.empty();

  @override
  Future<void> open(PlaybackTrack track, {bool play = true}) async {
    _duration.add(track.fallbackDuration);
    if (play) await this.play();
  }

  @override
  Future<void> play() async {
    playCount++;
    _playing.add(true);
  }

  @override
  void onPauseRequested() {}

  @override
  Future<void> pause() async {
    pauseCount++;
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    _position.add(position);
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
  }

  @override
  Future<void> setAudioDevice(String id) async {}

  @override
  Future<void> stop() => pause();

  @override
  Future<void> dispose() async {
    await _position.close();
    await _duration.close();
    await _playing.close();
    await _completed.close();
  }
}

class _MemoryPlaybackSnapshotStore extends PlaybackSnapshotStore {
  @override
  Future<void> saveQueue(List<rust.UiTrack> tracks) async {}

  @override
  Future<void> saveState(PlaybackStateSnapshot state) async {}
}

rust.UiTrack _track(String id) => rust.UiTrack(
  id: id,
  title: id,
  artist: 'Artist',
  album: 'Album',
  albumArtist: 'Artist',
  albumId: 'album',
  artistId: 'artist',
  duration: '1:00',
  durationSeconds: BigInt.from(60),
  path: '/music/$id.mp3',
  source: 'local',
  sourceId: '',
);

Future<void> _waitUntil(bool Function() condition) async {
  final stopwatch = Stopwatch()..start();
  while (!condition()) {
    if (stopwatch.elapsed > const Duration(seconds: 1)) {
      fail('Condition did not become true in time');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'manual play and pause are immediate; fade-out runs near track end',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        kFadeEnabledKey: true,
        kFadeInSecondsKey: 0.1,
        kFadeOutSecondsKey: 0.1,
      });
      final preferences = await SharedPreferences.getInstance();
      final backend = _FakePlaybackBackend();
      final container = ProviderContainer(
        overrides: [
          playbackBackendProvider.overrideWithValue(backend),
          sharedPreferencesProvider.overrideWithValue(preferences),
          playbackSnapshotStoreProvider.overrideWithValue(
            _MemoryPlaybackSnapshotStore(),
          ),
          initialPlaybackSnapshotProvider.overrideWithValue(
            PlaybackSnapshot(
              queue: <rust.UiTrack>[_track('track')],
              currentIndex: 0,
              source: 'test',
              shuffle: false,
              repeatMode: 'off',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final player = container.read(playerProvider.notifier);
      await player.resume();
      expect(backend.playCount, 1);
      expect(backend.volumes, <double>[1]);

      await player.pause();
      expect(backend.pauseCount, 1);
      expect(backend.volumes, everyElement(1));

      await player.resume();
      expect(backend.playCount, 2);
      expect(backend.volumes, everyElement(1));

      backend._position.add(const Duration(seconds: 59, milliseconds: 950));
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(backend.volumes.last, 0);
    },
  );

  test('track fade-in waits for playback position to advance', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kFadeEnabledKey: true,
      kFadeInSecondsKey: 0.1,
      kFadeOutSecondsKey: 0.1,
    });
    final preferences = await SharedPreferences.getInstance();
    final backend = _FakePlaybackBackend();
    final container = ProviderContainer(
      overrides: [
        playbackBackendProvider.overrideWithValue(backend),
        sharedPreferencesProvider.overrideWithValue(preferences),
        playbackSnapshotStoreProvider.overrideWithValue(
          _MemoryPlaybackSnapshotStore(),
        ),
        initialPlaybackSnapshotProvider.overrideWithValue(
          PlaybackSnapshot(
            queue: <rust.UiTrack>[_track('first'), _track('second')],
            currentIndex: 0,
            source: 'test',
            shuffle: false,
            repeatMode: 'off',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final player = container.read(playerProvider.notifier);
    await player.resume();
    backend.volumes.clear();

    player.next();
    await _waitUntil(() => backend.playCount == 2);
    expect(backend.volumes.last, 0);

    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(backend.volumes.last, 0);

    backend._position.add(const Duration(milliseconds: 40));
    await Future<void>.delayed(const Duration(milliseconds: 160));
    expect(backend.volumes.last, 1);
  });
}
