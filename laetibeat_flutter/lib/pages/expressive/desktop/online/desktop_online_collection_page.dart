import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../widgets/online_cover.dart';
import '../../../../features/online/online_provider.dart';
import 'desktop_online_tracks_page.dart';

enum DesktopOnlineCollectionPageKind {
  createdPlaylists,
  collectedPlaylists,
  albums,
}

/// 桌面在线歌单 / 专辑集合页。
class DesktopOnlineCollectionPage extends ConsumerWidget {
  const DesktopOnlineCollectionPage({super.key, required this.kind});

  final DesktopOnlineCollectionPageKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (kind) {
      DesktopOnlineCollectionPageKind.createdPlaylists => _Playlists(
        title: '创建的歌单',
        async: ref.watch(
          onlineCreatedPlaylistsPageProvider((page: 1, limit: 100)),
        ),
      ),
      DesktopOnlineCollectionPageKind.collectedPlaylists => _Playlists(
        title: '收藏的歌单',
        async: ref.watch(
          onlineCollectedPlaylistsPageProvider((page: 1, limit: 100)),
        ),
      ),
      DesktopOnlineCollectionPageKind.albums => _Albums(
        async: ref.watch(
          onlineCollectedAlbumsPageProvider((page: 1, limit: 100)),
        ),
      ),
    };
  }
}

class _Playlists extends StatelessWidget {
  const _Playlists({required this.title, required this.async});

  final String title;
  final AsyncValue<List<rust_online.UiOnlinePlaylist>> async;

  @override
  Widget build(BuildContext context) {
    return _CollectionScaffold(
      title: title,
      child: async.when(
        loading: () => const Center(
          child: M3ELoadingIndicator(
            variant: M3ELoadingIndicatorVariant.contained,
          ),
        ),
        error: (Object error, StackTrace? stack) =>
            _Message(message: '加载失败：$error'),
        data: (List<rust_online.UiOnlinePlaylist> playlists) {
          if (playlists.isEmpty) return const _Message(message: '暂无歌单');
          return _CollectionGrid(
            entries: <_CollectionEntry>[
              for (final playlist in playlists)
                _CollectionEntry(
                  title: playlist.name,
                  subtitle: [
                    if (playlist.trackCount > 0) '${playlist.trackCount} 首',
                    if (playlist.creator?.trim().isNotEmpty ?? false)
                      playlist.creator!.trim(),
                  ].join(' · '),
                  coverUrl: playlist.coverUrl,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DesktopOnlineTracksPage(
                        kind: DesktopOnlineCollectionKind.playlist,
                        source: playlist.source,
                        id: playlist.id,
                        title: playlist.name,
                        subtitle: playlist.creator,
                        coverUrl: playlist.coverUrl,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Albums extends StatelessWidget {
  const _Albums({required this.async});

  final AsyncValue<List<rust_online.UiOnlineAlbum>> async;

  @override
  Widget build(BuildContext context) {
    return _CollectionScaffold(
      title: '收藏的专辑',
      child: async.when(
        loading: () => const Center(
          child: M3ELoadingIndicator(
            variant: M3ELoadingIndicatorVariant.contained,
          ),
        ),
        error: (Object error, StackTrace? stack) =>
            _Message(message: '加载失败：$error'),
        data: (List<rust_online.UiOnlineAlbum> albums) {
          if (albums.isEmpty) return const _Message(message: '暂无收藏专辑');
          return _CollectionGrid(
            entries: <_CollectionEntry>[
              for (final album in albums)
                _CollectionEntry(
                  title: album.name,
                  subtitle: [
                    if (album.artist?.trim().isNotEmpty ?? false)
                      album.artist!.trim(),
                    if (album.trackCount > 0) '${album.trackCount} 首',
                  ].join(' · '),
                  coverUrl: album.coverUrl,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DesktopOnlineTracksPage(
                        kind: DesktopOnlineCollectionKind.album,
                        source: album.source,
                        id: album.id,
                        title: album.name,
                        subtitle: album.artist,
                        coverUrl: album.coverUrl,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CollectionScaffold extends StatelessWidget {
  const _CollectionScaffold({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Padding(
              padding: EdgeInsets.all(theme.spacing.lg),
              child: Row(
                children: <Widget>[
                  M3EIconButton(
                    size: M3EIconButtonSize.sm,
                    icon: const Icon(M3EIcons.arrow_back),
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  SizedBox(width: theme.spacing.md),
                  Text(title, style: theme.typeScale.headlineSmall),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(theme.spacing.lg),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _CollectionEntry {
  const _CollectionEntry({
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String? coverUrl;
  final VoidCallback onTap;
}

class _CollectionGrid extends StatelessWidget {
  const _CollectionGrid({required this.entries});

  final List<_CollectionEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 190,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.76,
      ),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) {
        final entry = entries[index];
        return M3ECard(
          variant: M3ECardVariant.filled,
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(16),
          padding: EdgeInsets.zero,
          onPressed: entry.onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return OnlineCover(
                      url: entry.coverUrl,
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
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.bodyMedium.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (entry.subtitle.isNotEmpty) ...<Widget>[
                        SizedBox(height: 2),
                        Text(
                          entry.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.typeScale.bodySmall.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return Center(
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: theme.typeScale.bodyMedium.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
