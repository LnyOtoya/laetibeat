import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../mobile/player/mobile_playback_page.dart';

/// 桌面右侧播放器 Dock。
///
/// 复用移动端播放页的核心内容，但不创建移动端全屏 Scaffold。
class DesktopPlaybackDock extends StatelessWidget {
  const DesktopPlaybackDock({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;

    return ColoredBox(
      color: scheme.surfaceContainerLow,
      child: const ClipRect(child: MobilePlaybackPage(embedded: true)),
    );
  }
}
