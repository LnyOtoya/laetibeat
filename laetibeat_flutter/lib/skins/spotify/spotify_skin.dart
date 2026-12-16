import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/skin/app_skin.dart';
import '../../pages/spotify/desktop/mock/mock_shell.dart';
import 'design/theme/spotify_theme.dart';

/// Spotify 皮肤（当前实现为桌面端预览）。
///
/// 不使用 Material You，也不复用移动端页面组件。数据层仍通过 Riverpod
/// 读取共享 provider。
class SpotifySkin implements AppSkin {
  const SpotifySkin();

  @override
  AppSkinId get id => AppSkinId.spotify;

  @override
  Widget buildRoot(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Laetibeat',
      theme: SpotifyTheme.data,
      darkTheme: SpotifyTheme.data,
      themeMode: ThemeMode.dark,
      home: const MockSpotifyShell(),
    );
  }
}
