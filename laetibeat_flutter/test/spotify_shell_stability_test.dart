import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/providers/playback_backend_provider.dart';
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:laetibeat/core/services/window_service.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/settings/spotify_preview_settings.dart';
import 'package:laetibeat/features/settings/spotify_shortcuts_settings.dart';
import 'package:laetibeat/features/online/online_provider.dart';
import 'package:laetibeat/pages/spotify/desktop/mock/mock_shell.dart';
import 'package:laetibeat/pages/spotify/desktop/shell/spotify_shell.dart';
import 'package:laetibeat/skins/spotify/design/theme/spotify_theme.dart';
import 'package:laetibeat/skins/spotify/spotify_skin.dart';
import 'package:laetibeat/app/app_form_factor.dart';
import 'package:laetibeat/app/app_mode.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlaybackBackend implements PlaybackBackend {
  const _FakePlaybackBackend();

  @override
  Stream<Duration> get positionStream => const Stream<Duration>.empty();
  @override
  Stream<Duration> get durationStream => const Stream<Duration>.empty();
  @override
  Stream<bool> get playingStream => const Stream<bool>.empty();
  @override
  Stream<void> get completedStream => const Stream<void>.empty();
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
  Future<void> setAudioDevice(String id) async {}
  @override
  Future<void> open(PlaybackTrack track, {bool play = true}) async {}
  @override
  Future<void> play() async {}
  @override
  void onPauseRequested() {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  Size size, {
  Map<String, Object> prefsValues = const <String, Object>{},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      windowServiceProvider.overrideWithValue(const NoopWindowService()),
      playbackBackendProvider.overrideWithValue(const _FakePlaybackBackend()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: SpotifyTheme.data,
        darkTheme: SpotifyTheme.data,
        themeMode: ThemeMode.dark,
        home: const Scaffold(body: SpotifyShell()),
      ),
    ),
  );
  await tester.pump();
  return container;
}

void _expectNoErrors(WidgetTester tester, String label) {
  final errors = <String>[];
  for (
    Object? error = tester.takeException();
    error != null;
    error = tester.takeException()
  ) {
    errors.add(error.toString());
  }
  expect(errors, isEmpty, reason: '$label:\n${errors.join('\n---\n')}');
}

rust.UiTrack _fakeTrack(String id, String title) {
  return rust.UiTrack(
    id: id,
    title: title,
    artist: '测试歌手',
    album: '测试专辑',
    albumArtist: '测试歌手',
    albumId: 'album-$id',
    artistId: 'artist-$id',
    duration: '3:00',
    durationSeconds: BigInt.from(180),
    path: '',
    source: 'netease',
    sourceId: 'netease',
  );
}

void main() {
  for (final size in <Size>[const Size(1600, 900), const Size(1280, 800)]) {
    testWidgets('real spotify shell renders at ${size.width}x${size.height}', (
      WidgetTester tester,
    ) async {
      await _pump(tester, size, prefsValues: {kAppModeKey: 'local'});
      await tester.pump(const Duration(milliseconds: 100));
      _expectNoErrors(tester, 'local mode');
    });
  }

  testWidgets('real spotify shell netease mode handles missing sidecar', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      const Size(1280, 800),
      prefsValues: {kAppModeKey: 'netease'},
    );
    await tester.pump(const Duration(milliseconds: 100));
    _expectNoErrors(tester, 'netease mode without sidecar');
  });

  testWidgets('unified shell renders real provider data inside mock home UI', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        windowServiceProvider.overrideWithValue(const NoopWindowService()),
        playbackBackendProvider.overrideWithValue(const _FakePlaybackBackend()),
        onlineStyleListProvider.overrideWith(
          (ref) async => const <OnlineStyleTag>[
            OnlineStyleTag(id: '1000', name: '流行'),
          ],
        ),
        onlineDailySongsProvider.overrideWith(
          (ref) async => <rust.UiTrack>[_fakeTrack('daily-1', '每日歌曲')],
        ),
        onlineRadarPlaylistsProvider.overrideWith(
          (ref) async => <rust_online.UiOnlinePlaylist>[
            rust_online.UiOnlinePlaylist(
              source: 'netease',
              id: 'radar-1',
              name: '私人雷达',
              trackCount: 30,
              playCount: BigInt.zero,
            ),
          ],
        ),
        onlineAlbumNewestProvider.overrideWith(
          (ref) async => <rust_online.UiOnlineAlbum>[
            rust_online.UiOnlineAlbum(
              source: 'netease',
              id: 'album-1',
              name: '最新专辑',
              trackCount: 10,
              artist: '歌手',
            ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: SpotifyTheme.data,
          darkTheme: SpotifyTheme.data,
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: MockSpotifyShell()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    _expectNoErrors(tester, 'real home');
    expect(find.text('为你打造'), findsOneWidget);
    expect(find.text('最新专辑'), findsOneWidget);
    expect(find.text('流行'), findsOneWidget);
    expect(find.text('已下载'), findsNothing);
    expect(find.text('我喜欢的音乐'), findsOneWidget);

    await tester.tap(find.text('流行'));
    await tester.pumpAndSettle();
    _expectNoErrors(tester, 'style placeholder');
    expect(find.text('曲风详情页暂未开放'), findsOneWidget);
  });

  test('spotify shortcuts default, conflict swap and persist', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    final initial = container.read(spotifyShortcutsProvider);
    expect(
      initial[SpotifyShortcutAction.fullscreen]?.key,
      LogicalKeyboardKey.keyF,
    );
    const newFullscreen = SpotifyKeyCombo(key: LogicalKeyboardKey.keyG);
    container
        .read(spotifyShortcutsProvider.notifier)
        .setCombo(SpotifyShortcutAction.fullscreen, newFullscreen);
    final updated = container.read(spotifyShortcutsProvider);
    expect(
      updated[SpotifyShortcutAction.fullscreen]?.key,
      LogicalKeyboardKey.keyG,
    );
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getString(kSpotifyShortcutsKey), contains('"fullscreen"'));
  });

  test('spotify mock preview setting defaults off and persists', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    expect(container.read(spotifyMockPreviewProvider), isFalse);
    container.read(spotifyMockPreviewProvider.notifier).setEnabled(true);
    expect(container.read(spotifyMockPreviewProvider), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(prefs.getBool(kSpotifyMockPreviewKey), isTrue);
  });

  testWidgets(
    'spotify skin desktop uses unified mock shell for real data and mock preview',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(<String, Object>{
        kAppModeKey: 'local',
      });
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appFormFactorProvider.overrideWithValue(AppFormFactor.desktop),
          windowServiceProvider.overrideWithValue(const NoopWindowService()),
          playbackBackendProvider.overrideWithValue(
            const _FakePlaybackBackend(),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? child) =>
                const SpotifySkin().buildRoot(context, ref),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(MockSpotifyShell), findsOneWidget);
      expect(find.byType(SpotifyShell), findsNothing);
      _expectNoErrors(tester, 'real data root');

      container.read(spotifyMockPreviewProvider.notifier).setEnabled(true);
      await tester.pump();
      expect(find.byType(MockSpotifyShell), findsOneWidget);
      _expectNoErrors(tester, 'mock preview root');
    },
  );
}
