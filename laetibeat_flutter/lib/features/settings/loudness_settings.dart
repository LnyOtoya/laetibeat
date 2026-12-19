import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/playback/audio_effects.dart';
import '../../core/providers/playback_backend_provider.dart';
import 'persistence.dart' show sharedPreferencesProvider;

const String kLoudnessModeKey = 'audio.loudness.mode';
const String kLoudnessPreampKey = 'audio.loudness.preamp_db';
const String kLoudnessFallbackKey = 'audio.loudness.fallback_db';
const String kLoudnessTargetKey = 'audio.loudness.target_lufs';
const double kLoudnessMinDb = -12;
const double kLoudnessMaxDb = 12;
const double kLoudnessMinTargetLufs = -24;
const double kLoudnessMaxTargetLufs = -12;
const double kDefaultLoudnessTargetLufs = -16;

class LoudnessSettings {
  const LoudnessSettings({
    required this.mode,
    required this.preampDb,
    required this.fallbackDb,
    required this.targetLufs,
  });

  final LoudnessMode mode;
  final double preampDb;
  final double fallbackDb;
  final double targetLufs;

  LoudnessSettings copyWith({
    LoudnessMode? mode,
    double? preampDb,
    double? fallbackDb,
    double? targetLufs,
  }) {
    return LoudnessSettings(
      mode: mode ?? this.mode,
      preampDb: preampDb ?? this.preampDb,
      fallbackDb: fallbackDb ?? this.fallbackDb,
      targetLufs: targetLufs ?? this.targetLufs,
    );
  }
}

class LoudnessSettingsNotifier extends Notifier<LoudnessSettings> {
  @override
  LoudnessSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final settings = LoudnessSettings(
      mode: _parseMode(prefs.getString(kLoudnessModeKey)),
      preampDb: _readClamped(
        prefs.getDouble(kLoudnessPreampKey),
        0,
        kLoudnessMinDb,
        kLoudnessMaxDb,
      ),
      fallbackDb: _readClamped(
        prefs.getDouble(kLoudnessFallbackKey),
        0,
        kLoudnessMinDb,
        kLoudnessMaxDb,
      ),
      targetLufs: _readClamped(
        prefs.getDouble(kLoudnessTargetKey),
        kDefaultLoudnessTargetLufs,
        kLoudnessMinTargetLufs,
        kLoudnessMaxTargetLufs,
      ),
    );
    unawaited(_apply(settings));
    return settings;
  }

  void setMode(LoudnessMode mode) {
    final next = state.copyWith(mode: mode);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setString(kLoudnessModeKey, mode.name),
    );
    unawaited(_apply(next));
  }

  void setPreampDb(double value) {
    final clamped = value.clamp(kLoudnessMinDb, kLoudnessMaxDb).toDouble();
    final next = state.copyWith(preampDb: clamped);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setDouble(kLoudnessPreampKey, clamped),
    );
    unawaited(_apply(next));
  }

  void setFallbackDb(double value) {
    final clamped = value.clamp(kLoudnessMinDb, kLoudnessMaxDb).toDouble();
    final next = state.copyWith(fallbackDb: clamped);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setDouble(kLoudnessFallbackKey, clamped),
    );
    unawaited(_apply(next));
  }

  void setTargetLufs(double value) {
    final clamped = value
        .clamp(kLoudnessMinTargetLufs, kLoudnessMaxTargetLufs)
        .toDouble();
    final next = state.copyWith(targetLufs: clamped);
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setDouble(kLoudnessTargetKey, clamped),
    );
    unawaited(_apply(next));
  }

  Future<void> _apply(LoudnessSettings settings) async {
    try {
      final backend = ref.read(playbackBackendProvider);
      if (backend is LoudnessController) {
        await (backend as LoudnessController).configureLoudness(
          mode: settings.mode,
          preampDb: settings.preampDb,
          fallbackDb: settings.fallbackDb,
          targetLufs: settings.targetLufs,
        );
      }
    } on Object catch (error) {
      debugPrint('应用响度归一化设置失败: ${error.toString().split('\n').first}');
    }
  }

  static LoudnessMode _parseMode(String? raw) {
    if (raw == null || raw.isEmpty) return LoudnessMode.off;
    for (final mode in LoudnessMode.values) {
      if (mode.name == raw) return mode;
    }
    return LoudnessMode.off;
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

final loudnessSettingsProvider =
    NotifierProvider<LoudnessSettingsNotifier, LoudnessSettings>(
      LoudnessSettingsNotifier.new,
    );
