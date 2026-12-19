import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/core/playback/audio_effects.dart';
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:laetibeat/core/providers/playback_backend_provider.dart';
import 'package:laetibeat/features/settings/bass_settings.dart';
import 'package:laetibeat/features/settings/dynamics_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBassDynamicsBackend extends Fake
    implements PlaybackBackend, BassEnhancementController, DynamicsController {
  bool? bassEnabled;
  double? bassIntensity;
  bool? compressorEnabled;
  double? compressorThresholdDb;
  double? compressorRatio;
  bool? limiterEnabled;
  double? limiterCeilingDb;

  @override
  Future<void> configureBassEnhancement({
    required bool enabled,
    double intensity = 0.5,
  }) async {
    bassEnabled = enabled;
    bassIntensity = intensity;
  }

  @override
  Future<void> configureDynamics({
    bool compressorEnabled = false,
    double compressorThresholdDb = -24,
    double compressorRatio = 2,
    bool limiterEnabled = false,
    double limiterCeilingDb = -1.5,
  }) async {
    this.compressorEnabled = compressorEnabled;
    this.compressorThresholdDb = compressorThresholdDb;
    this.compressorRatio = compressorRatio;
    this.limiterEnabled = limiterEnabled;
    this.limiterCeilingDb = limiterCeilingDb;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bass enhancement persists and clamps intensity', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final backend = _FakeBassDynamicsBackend();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    final initial = container.read(bassEnhancementSettingsProvider);
    expect(initial.enabled, isFalse);
    expect(initial.intensity, kDefaultBassEnhancementIntensity);
    await pumpEventQueue();
    expect(backend.bassEnabled, isFalse);

    final notifier = container.read(bassEnhancementSettingsProvider.notifier);
    notifier.setEnabled(true);
    notifier.setIntensity(2);
    await pumpEventQueue();

    final updated = container.read(bassEnhancementSettingsProvider);
    expect(updated.enabled, isTrue);
    expect(updated.intensity, 1);
    expect(backend.bassEnabled, isTrue);
    expect(backend.bassIntensity, 1);
    expect(prefs.getBool(kBassEnhancementEnabledKey), isTrue);
    expect(prefs.getDouble(kBassEnhancementIntensityKey), 1);
  });

  test('dynamics settings persist and clamp values', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final backend = _FakeBassDynamicsBackend();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    final initial = container.read(dynamicsSettingsProvider);
    expect(initial.compressorEnabled, isFalse);
    expect(initial.compressorThresholdDb, kDefaultCompressorThresholdDb);
    expect(initial.compressorRatio, kDefaultCompressorRatio);
    expect(initial.limiterEnabled, isFalse);
    expect(initial.limiterCeilingDb, kDefaultLimiterCeilingDb);
    await pumpEventQueue();
    expect(backend.compressorEnabled, isFalse);
    expect(backend.limiterEnabled, isFalse);

    final notifier = container.read(dynamicsSettingsProvider.notifier);
    notifier.setCompressorEnabled(true);
    notifier.setCompressorThresholdDb(-100);
    notifier.setCompressorRatio(99);
    notifier.setLimiterEnabled(true);
    notifier.setLimiterCeilingDb(5);
    await pumpEventQueue();

    final updated = container.read(dynamicsSettingsProvider);
    expect(updated.compressorEnabled, isTrue);
    expect(updated.compressorThresholdDb, kCompressorMinThresholdDb);
    expect(updated.compressorRatio, kCompressorMaxRatio);
    expect(updated.limiterEnabled, isTrue);
    expect(updated.limiterCeilingDb, kLimiterMaxCeilingDb);
    expect(backend.compressorEnabled, isTrue);
    expect(backend.compressorThresholdDb, kCompressorMinThresholdDb);
    expect(backend.compressorRatio, kCompressorMaxRatio);
    expect(backend.limiterEnabled, isTrue);
    expect(backend.limiterCeilingDb, kLimiterMaxCeilingDb);
    expect(prefs.getBool(kCompressorEnabledKey), isTrue);
    expect(prefs.getBool(kLimiterEnabledKey), isTrue);
  });
}
