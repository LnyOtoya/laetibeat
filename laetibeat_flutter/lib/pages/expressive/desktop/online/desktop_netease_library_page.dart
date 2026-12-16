import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../widgets/online_cover.dart';
import '../../../../features/online/online_provider.dart';
import 'desktop_netease_liked_songs_page.dart';
import 'desktop_online_collection_page.dart';

/// 网易云模式的桌面音乐库首页。
class DesktopNeteaseLibraryPage extends ConsumerWidget {
  const DesktopNeteaseLibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final profile = ref.watch(onlineUserProfileProvider);
    final liked = ref.watch(onlineLikedPlaylistProvider);
    final created = ref.watch(
      onlineCreatedPlaylistsPageProvider((page: 1, limit: 100)),
    );
    final collected = ref.watch(
      onlineCollectedPlaylistsPageProvider((page: 1, limit: 100)),
    );
    final albums = ref.watch(
      onlineCollectedAlbumsPageProvider((page: 1, limit: 100)),
    );

    void open(Widget page) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    }

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          theme.spacing.lg,
          theme.spacing.lg,
          theme.spacing.lg,
          theme.spacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                OnlineCover(
                  url: profile.value?.avatarUrl,
                  size: 68,
                  borderRadius: BorderRadius.circular(34),
                ),
                SizedBox(width: theme.spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        profile.value?.nickname.trim().isNotEmpty == true
                            ? profile.value!.nickname
                            : '网易云用户',
                        style: theme.typeScale.headlineSmall.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: theme.spacing.xs),
                      Text(
                        '我的音乐',
                        style: theme.typeScale.bodyMedium.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                M3EButton(
                  label: const Text('刷新'),
                  style: M3EButtonStyle.tonal,
                  size: M3EButtonSize.sm,
                  onPressed: () {
                    ref.invalidate(onlineUserProfileProvider);
                    ref.invalidate(onlineLikedPlaylistProvider);
                    ref.invalidate(onlineCreatedPlaylistsPageProvider);
                    ref.invalidate(onlineCollectedPlaylistsPageProvider);
                    ref.invalidate(onlineCollectedAlbumsPageProvider);
                  },
                ),
              ],
            ),
            SizedBox(height: theme.spacing.xl),
            Text(
              '我的收藏',
              style: theme.typeScale.titleLarge.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: theme.spacing.md),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 320,
                mainAxisExtent: 88,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              children: <Widget>[
                _LibraryQuickCard(
                  icon: M3EIcons.favorite,
                  title: '我喜欢的音乐',
                  subtitle: liked.value == null
                      ? '喜欢的歌曲'
                      : '${liked.value!.trackCount} 首歌曲',
                  onTap: () => open(const DesktopNeteaseLikedSongsPage()),
                ),
                _LibraryQuickCard(
                  icon: M3EIcons.playlist_play,
                  title: '创建的歌单',
                  subtitle: '${created.value?.length ?? 0} 个歌单',
                  onTap: () => open(
                    const DesktopOnlineCollectionPage(
                      kind: DesktopOnlineCollectionPageKind.createdPlaylists,
                    ),
                  ),
                ),
                _LibraryQuickCard(
                  icon: M3EIcons.playlist_add,
                  title: '收藏的歌单',
                  subtitle: '${collected.value?.length ?? 0} 个歌单',
                  onTap: () => open(
                    const DesktopOnlineCollectionPage(
                      kind: DesktopOnlineCollectionPageKind.collectedPlaylists,
                    ),
                  ),
                ),
                _LibraryQuickCard(
                  icon: M3EIcons.album,
                  title: '收藏的专辑',
                  subtitle: '${albums.value?.length ?? 0} 张专辑',
                  onTap: () => open(
                    const DesktopOnlineCollectionPage(
                      kind: DesktopOnlineCollectionPageKind.albums,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryQuickCard extends StatelessWidget {
  const _LibraryQuickCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      padding: EdgeInsets.all(theme.spacing.md),
      onPressed: onTap,
      child: Row(
        children: <Widget>[
          M3EShapeContainer.square(
            width: 44,
            height: 44,
            color: scheme.secondaryContainer,
            child: Icon(icon, size: 22, color: scheme.onSecondaryContainer),
          ),
          SizedBox(width: theme.spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.titleSmall.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(M3EIcons.chevron_right, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
