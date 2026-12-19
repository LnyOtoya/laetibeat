import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/playback/audio_effects.dart';
import '../../core/providers/playback_backend_provider.dart';
import 'persistence.dart' show sharedPreferencesProvider;

const String kBassEnhancementEnabledKey = 'audio.bass.enabled';
const String kBassEnhancementIntensityKey = 'audio.bass.intensity';
const double kDefaultBassEnhancementIntensity = 0.5;

class BassEnhancementSettings {
  const BassEnhancementSettings({
    required this.enabled,
    required this.intensity,
  });

  final bool enabled;
  final double intensity;

  BassEnhancementSettings copyWith({bool? enabled, double? intensity}) {
    return BassEnhancementSettings(
      enabled: enabled ?? this.enabled,
      intensity: intensity ?? this.intensity,
    );
  }
}

class BassEnhancementSettingsNotifier
    extends Notifier<BassEnhancementSettings> {
  @override
  BassEnhancementSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final settings = BassEnhancementSettings(
      enabled: prefs.getBool(kBassEnhancementEnabledKey) ?? false,
      intensity: _readIntensity(prefs.getDouble(kBassEnhancementIntensityKey)),
    );
    unawaited(_apply(settings));
    return settings;
  }

  void setEnabled(bool enabled) {
    final next = state.copyWith(enabled: enabled);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setBool(kBassEnhancementEnabledKey, enabled),
    );
    unawaited(_apply(next));
  }

  void setIntensity(double value) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    final next = state.copyWith(intensity: clamped);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setDouble(kBassEnhancementIntensityKey, clamped),
    );
    unawaited(_apply(next));
  }

  Future<void> _apply(BassEnhancementSettings settings) async {
    try {
      final backend = ref.read(playbackBackendProvider);
      if (backend is BassEnhancementController) {
        await (backend as BassEnhancementController).configureBassEnhancement(
          enabled: settings.enabled,
          intensity: settings.intensity,
        );
      }
    } on Object catch (error) {
      debugPrint('应用低音增强设置失败: ${error.toString().split('\n').first}');
    }
  }

  static double _readIntensity(double? value) {
    return (value ?? kDefaultBassEnhancementIntensity)
        .clamp(0.0, 1.0)
        .toDouble();
  }
}

final bassEnhancementSettingsProvider =
    NotifierProvider<BassEnhancementSettingsNotifier, BassEnhancementSettings>(
      BassEnhancementSettingsNotifier.new,
    );
