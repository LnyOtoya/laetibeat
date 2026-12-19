import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/playback/playback_backend.dart';
import '../../core/providers/playback_backend_provider.dart';
import 'persistence.dart' show sharedPreferencesProvider;

const String kGaplessEnabledKey = 'audio.gapless.enabled';

class GaplessSettings {
  const GaplessSettings({required this.enabled});

  final bool enabled;

  GaplessSettings copyWith({bool? enabled}) {
    return GaplessSettings(enabled: enabled ?? this.enabled);
  }
}

class GaplessSettingsNotifier extends Notifier<GaplessSettings> {
  @override
  GaplessSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final settings = GaplessSettings(
      enabled: prefs.getBool(kGaplessEnabledKey) ?? true,
    );
    unawaited(_apply(settings.enabled));
    return settings;
  }

  void setEnabled(bool enabled) {
    final next = state.copyWith(enabled: enabled);
    state = next;
    unawaited(
      ref.read(sharedPreferencesProvider).setBool(kGaplessEnabledKey, enabled),
    );
    unawaited(_apply(enabled));
  }

  Future<void> _apply(bool enabled) async {
    try {
      final backend = ref.read(playbackBackendProvider);
      if (backend is GaplessPlaybackController) {
        await (backend as GaplessPlaybackController).setGaplessEnabled(enabled);
      }
    } on Object catch (error) {
      debugPrint('应用无缝播放设置失败: ${error.toString().split('\n').first}');
    }
  }
}

final gaplessSettingsProvider =
    NotifierProvider<GaplessSettingsNotifier, GaplessSettings>(
      GaplessSettingsNotifier.new,
    );
