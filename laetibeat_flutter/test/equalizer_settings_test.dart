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
}

class _FakeEffectsBackend extends Fake
    implements PlaybackBackend, AudioEffectsController {
  _FakeEffectsBackend(this._bands);

  final List<EqualizerBandInfo> _bands;

  @override
  Future<List<EqualizerBandInfo>> getEqualizerBands() async => _bands;

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {}

  @override
  Future<void> setEqualizerBandGain(int index, double gain) async {}
}
