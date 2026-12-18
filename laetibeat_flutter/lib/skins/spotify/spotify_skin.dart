import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_form_factor.dart';
import '../../app/skin/app_skin.dart';
import '../../pages/spotify/desktop/mock/mock_shell.dart';
import '../../pages/spotify/mobile/spotify_mobile_app.dart';
import 'design/theme/spotify_theme.dart';

/// Spotify 皮肤。
///
/// 桌面端统一使用 Spotify Mock 壳的 UI，设置中的 Mock 预览开关只切换数据
/// 来源（Mock 假数据 / 共享 Provider 真实数据）；移动端暂时为占位页面。
/// 不使用 Material You，也不复用 Expressive 页面组件。
class SpotifySkin implements AppSkin {
  const SpotifySkin();

  @override
  AppSkinId get id => AppSkinId.spotify;

  @override
  Widget buildRoot(BuildContext context, WidgetRef ref) {
    final formFactor = ref.watch(appFormFactorProvider);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Laetibeat',
      theme: SpotifyTheme.data,
      darkTheme: SpotifyTheme.data,
      themeMode: ThemeMode.dark,
      home: formFactor == AppFormFactor.mobile
          ? const SpotifyMobileApp()
          : const MockSpotifyShell(),
    );
  }
}
