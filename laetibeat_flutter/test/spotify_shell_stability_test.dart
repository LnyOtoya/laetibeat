import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/providers/playback_backend_provider.dart';
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:laetibeat/core/services/window_service.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/features/settings/spotify_preview_settings.dart';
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
    'spotify skin desktop defaults to real shell and mock preview fallback',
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
      expect(find.byType(SpotifyShell), findsOneWidget);
      _expectNoErrors(tester, 'real shell root');

      container.read(spotifyMockPreviewProvider.notifier).setEnabled(true);
      await tester.pumpAndSettle();
      expect(find.byType(SpotifyShell), findsNothing);
      _expectNoErrors(tester, 'mock preview root');
    },
  );
}
