import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../widgets/online_cover.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';
import 'desktop_online_tracks_page.dart';

/// 网易云桌面最近播放。
class DesktopNeteaseRecentPage extends ConsumerWidget {
  const DesktopNeteaseRecentPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final songs = ref.watch(onlineNeteaseRecentSongsProvider);
    final playlists = ref.watch(onlineNeteaseRecentPlaylistsProvider);
    final albums = ref.watch(onlineNeteaseRecentAlbumsProvider);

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
            Text(
              '最近播放',
              style: theme.typeScale.headlineMedium.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: theme.spacing.xl),
            _SectionTitle(title: '最近歌曲'),
            SizedBox(height: theme.spacing.sm),
            songs.when(
              loading: () => const _Loading(),
              error: (Object error, StackTrace? stack) =>
                  _Message(message: '加载失败：$error'),
              data: (List<rust.UiTrack> tracks) {
                if (tracks.isEmpty) return const _Message(message: '暂无最近播放');
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tracks.length > 30 ? 30 : tracks.length,
                  itemBuilder: (BuildContext context, int index) {
                    final track = tracks[index];
                    return M3EListItem(
                      onTap: () => ref
                          .read(playerProvider.notifier)
                          .load(tracks, index, source: '最近播放'),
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
            _SectionTitle(title: '最近歌单'),
            SizedBox(height: theme.spacing.sm),
            playlists.when(
              loading: () => const _Loading(),
              error: (Object error, StackTrace? stack) =>
                  _Message(message: '加载失败：$error'),
              data: (List<rust_online.UiOnlinePlaylist> items) {
                if (items.isEmpty) return const _Message(message: '暂无最近歌单');
                return _PlaylistRows(playlists: items);
              },
            ),
            SizedBox(height: theme.spacing.xl),
            _SectionTitle(title: '最近专辑'),
            SizedBox(height: theme.spacing.sm),
            albums.when(
              loading: () => const _Loading(),
              error: (Object error, StackTrace? stack) =>
                  _Message(message: '加载失败：$error'),
              data: (List<rust_online.UiOnlineAlbum> items) {
                if (items.isEmpty) return const _Message(message: '暂无最近专辑');
                return _AlbumRows(albums: items);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistRows extends StatelessWidget {
  const _PlaylistRows({required this.playlists});

  final List<rust_online.UiOnlinePlaylist> playlists;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: playlists.length > 20 ? 20 : playlists.length,
      itemBuilder: (BuildContext context, int index) {
        final playlist = playlists[index];
        return M3EListItem(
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
          leading: OnlineCover(url: playlist.coverUrl, size: 52),
          headline: playlist.name,
          supportingText: _playlistMeta(playlist),
        );
      },
    );
  }
}

class _AlbumRows extends StatelessWidget {
  const _AlbumRows({required this.albums});

  final List<rust_online.UiOnlineAlbum> albums;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: albums.length > 20 ? 20 : albums.length,
      itemBuilder: (BuildContext context, int index) {
        final album = albums[index];
        return M3EListItem(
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
          leading: OnlineCover(url: album.coverUrl, size: 52),
          headline: album.name,
          supportingText: album.artist ?? '',
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return Text(
      title,
      style: theme.typeScale.titleLarge.copyWith(fontWeight: FontWeight.w700),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 80,
      child: Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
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

String _playlistMeta(rust_online.UiOnlinePlaylist playlist) {
  final parts = <String>[
    if (playlist.trackCount > 0) '${playlist.trackCount} 首',
    if (playlist.creator?.trim().isNotEmpty ?? false) playlist.creator!.trim(),
  ];
  return parts.join(' · ');
}
