import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/core/playback/audio_effects.dart';
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:laetibeat/core/providers/playback_backend_provider.dart';
import 'package:laetibeat/features/settings/loudness_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/features/settings/spatial_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSettingsBackend extends Fake
    implements PlaybackBackend, LoudnessController, SpatialEffectsController {
  LoudnessMode? loudnessMode;
  double? preampDb;
  double? fallbackDb;
  double? targetLufs;
  bool? stereoWidenEnabled;
  double? stereoWidenIntensity;
  bool? surroundEnabled;
  double? surroundIntensity;
  bool? ambienceEnabled;
  double? ambienceIntensity;

  @override
  Future<void> configureLoudness({
    required LoudnessMode mode,
    double preampDb = 0,
    double fallbackDb = 0,
    double targetLufs = -16,
  }) async {
    loudnessMode = mode;
    this.preampDb = preampDb;
    this.fallbackDb = fallbackDb;
    this.targetLufs = targetLufs;
  }

  @override
  Future<void> configureSpatial({
    bool stereoWidenEnabled = false,
    double stereoWidenIntensity = 0.5,
    bool surroundEnabled = false,
    double surroundIntensity = 0.5,
    bool ambienceEnabled = false,
    double ambienceIntensity = 0.5,
  }) async {
    this.stereoWidenEnabled = stereoWidenEnabled;
    this.stereoWidenIntensity = stereoWidenIntensity;
    this.surroundEnabled = surroundEnabled;
    this.surroundIntensity = surroundIntensity;
    this.ambienceEnabled = ambienceEnabled;
    this.ambienceIntensity = ambienceIntensity;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loudness modes persist and clamp values', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final backend = _FakeSettingsBackend();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    final initial = container.read(loudnessSettingsProvider);
    expect(initial.mode, LoudnessMode.off);
    expect(initial.preampDb, 0);
    expect(initial.fallbackDb, 0);
    expect(initial.targetLufs, kDefaultLoudnessTargetLufs);
    await pumpEventQueue();
    expect(backend.loudnessMode, LoudnessMode.off);

    final notifier = container.read(loudnessSettingsProvider.notifier);
    notifier.setMode(LoudnessMode.album);
    notifier.setPreampDb(20);
    notifier.setFallbackDb(-20);
    notifier.setTargetLufs(-40);
    await pumpEventQueue();

    final updated = container.read(loudnessSettingsProvider);
    expect(updated.mode, LoudnessMode.album);
    expect(updated.preampDb, kLoudnessMaxDb);
    expect(updated.fallbackDb, kLoudnessMinDb);
    expect(updated.targetLufs, kLoudnessMinTargetLufs);
    expect(backend.loudnessMode, LoudnessMode.album);
    expect(backend.preampDb, kLoudnessMaxDb);
    expect(backend.fallbackDb, kLoudnessMinDb);
    expect(backend.targetLufs, kLoudnessMinTargetLufs);
    expect(prefs.getString(kLoudnessModeKey), LoudnessMode.album.name);

    notifier.setMode(LoudnessMode.dynamic);
    notifier.setTargetLufs(-14);
    await pumpEventQueue();
    expect(backend.loudnessMode, LoudnessMode.dynamic);
    expect(backend.targetLufs, -14);
  });

  test('spatial settings persist and clamp intensities', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final backend = _FakeSettingsBackend();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    final initial = container.read(spatialSettingsProvider);
    expect(initial.stereoWidenEnabled, isFalse);
    expect(initial.surroundEnabled, isFalse);
    expect(initial.ambienceEnabled, isFalse);
    expect(initial.stereoWidenIntensity, kDefaultSpatialIntensity);
    expect(initial.surroundIntensity, kDefaultSpatialIntensity);
    expect(initial.ambienceIntensity, kDefaultSpatialIntensity);
    await pumpEventQueue();
    expect(backend.stereoWidenEnabled, isFalse);
    expect(backend.surroundEnabled, isFalse);
    expect(backend.ambienceEnabled, isFalse);

    final notifier = container.read(spatialSettingsProvider.notifier);
    notifier.setStereoWidenEnabled(true);
    notifier.setStereoWidenIntensity(2);
    await pumpEventQueue();

    var updated = container.read(spatialSettingsProvider);
    expect(updated.stereoWidenEnabled, isTrue);
    expect(updated.stereoWidenIntensity, 1);
    expect(updated.surroundEnabled, isFalse);
    expect(updated.ambienceEnabled, isFalse);
    expect(backend.stereoWidenEnabled, isTrue);
    expect(backend.stereoWidenIntensity, 1);
    expect(backend.surroundEnabled, isFalse);
    expect(backend.ambienceEnabled, isFalse);
    expect(prefs.getBool(kStereoWidenEnabledKey), isTrue);
    expect(prefs.getBool(kSurroundEnabledKey), isFalse);
    expect(prefs.getBool(kAmbienceEnabledKey), isFalse);

    notifier.setAmbienceEnabled(true);
    notifier.setAmbienceIntensity(2);
    await pumpEventQueue();

    updated = container.read(spatialSettingsProvider);
    expect(updated.stereoWidenEnabled, isFalse);
    expect(updated.surroundEnabled, isFalse);
    expect(updated.ambienceEnabled, isTrue);
    expect(updated.ambienceIntensity, 1);
    expect(backend.stereoWidenEnabled, isFalse);
    expect(backend.surroundEnabled, isFalse);
    expect(backend.ambienceEnabled, isTrue);
    expect(backend.ambienceIntensity, 1);
    expect(prefs.getBool(kStereoWidenEnabledKey), isFalse);
    expect(prefs.getBool(kAmbienceEnabledKey), isTrue);

    notifier.setSurroundEnabled(true);
    notifier.setSurroundIntensity(-1);
    await pumpEventQueue();

    updated = container.read(spatialSettingsProvider);
    expect(updated.stereoWidenEnabled, isFalse);
    expect(updated.ambienceEnabled, isFalse);
    expect(updated.surroundEnabled, isTrue);
    expect(updated.surroundIntensity, 0);
    expect(backend.stereoWidenEnabled, isFalse);
    expect(backend.ambienceEnabled, isFalse);
    expect(backend.surroundEnabled, isTrue);
    expect(backend.surroundIntensity, 0);
    expect(prefs.getBool(kStereoWidenEnabledKey), isFalse);
    expect(prefs.getBool(kAmbienceEnabledKey), isFalse);
    expect(prefs.getBool(kSurroundEnabledKey), isTrue);

    notifier.setStereoWidenEnabled(true);
    await pumpEventQueue();
    updated = container.read(spatialSettingsProvider);
    expect(updated.stereoWidenEnabled, isTrue);
    expect(updated.surroundEnabled, isFalse);
    expect(updated.ambienceEnabled, isFalse);
    expect(backend.stereoWidenEnabled, isTrue);
    expect(backend.surroundEnabled, isFalse);
    expect(backend.ambienceEnabled, isFalse);
  });

  test(
    'migrates persisted dual-enabled spatial settings to exclusive mode',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        kStereoWidenEnabledKey: true,
        kSurroundEnabledKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final backend = _FakeSettingsBackend();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          playbackBackendProvider.overrideWithValue(backend),
        ],
      );
      addTearDown(container.dispose);

      final settings = container.read(spatialSettingsProvider);
      expect(settings.stereoWidenEnabled, isTrue);
      expect(settings.surroundEnabled, isFalse);
      await pumpEventQueue();
      expect(backend.stereoWidenEnabled, isTrue);
      expect(backend.surroundEnabled, isFalse);
      expect(prefs.getBool(kSurroundEnabledKey), isFalse);
    },
  );
}
