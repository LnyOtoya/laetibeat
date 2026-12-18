import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'persistence.dart' show sharedPreferencesProvider;

const String kSpotifyMockPreviewKey = 'spotify.desktop.mock_preview';

/// 桌面端 Spotify 皮肤是否使用 Mock 预览页面。
///
/// 默认关闭：桌面端使用真实数据壳；开启后回退到 [MockSpotifyShell] 预览。
class SpotifyMockPreviewNotifier extends Notifier<bool> {
  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(kSpotifyMockPreviewKey) ?? false;
  }

  void setEnabled(bool enabled) {
    state = enabled;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setBool(kSpotifyMockPreviewKey, enabled),
    );
  }
}

final spotifyMockPreviewProvider =
    NotifierProvider<SpotifyMockPreviewNotifier, bool>(
      SpotifyMockPreviewNotifier.new,
    );
