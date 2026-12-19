import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/playback/audio_effects.dart';
import '../../core/providers/playback_backend_provider.dart';
import 'persistence.dart' show sharedPreferencesProvider;

const String kCompressorEnabledKey = 'audio.dynamics.compressor.enabled';
const String kCompressorThresholdKey = 'audio.dynamics.compressor.threshold_db';
const String kCompressorRatioKey = 'audio.dynamics.compressor.ratio';
const String kLimiterEnabledKey = 'audio.dynamics.limiter.enabled';
const String kLimiterCeilingKey = 'audio.dynamics.limiter.ceiling_db';
const double kCompressorMinThresholdDb = -48;
const double kCompressorMaxThresholdDb = 0;
const double kDefaultCompressorThresholdDb = -24;
const double kCompressorMinRatio = 1;
const double kCompressorMaxRatio = 8;
const double kDefaultCompressorRatio = 2;
const double kLimiterMinCeilingDb = -12;
const double kLimiterMaxCeilingDb = 0;
const double kDefaultLimiterCeilingDb = -1.5;

class DynamicsSettings {
  const DynamicsSettings({
    required this.compressorEnabled,
    required this.compressorThresholdDb,
    required this.compressorRatio,
    required this.limiterEnabled,
    required this.limiterCeilingDb,
  });

  final bool compressorEnabled;
  final double compressorThresholdDb;
  final double compressorRatio;
  final bool limiterEnabled;
  final double limiterCeilingDb;

  DynamicsSettings copyWith({
    bool? compressorEnabled,
    double? compressorThresholdDb,
    double? compressorRatio,
    bool? limiterEnabled,
    double? limiterCeilingDb,
  }) {
    return DynamicsSettings(
      compressorEnabled: compressorEnabled ?? this.compressorEnabled,
      compressorThresholdDb:
          compressorThresholdDb ?? this.compressorThresholdDb,
      compressorRatio: compressorRatio ?? this.compressorRatio,
      limiterEnabled: limiterEnabled ?? this.limiterEnabled,
      limiterCeilingDb: limiterCeilingDb ?? this.limiterCeilingDb,
    );
  }
}

class DynamicsSettingsNotifier extends Notifier<DynamicsSettings> {
  @override
  DynamicsSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final settings = DynamicsSettings(
      compressorEnabled: prefs.getBool(kCompressorEnabledKey) ?? false,
      compressorThresholdDb: _readClamped(
        prefs.getDouble(kCompressorThresholdKey),
        kDefaultCompressorThresholdDb,
        kCompressorMinThresholdDb,
        kCompressorMaxThresholdDb,
      ),
      compressorRatio: _readClamped(
        prefs.getDouble(kCompressorRatioKey),
        kDefaultCompressorRatio,
        kCompressorMinRatio,
        kCompressorMaxRatio,
      ),
      limiterEnabled: prefs.getBool(kLimiterEnabledKey) ?? false,
      limiterCeilingDb: _readClamped(
        prefs.getDouble(kLimiterCeilingKey),
        kDefaultLimiterCeilingDb,
        kLimiterMinCeilingDb,
        kLimiterMaxCeilingDb,
      ),
    );
    unawaited(_apply(settings));
    return settings;
  }

  void setCompressorEnabled(bool enabled) {
    _update(
      state.copyWith(compressorEnabled: enabled),
      persist: () => ref
          .read(sharedPreferencesProvider)
          .setBool(kCompressorEnabledKey, enabled),
    );
  }

  void setCompressorThresholdDb(double value) {
    final clamped = value
        .clamp(kCompressorMinThresholdDb, kCompressorMaxThresholdDb)
        .toDouble();
    _update(
      state.copyWith(compressorThresholdDb: clamped),
      persist: () => ref
          .read(sharedPreferencesProvider)
          .setDouble(kCompressorThresholdKey, clamped),
    );
  }

  void setCompressorRatio(double value) {
    final clamped = value
        .clamp(kCompressorMinRatio, kCompressorMaxRatio)
        .toDouble();
    _update(
      state.copyWith(compressorRatio: clamped),
      persist: () => ref
          .read(sharedPreferencesProvider)
          .setDouble(kCompressorRatioKey, clamped),
    );
  }

  void setLimiterEnabled(bool enabled) {
    _update(
      state.copyWith(limiterEnabled: enabled),
      persist: () => ref
          .read(sharedPreferencesProvider)
          .setBool(kLimiterEnabledKey, enabled),
    );
  }

  void setLimiterCeilingDb(double value) {
    final clamped = value
        .clamp(kLimiterMinCeilingDb, kLimiterMaxCeilingDb)
        .toDouble();
    _update(
      state.copyWith(limiterCeilingDb: clamped),
      persist: () => ref
          .read(sharedPreferencesProvider)
          .setDouble(kLimiterCeilingKey, clamped),
    );
  }

  void _update(
    DynamicsSettings next, {
    required Future<void> Function() persist,
  }) {
    state = next;
    unawaited(persist());
    unawaited(_apply(next));
  }

  Future<void> _apply(DynamicsSettings settings) async {
    try {
      final backend = ref.read(playbackBackendProvider);
      if (backend is DynamicsController) {
        await (backend as DynamicsController).configureDynamics(
          compressorEnabled: settings.compressorEnabled,
          compressorThresholdDb: settings.compressorThresholdDb,
          compressorRatio: settings.compressorRatio,
          limiterEnabled: settings.limiterEnabled,
          limiterCeilingDb: settings.limiterCeilingDb,
        );
      }
    } on Object catch (error) {
      debugPrint('应用动态控制设置失败: ${error.toString().split('\n').first}');
    }
  }

  static double _readClamped(
    double? value,
    double fallback,
    double min,
    double max,
  ) {
    return (value ?? fallback).clamp(min, max).toDouble();
  }
}

final dynamicsSettingsProvider =
    NotifierProvider<DynamicsSettingsNotifier, DynamicsSettings>(
      DynamicsSettingsNotifier.new,
    );
