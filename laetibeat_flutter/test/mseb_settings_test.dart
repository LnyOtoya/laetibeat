import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/core/playback/audio_effects.dart';
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:laetibeat/core/providers/playback_backend_provider.dart';
import 'package:laetibeat/features/settings/equalizer_settings.dart';
import 'package:laetibeat/features/settings/mseb_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMsebBackend extends Fake
    implements PlaybackBackend, MsebController, AudioEffectsController {
  bool? msebEnabled;
  List<double>? msebValues;
  bool? equalizerEnabled;

  @override
  Future<void> configureMseb({
    required bool enabled,
    required List<double> values,
  }) async {
    msebEnabled = enabled;
    msebValues = List<double>.of(values);
  }

  @override
  Future<List<EqualizerBandInfo>> getEqualizerBands() async {
    return kEqualizerFrequencies
        .map((frequency) => EqualizerBandInfo(centerFrequencyHz: frequency))
        .toList(growable: false);
  }

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {
    equalizerEnabled = enabled;
  }

  @override
  Future<void> setEqualizerBandGain(int index, double gain) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('MSEB values, presets and persistence work', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final backend = _FakeMsebBackend();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    final initial = container.read(msebSettingsProvider);
    expect(initial.enabled, isFalse);
    expect(initial.values, everyElement(0));
    expect(initial.preset, MsebPreset.flat);
    await pumpEventQueue();
    expect(backend.msebEnabled, isFalse);

    final notifier = container.read(msebSettingsProvider.notifier);
    notifier.setEnabled(true);
    await pumpEventQueue();
    expect(backend.msebEnabled, isTrue);
    expect(backend.equalizerEnabled, isFalse);

    notifier.setPreset(MsebPreset.warm);
    await pumpEventQueue();
    expect(container.read(msebSettingsProvider).preset, MsebPreset.warm);
    expect(
      container.read(msebSettingsProvider).values,
      kMsebPresetValues[MsebPreset.warm],
    );
    expect(backend.msebValues, kMsebPresetValues[MsebPreset.warm]);
    expect(prefs.getString(kMsebPresetKey), MsebPreset.warm.name);

    notifier.setBandValue(MsebBand.vocals, 2);
    await pumpEventQueue();
    final custom = container.read(msebSettingsProvider);
    expect(custom.values[MsebBand.vocals.index], 1);
    expect(custom.preset, isNull);
    expect(prefs.getString(kMsebPresetKey), 'custom');
    expect(backend.msebValues![MsebBand.vocals.index], 1);

    notifier.reset();
    await pumpEventQueue();
    final reset = container.read(msebSettingsProvider);
    expect(reset.preset, MsebPreset.flat);
    expect(reset.values, everyElement(0));
    expect(backend.msebValues, everyElement(0));
  });

  test('MSEB and the 10-band equalizer are mutually exclusive', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kEqualizerEnabledKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final backend = _FakeMsebBackend();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        playbackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(equalizerSettingsProvider).enabled, isTrue);
    await pumpEventQueue();
    expect(backend.equalizerEnabled, isTrue);

    container.read(msebSettingsProvider.notifier).setEnabled(true);
    await pumpEventQueue();
    expect(container.read(msebSettingsProvider).enabled, isTrue);
    expect(container.read(equalizerSettingsProvider).enabled, isFalse);
    expect(backend.equalizerEnabled, isFalse);
    expect(backend.msebEnabled, isTrue);
    expect(prefs.getBool(kEqualizerEnabledKey), isFalse);
    expect(prefs.getBool(kMsebEnabledKey), isTrue);

    container.read(equalizerSettingsProvider.notifier).setEnabled(true);
    await pumpEventQueue();
    expect(container.read(equalizerSettingsProvider).enabled, isTrue);
    expect(container.read(msebSettingsProvider).enabled, isFalse);
    expect(backend.equalizerEnabled, isTrue);
    expect(backend.msebEnabled, isFalse);
    expect(prefs.getBool(kMsebEnabledKey), isFalse);
  });
}
