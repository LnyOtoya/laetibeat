import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../features/player/cover_provider.dart';
import '../../../../widgets/player/playback_panel.dart';
import '../library/online/online_song_wiki_page.dart';
import '../mobile_navigation.dart';
import '../routes.dart';

/// Shared-element tag for the mini player → full player artwork transition.
const String mobileNowPlayingCoverHeroTag = 'mobile_now_playing_cover';

/// 移动端全屏播放页。只负责页面外壳，播放面板本身是共享展示核心。
class MobilePlaybackPage extends ConsumerWidget {
  const MobilePlaybackPage({
    super.key,
    this.onOpenQueue,
    this.embedded = false,
  });

  final VoidCallback? onOpenQueue;

  /// 嵌入桌面右侧播放器 Dock 时不创建全屏 Scaffold / SafeArea。
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PlaybackCoverScope(
      accentCanvas: true,
      child: Builder(
        builder: (inner) {
          final panel = PlaybackPanel(
            fullscreen: true,
            heroTag: embedded ? null : mobileNowPlayingCoverHeroTag,
            onOpenQueue: onOpenQueue,
            onOpenSongWiki: (track) => pushMobileRootPage(
              inner,
              OnlineSongWikiPage(track: track),
              name: MobileRoutes.songWiki,
            ),
          );
          if (embedded) return panel;

          final theme = M3ETheme.of(inner);
          final coverInfo = ref.watch(playbackCoverProvider).value;
          return Scaffold(
            backgroundColor: playbackPanelBackground(inner, theme, coverInfo),
            body: SafeArea(child: panel),
          );
        },
      ),
    );
  }
}
