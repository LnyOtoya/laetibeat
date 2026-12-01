import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/playback/audio_effects.dart';
import '../../core/providers/playback_backend_provider.dart';
import 'persistence.dart' show sharedPreferencesProvider;

const String kEqualizerEnabledKey = 'audio.equalizer.enabled';
const String kEqualizerGainsKey = 'audio.equalizer.gains';
const double kEqualizerMinGain = -12;
const double kEqualizerMaxGain = 12;

/// Android AudioEffect 返回实际频段前使用的暂存频率。
const List<double> kEqualizerFrequencies = <double>[60, 230, 910, 3600, 14000];

class EqualizerSettings {
  const EqualizerSettings({
    required this.enabled,
    required this.gains,
    this.frequencies = kEqualizerFrequencies,
  });

  final bool enabled;
  final List<double> gains;
  final List<double> frequencies;

  EqualizerSettings copyWith({
    bool? enabled,
    List<double>? gains,
    List<double>? frequencies,
  }) {
    return EqualizerSettings(
      enabled: enabled ?? this.enabled,
      gains: gains ?? this.gains,
      frequencies: frequencies ?? this.frequencies,
    );
  }
}

class EqualizerSettingsNotifier extends Notifier<EqualizerSettings> {
  Future<void> _effectUpdateTail = Future<void>.value();

  @override
  EqualizerSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final enabled = prefs.getBool(kEqualizerEnabledKey) ?? false;
    final raw = prefs.getString(kEqualizerGainsKey);
    final gains = _parseGains(raw);
    final settings = EqualizerSettings(enabled: enabled, gains: gains);
    unawaited(_applyAll(settings));
    unawaited(_loadDeviceBands());
    return settings;
  }

  void setEnabled(bool enabled) {
    final next = state.copyWith(enabled: enabled);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setBool(kEqualizerEnabledKey, enabled),
    );
    unawaited(
      _enqueueEffectUpdate((effects) => effects.setEqualizerEnabled(enabled)),
    );
  }

  void setBandGain(int index, double gain) {
    if (index < 0 || index >= state.gains.length) return;
    final gains = List<double>.of(state.gains);
    gains[index] = gain.clamp(kEqualizerMinGain, kEqualizerMaxGain);
    final next = state.copyWith(gains: List<double>.unmodifiable(gains));
    state = next;
    unawaited(_persistGains(next.gains));
    unawaited(
      _enqueueEffectUpdate(
        (effects) => effects.setEqualizerBandGain(index, next.gains[index]),
      ),
    );
  }

  void reset() {
    final next = EqualizerSettings(
      enabled: state.enabled,
      gains: List<double>.filled(state.gains.length, 0),
      frequencies: state.frequencies,
    );
    state = next;
    unawaited(_persistGains(next.gains));
    unawaited(
      _enqueueEffectUpdate((effects) async {
        for (var i = 0; i < next.gains.length; i++) {
          await effects.setEqualizerBandGain(i, next.gains[i]);
        }
      }),
    );
  }

  AudioEffectsController? get _effects {
    final backend = ref.read(playbackBackendProvider);
    return backend is AudioEffectsController
        ? backend as AudioEffectsController
        : null;
  }

  Future<void> _applyAll(EqualizerSettings settings) async {
    await _enqueueEffectUpdate((effects) async {
      await effects.setEqualizerEnabled(settings.enabled);
      for (var i = 0; i < settings.gains.length; i++) {
        await effects.setEqualizerBandGain(i, settings.gains[i]);
      }
    });
  }

  Future<void> _enqueueEffectUpdate(
    Future<void> Function(AudioEffectsController effects) update,
  ) {
    final effects = _effects;
    if (effects == null) return Future<void>.value();

    final operation = _effectUpdateTail.then<void>((_) => update(effects));
    _effectUpdateTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return operation;
  }

  Future<void> _loadDeviceBands() async {
    final effects = _effects;
    if (effects == null) return;
    late final List<EqualizerBandInfo> bands;
    try {
      bands = await effects.getEqualizerBands();
    } catch (error) {
      debugPrint('读取均衡器频段失败: $error');
      return;
    }
    if (bands.isEmpty) return;

    final current = state;
    final gains = List<double>.generate(
      bands.length,
      (index) => index < current.gains.length ? current.gains[index] : 0,
    );
    final next = current.copyWith(
      gains: List<double>.unmodifiable(gains),
      frequencies: List<double>.unmodifiable(
        bands.map((band) => band.centerFrequencyHz),
      ),
    );
    state = next;
    if (next.gains.length != current.gains.length) {
      unawaited(_persistGains(next.gains));
    }
    await _applyAll(next);
  }

  Future<void> _persistGains(List<double> gains) {
    return ref
        .read(sharedPreferencesProvider)
        .setString(kEqualizerGainsKey, gains.map(_formatGain).join(','));
  }

  static List<double> _parseGains(String? raw) {
    final defaults = List<double>.filled(kEqualizerFrequencies.length, 0);
    if (raw == null || raw.isEmpty) return defaults;
    final values = raw.split(',');
    for (var i = 0; i < defaults.length && i < values.length; i++) {
      final parsed = double.tryParse(values[i]);
      if (parsed != null) {
        defaults[i] = parsed.clamp(kEqualizerMinGain, kEqualizerMaxGain);
      }
    }
    return List<double>.unmodifiable(defaults);
  }

  static String _formatGain(double value) {
    return value.toStringAsFixed(1);
  }
}

final equalizerSettingsProvider =
    NotifierProvider<EqualizerSettingsNotifier, EqualizerSettings>(
      EqualizerSettingsNotifier.new,
    );
