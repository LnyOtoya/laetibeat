import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/playback/audio_effects.dart';
import '../../core/providers/playback_backend_provider.dart';
import 'equalizer_settings.dart';
import 'persistence.dart' show sharedPreferencesProvider;

const String kMsebEnabledKey = 'audio.mseb.enabled';
const String kMsebValuesKey = 'audio.mseb.values';
const String kMsebPresetKey = 'audio.mseb.preset';
const double kMsebMinValue = -1;
const double kMsebMaxValue = 1;

enum MsebPreset { flat, vocal, warm, bright }

/// 预设值顺序与 [MsebBand.values] 一致，范围 -1..1。
const Map<MsebPreset, List<double>>
kMsebPresetValues = <MsebPreset, List<double>>{
  // Overall temperature, bass extension, bass texture, note thickness,
  // vocals, female overtones, sibilance LF, sibilance HF, impulse response, air
  MsebPreset.flat: <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  MsebPreset.vocal: <double>[0, -0.1, 0, 0.2, 0.5, 0.4, 0, -0.1, 0, 0.1],
  MsebPreset.warm: <double>[0.5, 0.3, 0.2, 0.1, 0, 0, 0, 0, 0, -0.2],
  MsebPreset.bright: <double>[-0.4, -0.1, 0, 0, 0, 0.2, 0.1, 0.2, 0, 0.5],
};

class MsebSettings {
  const MsebSettings({
    required this.enabled,
    required this.values,
    this.preset,
  });

  final bool enabled;
  final List<double> values;
  final MsebPreset? preset;

  MsebSettings copyWith({
    bool? enabled,
    List<double>? values,
    Object? preset = _unset,
  }) {
    return MsebSettings(
      enabled: enabled ?? this.enabled,
      values: values ?? this.values,
      preset: identical(preset, _unset) ? this.preset : preset as MsebPreset?,
    );
  }
}

const Object _unset = Object();

class MsebSettingsNotifier extends Notifier<MsebSettings> {
  @override
  MsebSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final enabled = prefs.getBool(kMsebEnabledKey) ?? false;
    final parsedValues = _parseValues(prefs.getString(kMsebValuesKey));
    final savedPreset = _parsePreset(prefs.getString(kMsebPresetKey));
    final values =
        parsedValues ??
        kMsebPresetValues[savedPreset ?? MsebPreset.flat]!.toList(
          growable: false,
        );
    final preset =
        savedPreset ??
        (parsedValues == null ? MsebPreset.flat : _matchPreset(parsedValues));
    final settings = MsebSettings(
      enabled: enabled,
      values: List<double>.unmodifiable(values),
      preset: preset,
    );
    unawaited(_apply(settings));
    return settings;
  }

  void setEnabled(bool enabled) {
    if (enabled) {
      // MSEB 与十段图形均衡器互斥。
      ref.read(equalizerSettingsProvider.notifier).setEnabled(false);
    }
    final next = state.copyWith(enabled: enabled);
    state = next;
    unawaited(
      ref.read(sharedPreferencesProvider).setBool(kMsebEnabledKey, enabled),
    );
    unawaited(_apply(next));
  }

  void setBandValue(MsebBand band, double value) {
    final clamped = value.clamp(kMsebMinValue, kMsebMaxValue).toDouble();
    final values = List<double>.of(state.values);
    values[band.index] = clamped;
    final next = state.copyWith(
      values: List<double>.unmodifiable(values),
      preset: _matchPreset(values),
    );
    state = next;
    unawaited(_persistValues(next.values));
    unawaited(_persistPreset(next.preset));
    unawaited(_apply(next));
  }

  void setPreset(MsebPreset preset) {
    final values = kMsebPresetValues[preset]!;
    final next = state.copyWith(
      values: List<double>.unmodifiable(values),
      preset: preset,
    );
    state = next;
    unawaited(_persistValues(next.values));
    unawaited(_persistPreset(preset));
    unawaited(_apply(next));
  }

  void reset() {
    final next = state.copyWith(
      values: List<double>.unmodifiable(kMsebPresetValues[MsebPreset.flat]!),
      preset: MsebPreset.flat,
    );
    state = next;
    unawaited(_persistValues(next.values));
    unawaited(_persistPreset(MsebPreset.flat));
    unawaited(_apply(next));
  }

  Future<void> _apply(MsebSettings settings) async {
    try {
      final backend = ref.read(playbackBackendProvider);
      if (backend is MsebController) {
        await (backend as MsebController).configureMseb(
          enabled: settings.enabled,
          values: settings.values,
        );
      }
    } on Object catch (error) {
      debugPrint('应用 MSEB 设置失败: ${error.toString().split('\n').first}');
    }
  }

  Future<void> _persistValues(List<double> values) {
    return ref
        .read(sharedPreferencesProvider)
        .setString(kMsebValuesKey, values.map(_formatValue).join(','));
  }

  Future<void> _persistPreset(MsebPreset? preset) {
    return ref
        .read(sharedPreferencesProvider)
        .setString(kMsebPresetKey, preset?.name ?? 'custom');
  }

  static MsebPreset? _parsePreset(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final preset in MsebPreset.values) {
      if (preset.name == raw) return preset;
    }
    return null;
  }

  static MsebPreset? _matchPreset(List<double> values) {
    for (final preset in MsebPreset.values) {
      final candidate = kMsebPresetValues[preset]!;
      if (candidate.length != values.length) continue;
      var matches = true;
      for (var i = 0; i < values.length; i++) {
        if ((candidate[i] - values[i]).abs() > 0.005) {
          matches = false;
          break;
        }
      }
      if (matches) return preset;
    }
    return null;
  }

  static List<double>? _parseValues(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split(',');
    if (parts.length != MsebBand.values.length) return null;
    final values = List<double>.filled(MsebBand.values.length, 0);
    for (var i = 0; i < parts.length; i++) {
      final parsed = double.tryParse(parts[i]);
      if (parsed == null) return null;
      values[i] = parsed.clamp(kMsebMinValue, kMsebMaxValue).toDouble();
    }
    return List<double>.unmodifiable(values);
  }

  static String _formatValue(double value) => value.toStringAsFixed(3);
}

final msebSettingsProvider =
    NotifierProvider<MsebSettingsNotifier, MsebSettings>(
      MsebSettingsNotifier.new,
    );
