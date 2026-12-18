import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../features/online/online_provider.dart';
import 'desktop_online_tracks_page.dart';

/// 网易云“我喜欢的音乐”桌面页。
class DesktopNeteaseLikedSongsPage extends ConsumerWidget {
  const DesktopNeteaseLikedSongsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final liked = ref.watch(onlineLikedPlaylistProvider);

    return liked.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (Object error, StackTrace? stack) => Center(
        child: Text(
          '加载失败：$error',
          textAlign: TextAlign.center,
          style: theme.typeScale.bodyMedium.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
      ),
      data: (rust_online.UiOnlinePlaylist? playlist) {
        if (playlist == null) {
          return Center(
            child: Text(
              '暂无喜欢的音乐',
              style: theme.typeScale.bodyMedium.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        return DesktopOnlineTracksPage(
          kind: DesktopOnlineCollectionKind.playlist,
          source: playlist.source,
          id: playlist.id,
          title: '我喜欢的音乐',
          subtitle: playlist.creator,
          coverUrl: playlist.coverUrl,
        );
      },
    );
  }
}
