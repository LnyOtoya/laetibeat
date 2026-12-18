import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/core/playback/audio_effects.dart';
import 'package:laetibeat/core/providers/playback_backend_provider.dart';
import 'package:laetibeat/features/settings/equalizer_settings.dart';
import 'package:laetibeat/features/settings/persistence.dart';
import 'package:laetibeat/core/playback/playback_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('uses the equalizer bands reported by the active backend', () async {
    final preferences = await SharedPreferences.getInstance();
    final backend = _FakeEffectsBackend(<EqualizerBandInfo>[
      const EqualizerBandInfo(centerFrequencyHz: 80),
      const EqualizerBandInfo(centerFrequencyHz: 500),
      const EqualizerBandInfo(centerFrequencyHz: 12000),
    ]);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        playbackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    final loaded = Completer<EqualizerSettings>();
    final subscription = container.listen<EqualizerSettings>(
      equalizerSettingsProvider,
      (previous, next) {
        if (next.frequencies.length == 3 && !loaded.isCompleted) {
          loaded.complete(next);
        }
      },
    );
    addTearDown(subscription.close);
    container.read(equalizerSettingsProvider);

    final settings = await loaded.future;
    expect(settings.frequencies, <double>[80, 500, 12000]);
    expect(settings.gains, <double>[0, 0, 0]);

    container.read(equalizerSettingsProvider.notifier).reset();
    expect(container.read(equalizerSettingsProvider).frequencies, <double>[
      80,
      500,
      12000,
    ]);
    expect(container.read(equalizerSettingsProvider).gains, <double>[0, 0, 0]);
  });

  test('treble boost raises the high frequency page', () {
    final flat = equalizerPresetGains(
      EqualizerPreset.flat,
      kEqualizerFrequencies,
    );
    final treble = equalizerPresetGains(
      EqualizerPreset.trebleBoost,
      kEqualizerFrequencies,
    );

    expect(treble, isNot(equals(flat)));
    expect(treble.take(5), everyElement(0));
    expect(treble.skip(5), everyElement(greaterThan(0)));
  });

  test('defaults to ten flat bands and applies presets', () async {
    final preferences = await SharedPreferences.getInstance();
    final backend = _FakeEffectsBackend(
      kEqualizerFrequencies
          .map((frequency) => EqualizerBandInfo(centerFrequencyHz: frequency))
          .toList(growable: false),
    );
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        playbackBackendProvider.overrideWithValue(backend),
      ],
    );
    addTearDown(container.dispose);

    final initial = container.read(equalizerSettingsProvider);
    expect(initial.frequencies, kEqualizerFrequencies);
    expect(initial.gains.length, 10);
    expect(initial.gains, everyElement(0));
    expect(initial.preset, EqualizerPreset.flat);

    await pumpEventQueue();
    backend.bandGains.clear();

    final notifier = container.read(equalizerSettingsProvider.notifier);
    notifier.setPreset(EqualizerPreset.bassBoost);

    final updated = container.read(equalizerSettingsProvider);
    expect(updated.preset, EqualizerPreset.bassBoost);
    expect(updated.gains, kEqualizerPresetGains[EqualizerPreset.bassBoost]);

    await pumpEventQueue();
    expect(backend.bandGains, kEqualizerPresetGains[EqualizerPreset.bassBoost]);
    expect(
      preferences.getString(kEqualizerPresetKey),
      EqualizerPreset.bassBoost.name,
    );
    expect(
      preferences.getString(kEqualizerGainsKey),
      '6.0,5.0,4.0,3.0,1.0,0.0,0.0,0.0,0.0,0.0',
    );

    notifier.setBandGain(0, 1);
    expect(container.read(equalizerSettingsProvider).preset, isNull);
    expect(preferences.getString(kEqualizerPresetKey), 'custom');

    notifier.setBandGain(0, 6);
    expect(
      container.read(equalizerSettingsProvider).preset,
      EqualizerPreset.bassBoost,
    );
  });
}

class _FakeEffectsBackend extends Fake
    implements PlaybackBackend, AudioEffectsController {
  _FakeEffectsBackend(this._bands);

  final List<EqualizerBandInfo> _bands;
  final List<double> bandGains = <double>[];

  @override
  Future<List<EqualizerBandInfo>> getEqualizerBands() async => _bands;

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {}

  @override
  Future<void> setEqualizerBandGain(int index, double gain) async {
    while (bandGains.length <= index) {
      bandGains.add(0);
    }
    bandGains[index] = gain;
  }
}
