import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/playback/audio_effects.dart';
import '../../core/providers/playback_backend_provider.dart';
import 'mseb_settings.dart';
import 'persistence.dart' show sharedPreferencesProvider;

const String kEqualizerEnabledKey = 'audio.equalizer.enabled';
const String kEqualizerGainsKey = 'audio.equalizer.gains';
const String kEqualizerPresetKey = 'audio.equalizer.preset';
const double kEqualizerMinGain = -12;
const double kEqualizerMaxGain = 12;

/// 10 段图形均衡器的中心频率（Hz）。
const List<double> kEqualizerFrequencies = <double>[
  31,
  62,
  125,
  250,
  500,
  1000,
  2000,
  4000,
  8000,
  16000,
];

enum EqualizerPreset { flat, bassBoost, vocal, trebleBoost }

/// 预设对应 10 段均衡器的增益（dB），顺序与 [kEqualizerFrequencies] 一致。
const Map<EqualizerPreset, List<double>> kEqualizerPresetGains =
    <EqualizerPreset, List<double>>{
      EqualizerPreset.flat: <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      EqualizerPreset.bassBoost: <double>[6, 5, 4, 3, 1, 0, 0, 0, 0, 0],
      EqualizerPreset.vocal: <double>[-3, -2, -1, 0, 2, 3, 4, 3, 1, 0],
      EqualizerPreset.trebleBoost: <double>[0, 0, 0, 0, 0, 1, 2, 4, 6, 8],
    };

/// 将预设映射到后端实际提供的频段上。
///
/// 与 [kEqualizerFrequencies] 完全一致时直接返回预设表；其他频段按对数频率
/// 在相邻预设控制点之间线性插值，保证后端频段变化时仍有合理曲线。
List<double> equalizerPresetGains(
  EqualizerPreset preset,
  List<double> frequencies,
) {
  final controlGains = kEqualizerPresetGains[preset]!;
  if (listEquals(frequencies, kEqualizerFrequencies)) {
    return List<double>.unmodifiable(controlGains);
  }
  return List<double>.unmodifiable(<double>[
    for (final frequency in frequencies)
      _interpolatePresetGain(frequency, controlGains),
  ]);
}

double _interpolatePresetGain(double frequency, List<double> gains) {
  if (!frequency.isFinite || frequency <= kEqualizerFrequencies.first) {
    return gains.first;
  }
  if (frequency >= kEqualizerFrequencies.last) {
    return gains.last;
  }
  final logFrequency = math.log(frequency);
  for (var i = 0; i < kEqualizerFrequencies.length - 1; i++) {
    final lower = kEqualizerFrequencies[i];
    final upper = kEqualizerFrequencies[i + 1];
    if (frequency <= upper) {
      final t =
          (logFrequency - math.log(lower)) /
          (math.log(upper) - math.log(lower));
      return gains[i] + (gains[i + 1] - gains[i]) * t;
    }
  }
  return gains.last;
}

class EqualizerSettings {
  const EqualizerSettings({
    required this.enabled,
    required this.gains,
    this.preset,
    this.frequencies = kEqualizerFrequencies,
  });

  final bool enabled;
  final List<double> gains;
  final List<double> frequencies;

  /// 当前选中的预设；用户手动修改增益后为 null（自定义）。
  final EqualizerPreset? preset;

  EqualizerSettings copyWith({
    bool? enabled,
    List<double>? gains,
    List<double>? frequencies,
    Object? preset = _unset,
  }) {
    return EqualizerSettings(
      enabled: enabled ?? this.enabled,
      gains: gains ?? this.gains,
      frequencies: frequencies ?? this.frequencies,
      preset: identical(preset, _unset)
          ? this.preset
          : preset as EqualizerPreset?,
    );
  }
}

const Object _unset = Object();

class EqualizerSettingsNotifier extends Notifier<EqualizerSettings> {
  Future<void> _effectUpdateTail = Future<void>.value();

  @override
  EqualizerSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final enabled = prefs.getBool(kEqualizerEnabledKey) ?? false;
    final raw = prefs.getString(kEqualizerGainsKey);
    final parsedGains = _parseGains(raw);
    final savedPreset = _parsePreset(prefs.getString(kEqualizerPresetKey));
    final gains =
        parsedGains ??
        equalizerPresetGains(
          savedPreset ?? EqualizerPreset.flat,
          kEqualizerFrequencies,
        );
    final preset =
        savedPreset ??
        (parsedGains == null
            ? EqualizerPreset.flat
            : _matchPreset(parsedGains, kEqualizerFrequencies));
    final settings = EqualizerSettings(
      enabled: enabled,
      gains: gains,
      preset: preset,
    );
    unawaited(_applyAll(settings));
    unawaited(_loadDeviceBands());
    return settings;
  }

  void setEnabled(bool enabled) {
    if (enabled) {
      // MSEB 与十段图形均衡器互斥。
      ref.read(msebSettingsProvider.notifier).setEnabled(false);
    }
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

  void setPreset(EqualizerPreset preset) {
    final gains = equalizerPresetGains(preset, state.frequencies);
    final next = state.copyWith(gains: gains, preset: preset);
    state = next;
    unawaited(_persistGains(next.gains));
    unawaited(_persistPreset(preset));
    unawaited(
      _enqueueEffectUpdate((effects) async {
        for (var i = 0; i < next.gains.length; i++) {
          await effects.setEqualizerBandGain(i, next.gains[i]);
        }
      }),
    );
  }

  void setBandGain(int index, double gain) {
    if (index < 0 || index >= state.gains.length) return;
    final gains = List<double>.of(state.gains);
    gains[index] = gain.clamp(kEqualizerMinGain, kEqualizerMaxGain);
    final preset = _matchPreset(gains, state.frequencies);
    final next = state.copyWith(
      gains: List<double>.unmodifiable(gains),
      preset: preset,
    );
    state = next;
    unawaited(_persistGains(next.gains));
    unawaited(_persistPreset(preset));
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
      preset: EqualizerPreset.flat,
    );
    state = next;
    unawaited(_persistGains(next.gains));
    unawaited(_persistPreset(next.preset));
    unawaited(
      _enqueueEffectUpdate((effects) async {
        for (var i = 0; i < next.gains.length; i++) {
          await effects.setEqualizerBandGain(i, next.gains[i]);
        }
      }),
    );
  }

  AudioEffectsController? get _effects {
    try {
      final backend = ref.read(playbackBackendProvider);
      return backend is AudioEffectsController
          ? backend as AudioEffectsController
          : null;
    } on Object catch (error) {
      debugPrint('读取播放后端失败: ${error.toString().split('\n').first}');
      return null;
    }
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
      onError: (Object _, StackTrace _) {},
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
    final frequencies = List<double>.unmodifiable(
      bands.map((band) => band.centerFrequencyHz),
    );
    final gains = current.gains.length == frequencies.length
        ? current.gains
        : current.preset != null
        ? equalizerPresetGains(current.preset!, frequencies)
        : List<double>.unmodifiable(<double>[
            for (var i = 0; i < frequencies.length; i++)
              i < current.gains.length ? current.gains[i] : 0,
          ]);
    final next = current.copyWith(
      gains: List<double>.unmodifiable(gains),
      frequencies: frequencies,
      preset: current.preset ?? _matchPreset(gains, frequencies),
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

  Future<void> _persistPreset(EqualizerPreset? preset) {
    return ref
        .read(sharedPreferencesProvider)
        .setString(kEqualizerPresetKey, preset?.name ?? 'custom');
  }

  static EqualizerPreset? _parsePreset(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final preset in EqualizerPreset.values) {
      if (preset.name == raw) return preset;
    }
    return null;
  }

  static EqualizerPreset? _matchPreset(
    List<double> gains,
    List<double> frequencies,
  ) {
    for (final preset in EqualizerPreset.values) {
      final candidate = equalizerPresetGains(preset, frequencies);
      if (candidate.length != gains.length) continue;
      var matches = true;
      for (var i = 0; i < gains.length; i++) {
        if ((candidate[i] - gains[i]).abs() > 0.05) {
          matches = false;
          break;
        }
      }
      if (matches) return preset;
    }
    return null;
  }

  static List<double>? _parseGains(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final values = raw.split(',');
    if (values.length != kEqualizerFrequencies.length) return null;
    final gains = List<double>.filled(kEqualizerFrequencies.length, 0);
    for (var i = 0; i < values.length; i++) {
      final parsed = double.tryParse(values[i]);
      if (parsed == null) return null;
      gains[i] = parsed.clamp(kEqualizerMinGain, kEqualizerMaxGain);
    }
    return List<double>.unmodifiable(gains);
  }

  static String _formatGain(double value) {
    return value.toStringAsFixed(1);
  }
}

final equalizerSettingsProvider =
    NotifierProvider<EqualizerSettingsNotifier, EqualizerSettings>(
      EqualizerSettingsNotifier.new,
    );
