import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_form_factor.dart';
import '../../app/skin/app_skin.dart';
import '../../features/settings/spotify_preview_settings.dart';
import '../../pages/spotify/desktop/mock/mock_shell.dart';
import '../../pages/spotify/desktop/shell/spotify_shell.dart';
import '../../pages/spotify/mobile/spotify_mobile_app.dart';
import 'design/theme/spotify_theme.dart';

/// Spotify 皮肤。
///
/// 桌面端默认使用真实数据壳，可在设置中开启 Mock 预览；移动端暂时为占位
/// 页面。不使用 Material You，也不复用 Expressive 页面组件；数据层仍通过
/// Riverpod 读取共享 provider。
class SpotifySkin implements AppSkin {
  const SpotifySkin();

  @override
  AppSkinId get id => AppSkinId.spotify;

  @override
  Widget buildRoot(BuildContext context, WidgetRef ref) {
    final formFactor = ref.watch(appFormFactorProvider);
    final useMockPreview = ref.watch(spotifyMockPreviewProvider);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Laetibeat',
      theme: SpotifyTheme.data,
      darkTheme: SpotifyTheme.data,
      themeMode: ThemeMode.dark,
      home: formFactor == AppFormFactor.mobile
          ? const SpotifyMobileApp()
          : useMockPreview
          ? const MockSpotifyShell()
          : const SpotifyShell(),
    );
  }
}
