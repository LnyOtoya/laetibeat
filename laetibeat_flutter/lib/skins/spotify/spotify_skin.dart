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
/// 桌面端当前使用 Mock 预览壳，移动端暂时为占位页面。不使用 Material You，
/// 也不复用 Expressive 页面组件；数据层仍通过 Riverpod 读取共享 provider。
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
