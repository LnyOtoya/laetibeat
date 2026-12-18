import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../widgets/online_cover.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';
import 'desktop_online_tracks_page.dart';

/// 网易云桌面艺术家详情。
class DesktopNeteaseArtistPage extends ConsumerWidget {
  const DesktopNeteaseArtistPage({super.key, required this.artist});

  final OnlineArtist artist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final detail = ref.watch(onlineArtistDetailProvider(artist.id));
    final topSongs = ref.watch(onlineArtistTopSongsProvider(artist.id));
    final albums = ref.watch(
      onlineArtistAlbumsPageProvider((id: artist.id, page: 1, limit: 50)),
    );
    final name = detail.value?.name.trim().isNotEmpty == true
        ? detail.value!.name
        : artist.name;
    final coverUrl = detail.value?.avatarUrl ?? artist.coverUrl;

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
                M3EIconButton(
                  size: M3EIconButtonSize.sm,
                  icon: const Icon(M3EIcons.arrow_back),
                  tooltip: '返回',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                SizedBox(width: theme.spacing.md),
                OnlineCover(
                  url: coverUrl,
                  size: 88,
                  borderRadius: BorderRadius.circular(44),
                ),
                SizedBox(width: theme.spacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        name,
                        style: theme.typeScale.headlineMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: theme.spacing.xs),
                      Text(
                        [
                          if (artist.trackCount > 0) '${artist.trackCount} 首歌曲',
                          if (artist.albumCount > 0) '${artist.albumCount} 张专辑',
                        ].join(' · '),
                        style: theme.typeScale.bodyMedium.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (detail.value?.briefDesc.trim().isNotEmpty == true) ...<Widget>[
              SizedBox(height: theme.spacing.lg),
              Text(
                detail.value!.briefDesc,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.bodyMedium.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            SizedBox(height: theme.spacing.xl),
            Text(
              '热门歌曲',
              style: theme.typeScale.titleLarge.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: theme.spacing.sm),
            topSongs.when(
              loading: () => const _Message(message: '正在加载歌曲…'),
              error: (Object error, StackTrace? stack) =>
                  _Message(message: '加载失败：$error'),
              data: (List<rust.UiTrack> tracks) {
                if (tracks.isEmpty) return const _Message(message: '暂无歌曲');
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tracks.length > 20 ? 20 : tracks.length,
                  itemBuilder: (BuildContext context, int index) {
                    final track = tracks[index];
                    return M3EListItem(
                      onTap: () => ref
                          .read(playerProvider.notifier)
                          .load(tracks, index, source: name),
                      leading: OnlineCover(url: track.coverId, size: 44),
                      headline: track.title,
                      supportingText: track.artist,
                      trailingText: track.duration,
                    );
                  },
                );
              },
            ),
            SizedBox(height: theme.spacing.xl),
            Text(
              '专辑',
              style: theme.typeScale.titleLarge.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: theme.spacing.sm),
            albums.when(
              loading: () => const _Message(message: '正在加载专辑…'),
              error: (Object error, StackTrace? stack) =>
                  _Message(message: '加载失败：$error'),
              data: (OnlineArtistAlbumPage page) {
                if (page.albums.isEmpty) return const _Message(message: '暂无专辑');
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 170,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.76,
                  ),
                  itemCount: page.albums.length,
                  itemBuilder: (BuildContext context, int index) {
                    final album = page.albums[index];
                    return _AlbumCard(
                      album: album,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DesktopOnlineTracksPage(
                            kind: DesktopOnlineCollectionKind.album,
                            source: 'netease',
                            id: album.id,
                            title: album.name,
                            subtitle: name,
                            coverUrl: album.coverUrl,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album, required this.onTap});

  final OnlineArtistAlbum album;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return OnlineCover(
                  url: album.coverUrl,
                  size: constraints.maxWidth,
                  borderRadius: BorderRadius.zero,
                );
              },
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                theme.spacing.sm,
                theme.spacing.xs,
                theme.spacing.sm,
                theme.spacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    album.size > 0 ? '${album.size} 首' : '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: theme.spacing.lg),
      child: Text(
        message,
        style: theme.typeScale.bodyMedium.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
