import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:laetibeat/core/providers/playback_backend_provider.dart';
import 'package:laetibeat/features/player/playback_session_tracker.dart';
import 'package:laetibeat/features/player/playback_stats.dart';
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/features/settings/gapless_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGaplessBackend
    implements PlaybackBackend, GaplessPlaybackController {
  final StreamController<Duration> _position =
      StreamController<Duration>.broadcast(sync: true);
  final StreamController<Duration> _duration =
      StreamController<Duration>.broadcast(sync: true);
  final StreamController<bool> _playing = StreamController<bool>.broadcast(
    sync: true,
  );
  final StreamController<void> _completed = StreamController<void>.broadcast(
    sync: true,
  );
  final StreamController<String> _autoAdvanced =
      StreamController<String>.broadcast(sync: true);

  PlaybackTrack? openedTrack;
  PlaybackTrack? queuedTrack;
  String? queuedAfterToken;
  int openCount = 0;
  int clearNextCount = 0;
  bool? gaplessEnabled;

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
  Stream<String> get autoAdvancedTokenStream => _autoAdvanced.stream;

  @override
  Future<void> setGaplessEnabled(bool enabled) async {
    gaplessEnabled = enabled;
  }

  @override
  Future<void> setNextTrack(
    PlaybackTrack? track, {
    required String afterToken,
  }) async {
    if (track == null) {
      if (queuedTrack != null) clearNextCount++;
      queuedTrack = null;
      queuedAfterToken = null;
      return;
    }
    queuedTrack = track;
    queuedAfterToken = afterToken;
  }

  @override
  Future<void> open(PlaybackTrack track, {bool play = true}) async {
    openCount++;
    openedTrack = track;
    if (play) await this.play();
  }

  @override
  Future<void> play() async {
    _playing.add(true);
  }

  @override
  void onPauseRequested() {}

  @override
  Future<void> pause() async {
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    _position.add(position);
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setAudioDevice(String id) async {}

  @override
  Future<void> stop() async {
    queuedTrack = null;
    queuedAfterToken = null;
    await pause();
  }

  @override
  Future<void> dispose() async {
    await _position.close();
    await _duration.close();
    await _playing.close();
    await _completed.close();
    await _autoAdvanced.close();
  }

  void simulateAutoAdvance() {
    final next = queuedTrack;
    if (next == null || next.token == null) {
      fail('No queued gapless track to advance to');
    }
    queuedTrack = null;
    queuedAfterToken = null;
    openedTrack = next;
    _autoAdvanced.add(next.token!);
  }

  void emitPosition(Duration position) {
    _position.add(position);
  }
}

class _FakePlaybackStatsService extends PlaybackStatsService {
  final List<PlaySessionEvent> events = <PlaySessionEvent>[];

  @override
  Future<void> record(PlaySessionEvent event) async {
    events.add(event);
  }
}

class _MemoryPlaybackSnapshotStore extends PlaybackSnapshotStore {
  @override
  Future<void> saveQueue(List<rust.UiTrack> tracks) async {}

  @override
  Future<void> saveState(PlaybackStateSnapshot state) async {}
}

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
  path: '/music/track-$index.mp3',
  source: 'local',
  sourceId: 'local',
);

Future<void> _waitUntil(bool Function() condition) async {
  final stopwatch = Stopwatch()..start();
  while (!condition()) {
    if (stopwatch.elapsed > const Duration(seconds: 2)) {
      fail('Condition did not become true in time');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Future<ProviderContainer> _createContainer(
  _FakeGaplessBackend backend, {
  Map<String, Object> preferences = const <String, Object>{},
  PlaybackStatsService? statsService,
}) async {
  SharedPreferences.setMockInitialValues(preferences);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      playbackBackendProvider.overrideWithValue(backend),
      sharedPreferencesProvider.overrideWithValue(prefs),
      playbackSnapshotStoreProvider.overrideWithValue(
        _MemoryPlaybackSnapshotStore(),
      ),
      if (statsService != null)
        playbackStatsServiceProvider.overrideWithValue(statsService),
    ],
  );
  container.read(gaplessSettingsProvider);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('preloads the next track and advances without reopening', () async {
    final backend = _FakeGaplessBackend();
    final container = await _createContainer(backend);
    addTearDown(container.dispose);

    final player = container.read(playerProvider.notifier);
    player.load(
      <rust.UiTrack>[_track(0), _track(1), _track(2)],
      0,
      source: 'test',
    );

    await _waitUntil(() => backend.queuedTrack != null);
    final firstOpen = backend.openedTrack!;
    final firstToken = firstOpen.token!;
    expect(backend.queuedAfterToken, firstToken);
    expect(backend.queuedTrack!.uri, isNotEmpty);
    expect(backend.queuedTrack!.uri, endsWith('track-1.mp3'));

    backend.simulateAutoAdvance();
    await _waitUntil(() => container.read(playerProvider).currentIndex == 1);
    await _waitUntil(
      () =>
          backend.queuedTrack != null &&
          backend.queuedTrack!.uri.endsWith('track-2.mp3'),
    );

    expect(backend.openCount, 1);
    expect(container.read(playerProvider).isPlaying, isTrue);
    expect(backend.queuedAfterToken, isNot(firstToken));
  });

  test(
    'records listening stats for tracks advanced by gapless playback',
    () async {
      final backend = _FakeGaplessBackend();
      final stats = _FakePlaybackStatsService();
      final container = await _createContainer(backend, statsService: stats);
      addTearDown(container.dispose);

      final player = container.read(playerProvider.notifier);
      player.load(
        <rust.UiTrack>[_track(0), _track(1), _track(2)],
        0,
        source: 'test',
      );
      await _waitUntil(() => backend.queuedTrack != null);
      backend.simulateAutoAdvance();
      await _waitUntil(() => container.read(playerProvider).currentIndex == 1);
      await _waitUntil(
        () =>
            backend.queuedTrack != null &&
            backend.queuedTrack!.uri.endsWith('track-2.mp3'),
      );

      for (var second = 1; second <= 30; second++) {
        backend.emitPosition(Duration(seconds: second));
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
      backend.simulateAutoAdvance();
      await _waitUntil(
        () => stats.events.any((event) => event.trackId == 'track-1'),
      );

      final event = stats.events.firstWhere(
        (event) => event.trackId == 'track-1',
      );
      expect(event.source, 'local');
      expect(event.listenedMs, 30000);
      expect(event.completed, isTrue);
    },
  );

  test('queue mutation cancels the stale preloaded next track', () async {
    final backend = _FakeGaplessBackend();
    final container = await _createContainer(backend);
    addTearDown(container.dispose);

    final player = container.read(playerProvider.notifier);
    player.load(
      <rust.UiTrack>[_track(0), _track(1), _track(2)],
      0,
      source: 'test',
    );
    await _waitUntil(
      () =>
          backend.queuedTrack != null &&
          backend.queuedTrack!.uri.endsWith('track-1.mp3'),
    );
    backend.clearNextCount = 0;

    player.insertNext(<rust.UiTrack>[_track(9)]);
    await _waitUntil(
      () =>
          backend.clearNextCount > 0 &&
          backend.queuedTrack != null &&
          backend.queuedTrack!.uri.endsWith('track-9.mp3'),
    );
  });

  test(
    'does not preload the next track while repeat single is active',
    () async {
      final backend = _FakeGaplessBackend();
      final container = await _createContainer(backend);
      addTearDown(container.dispose);

      final player = container.read(playerProvider.notifier);
      player.load(<rust.UiTrack>[_track(0), _track(1)], 0, source: 'test');
      await _waitUntil(() => backend.queuedTrack != null);

      player.cycleRepeat();
      await _waitUntil(() => backend.queuedTrack == null);
      expect(backend.clearNextCount, greaterThan(0));
    },
  );

  test(
    'stays disabled when the setting is off and enables on toggle',
    () async {
      final backend = _FakeGaplessBackend();
      final container = await _createContainer(
        backend,
        preferences: const <String, Object>{kGaplessEnabledKey: false},
      );
      addTearDown(container.dispose);

      final player = container.read(playerProvider.notifier);
      player.load(<rust.UiTrack>[_track(0), _track(1)], 0, source: 'test');
      await _waitUntil(() => backend.openedTrack != null);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(backend.queuedTrack, isNull);
      expect(backend.gaplessEnabled, isFalse);

      container.read(gaplessSettingsProvider.notifier).setEnabled(true);
      await _waitUntil(
        () =>
            backend.queuedTrack != null &&
            backend.queuedTrack!.uri.endsWith('track-1.mp3'),
      );
      expect(backend.gaplessEnabled, isTrue);
    },
  );
}
