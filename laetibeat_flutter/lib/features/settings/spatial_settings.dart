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
const double kDefaultSpatialIntensity = 0.5;

class SpatialSettings {
  const SpatialSettings({
    required this.stereoWidenEnabled,
    required this.stereoWidenIntensity,
    required this.surroundEnabled,
    required this.surroundIntensity,
  });

  final bool stereoWidenEnabled;
  final double stereoWidenIntensity;
  final bool surroundEnabled;
  final double surroundIntensity;

  SpatialSettings copyWith({
    bool? stereoWidenEnabled,
    double? stereoWidenIntensity,
    bool? surroundEnabled,
    double? surroundIntensity,
  }) {
    return SpatialSettings(
      stereoWidenEnabled: stereoWidenEnabled ?? this.stereoWidenEnabled,
      stereoWidenIntensity: stereoWidenIntensity ?? this.stereoWidenIntensity,
      surroundEnabled: surroundEnabled ?? this.surroundEnabled,
      surroundIntensity: surroundIntensity ?? this.surroundIntensity,
    );
  }
}

class SpatialSettingsNotifier extends Notifier<SpatialSettings> {
  @override
  SpatialSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final storedStereo = prefs.getBool(kStereoWidenEnabledKey) ?? false;
    final storedSurround = prefs.getBool(kSurroundEnabledKey) ?? false;
    // 旧版本可能同时保存为开启：启动时做一次互斥迁移，保留立体声扩展。
    final stereoEnabled = storedStereo;
    final surroundEnabled = storedStereo && storedSurround
        ? false
        : storedSurround;
    if (storedStereo && storedSurround) {
      unawaited(prefs.setBool(kSurroundEnabledKey, false));
    }
    final settings = SpatialSettings(
      stereoWidenEnabled: stereoEnabled,
      stereoWidenIntensity: _readIntensity(
        prefs.getDouble(kStereoWidenIntensityKey),
      ),
      surroundEnabled: surroundEnabled,
      surroundIntensity: _readIntensity(prefs.getDouble(kSurroundIntensityKey)),
    );
    unawaited(_apply(settings));
    return settings;
  }

  void setStereoWidenEnabled(bool enabled) {
    final next = state.copyWith(
      stereoWidenEnabled: enabled,
      surroundEnabled: enabled ? false : state.surroundEnabled,
    );
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    unawaited(prefs.setBool(kStereoWidenEnabledKey, next.stereoWidenEnabled));
    if (enabled) {
      unawaited(prefs.setBool(kSurroundEnabledKey, false));
    }
    unawaited(_apply(next));
  }

  void setStereoWidenIntensity(double value) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    final next = state.copyWith(stereoWidenIntensity: clamped);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setDouble(kStereoWidenIntensityKey, clamped),
    );
    unawaited(_apply(next));
  }

  void setSurroundEnabled(bool enabled) {
    final next = state.copyWith(
      surroundEnabled: enabled,
      stereoWidenEnabled: enabled ? false : state.stereoWidenEnabled,
    );
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    unawaited(prefs.setBool(kSurroundEnabledKey, next.surroundEnabled));
    if (enabled) {
      unawaited(prefs.setBool(kStereoWidenEnabledKey, false));
    }
    unawaited(_apply(next));
  }

  void setSurroundIntensity(double value) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    final next = state.copyWith(surroundIntensity: clamped);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setDouble(kSurroundIntensityKey, clamped),
    );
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
