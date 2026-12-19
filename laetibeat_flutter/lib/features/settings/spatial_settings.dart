import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/playback/audio_effects.dart';
import '../../core/providers/playback_backend_provider.dart';
import 'persistence.dart' show sharedPreferencesProvider;

const String kStereoWidenEnabledKey = 'audio.spatial.stereo_widen.enabled';
const String kStereoWidenIntensityKey = 'audio.spatial.stereo_widen.intensity';
const String kSurroundEnabledKey = 'audio.spatial.surround.enabled';
const String kSurroundIntensityKey = 'audio.spatial.surround.intensity';
const String kAmbienceEnabledKey = 'audio.spatial.ambience.enabled';
const String kAmbienceIntensityKey = 'audio.spatial.ambience.intensity';
const double kDefaultSpatialIntensity = 0.5;

class SpatialSettings {
  const SpatialSettings({
    required this.stereoWidenEnabled,
    required this.stereoWidenIntensity,
    required this.surroundEnabled,
    required this.surroundIntensity,
    required this.ambienceEnabled,
    required this.ambienceIntensity,
  });

  final bool stereoWidenEnabled;
  final double stereoWidenIntensity;
  final bool surroundEnabled;
  final double surroundIntensity;
  final bool ambienceEnabled;
  final double ambienceIntensity;

  SpatialSettings copyWith({
    bool? stereoWidenEnabled,
    double? stereoWidenIntensity,
    bool? surroundEnabled,
    double? surroundIntensity,
    bool? ambienceEnabled,
    double? ambienceIntensity,
  }) {
    return SpatialSettings(
      stereoWidenEnabled: stereoWidenEnabled ?? this.stereoWidenEnabled,
      stereoWidenIntensity: stereoWidenIntensity ?? this.stereoWidenIntensity,
      surroundEnabled: surroundEnabled ?? this.surroundEnabled,
      surroundIntensity: surroundIntensity ?? this.surroundIntensity,
      ambienceEnabled: ambienceEnabled ?? this.ambienceEnabled,
      ambienceIntensity: ambienceIntensity ?? this.ambienceIntensity,
    );
  }
}

class SpatialSettingsNotifier extends Notifier<SpatialSettings> {
  @override
  SpatialSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final storedStereo = prefs.getBool(kStereoWidenEnabledKey) ?? false;
    final storedSurround = prefs.getBool(kSurroundEnabledKey) ?? false;
    final storedAmbience = prefs.getBool(kAmbienceEnabledKey) ?? false;
    // 旧版本可能同时保存为开启：启动时做一次互斥迁移，按
    // 立体声扩展 > 环绕声 > 空间氛围的优先级保留一个。
    final stereoEnabled = storedStereo;
    final surroundEnabled = !stereoEnabled && storedSurround;
    final ambienceEnabled =
        !stereoEnabled && !surroundEnabled && storedAmbience;
    if (storedSurround && !surroundEnabled) {
      unawaited(prefs.setBool(kSurroundEnabledKey, false));
    }
    if (storedAmbience && !ambienceEnabled) {
      unawaited(prefs.setBool(kAmbienceEnabledKey, false));
    }
    final settings = SpatialSettings(
      stereoWidenEnabled: stereoEnabled,
      stereoWidenIntensity: _readIntensity(
        prefs.getDouble(kStereoWidenIntensityKey),
      ),
      surroundEnabled: surroundEnabled,
      surroundIntensity: _readIntensity(prefs.getDouble(kSurroundIntensityKey)),
      ambienceEnabled: ambienceEnabled,
      ambienceIntensity: _readIntensity(prefs.getDouble(kAmbienceIntensityKey)),
    );
    unawaited(_apply(settings));
    return settings;
  }

  void setStereoWidenEnabled(bool enabled) {
    final next = state.copyWith(
      stereoWidenEnabled: enabled,
      surroundEnabled: enabled ? false : state.surroundEnabled,
      ambienceEnabled: enabled ? false : state.ambienceEnabled,
    );
    _commit(next, clearSurround: enabled, clearAmbience: enabled);
  }

  void setStereoWidenIntensity(double value) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    final next = state.copyWith(stereoWidenIntensity: clamped);
    _commit(next, persistStereoIntensity: clamped);
  }

  void setSurroundEnabled(bool enabled) {
    final next = state.copyWith(
      surroundEnabled: enabled,
      stereoWidenEnabled: enabled ? false : state.stereoWidenEnabled,
      ambienceEnabled: enabled ? false : state.ambienceEnabled,
    );
    _commit(next, clearStereo: enabled, clearAmbience: enabled);
  }

  void setSurroundIntensity(double value) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    final next = state.copyWith(surroundIntensity: clamped);
    _commit(next, persistSurroundIntensity: clamped);
  }

  void setAmbienceEnabled(bool enabled) {
    final next = state.copyWith(
      ambienceEnabled: enabled,
      stereoWidenEnabled: enabled ? false : state.stereoWidenEnabled,
      surroundEnabled: enabled ? false : state.surroundEnabled,
    );
    _commit(next, clearStereo: enabled, clearSurround: enabled);
  }

  void setAmbienceIntensity(double value) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    final next = state.copyWith(ambienceIntensity: clamped);
    _commit(next, persistAmbienceIntensity: clamped);
  }

  void _commit(
    SpatialSettings next, {
    bool clearStereo = false,
    bool clearSurround = false,
    bool clearAmbience = false,
    double? persistStereoIntensity,
    double? persistSurroundIntensity,
    double? persistAmbienceIntensity,
  }) {
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    unawaited(prefs.setBool(kStereoWidenEnabledKey, next.stereoWidenEnabled));
    unawaited(prefs.setBool(kSurroundEnabledKey, next.surroundEnabled));
    unawaited(prefs.setBool(kAmbienceEnabledKey, next.ambienceEnabled));
    if (clearStereo) {
      unawaited(prefs.setBool(kStereoWidenEnabledKey, false));
    }
    if (clearSurround) {
      unawaited(prefs.setBool(kSurroundEnabledKey, false));
    }
    if (clearAmbience) {
      unawaited(prefs.setBool(kAmbienceEnabledKey, false));
    }
    if (persistStereoIntensity != null) {
      unawaited(
        prefs.setDouble(kStereoWidenIntensityKey, persistStereoIntensity),
      );
    }
    if (persistSurroundIntensity != null) {
      unawaited(
        prefs.setDouble(kSurroundIntensityKey, persistSurroundIntensity),
      );
    }
    if (persistAmbienceIntensity != null) {
      unawaited(
        prefs.setDouble(kAmbienceIntensityKey, persistAmbienceIntensity),
      );
    }
    unawaited(_apply(next));
  }

  Future<void> _apply(SpatialSettings settings) async {
    try {
      final backend = ref.read(playbackBackendProvider);
      if (backend is SpatialEffectsController) {
        await (backend as SpatialEffectsController).configureSpatial(
          stereoWidenEnabled: settings.stereoWidenEnabled,
          stereoWidenIntensity: settings.stereoWidenIntensity,
          surroundEnabled: settings.surroundEnabled,
          surroundIntensity: settings.surroundIntensity,
          ambienceEnabled: settings.ambienceEnabled,
          ambienceIntensity: settings.ambienceIntensity,
        );
      }
    } on Object catch (error) {
      debugPrint('应用声场效果设置失败: ${error.toString().split('\n').first}');
    }
  }

  static double _readIntensity(double? value) {
    return (value ?? kDefaultSpatialIntensity).clamp(0.0, 1.0).toDouble();
  }
}

final spatialSettingsProvider =
    NotifierProvider<SpatialSettingsNotifier, SpatialSettings>(
      SpatialSettingsNotifier.new,
    );
