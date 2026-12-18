import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_mode.dart';
import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_media.dart';
import 'spotify_collection_page.dart';
import 'spotify_local_home_view.dart';
import 'spotify_new_releases_page.dart';
import 'spotify_subsonic_home_view.dart';
import 'spotify_top_list_page.dart';

const String _neteaseSource = 'netease';
const List<String> _fixedHomeChips = <String>['全部', '为你推荐', '最近播放', '新发行'];

/// Spotify 桌面首页：真实 provider 数据接入。
class SpotifyHomeView extends ConsumerWidget {
  const SpotifyHomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    if (mode == AppMode.local) return const SpotifyLocalHomeView();
    if (mode == AppMode.subsonic) return const SpotifySubsonicHomeView();
    if (mode != AppMode.netease) {
      return const Center(
        child: Text(
          'QQ 音乐桌面端暂缓接入',
          style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 16),
        ),
      );
    }
    return const _NeteaseHome();
  }
}

class _NeteaseHome extends ConsumerStatefulWidget {
  const _NeteaseHome();

  @override
  ConsumerState<_NeteaseHome> createState() => _NeteaseHomeState();
}

class _NeteaseHomeState extends ConsumerState<_NeteaseHome> {
  String _chip = '全部';

  @override
  Widget build(BuildContext context) {
    final styleTags =
        ref.watch(onlineStyleListProvider).value ?? const <OnlineStyleTag>[];
    final chips = <String>[
      ..._fixedHomeChips,
      for (final tag in styleTags)
        if (tag.name.trim().isNotEmpty) tag.name,
    ];
    final styleSelected = !_fixedHomeChips.contains(_chip);
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              itemCount: chips.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (BuildContext context, int index) {
                final label = chips[index];
                return _HomeChip(
                  label: label,
                  selected: label == _chip,
                  onTap: () => setState(() => _chip = label),
                );
              },
            ),
          ),
          Expanded(
            child: styleSelected
                ? _StylePlaceholder(tagName: _chip)
                : _buildBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final padding = const EdgeInsets.fromLTRB(24, 8, 24, 32);
    switch (_chip) {
      case '为你推荐':
        return ListView(
          padding: padding,
          children: _forYouSections(includeNewReleases: true),
        );
      case '最近播放':
        return ListView(padding: padding, children: _recentSections());
      case '新发行':
        return ListView(
          padding: padding,
          children: <Widget>[_NewReleasesShelf(onOpenAll: _openNewReleases)],
        );
      default:
        return ListView(
          padding: padding,
          children: <Widget>[
            _HomeQuickPicks(tracks: _dailyTracks),
            const SizedBox(height: 8),
            ..._forYouSections(includeNewReleases: true),
            ..._extraSections(),
          ],
        );
    }
  }

  List<rust.UiTrack> get _dailyTracks =>
      ref.watch(onlineDailySongsProvider).value ?? const <rust.UiTrack>[];

  List<Widget> _forYouSections({required bool includeNewReleases}) {
    return <Widget>[
      const _RecentMixedShelf(),
      _AsyncShelf<rust_online.UiOnlinePlaylist>(
        title: '为你打造',
        value: ref.watch(onlineRadarPlaylistsProvider),
        itemsBuilder: _playlistItems,
        onRetry: () => ref.invalidate(onlineRadarPlaylistsProvider),
      ),
      _AsyncShelf<rust_online.UiOnlineHomeItem>(
        title: '推荐歌单',
        value: ref.watch(
          onlineHomeRecommendedPlaylistsProvider(_neteaseSource),
        ),
        itemsBuilder: _homeItems,
        onRetry: () =>
            ref.invalidate(onlineHomeFeedProvider((source: _neteaseSource))),
      ),
      _AsyncShelf<rust_online.UiOnlinePlaylist>(
        title: '个性化推荐',
        value: ref.watch(onlineRecommendPlaylistsProvider(_neteaseSource)),
        itemsBuilder: _playlistItems,
        onRetry: () =>
            ref.invalidate(onlineRecommendPlaylistsProvider(_neteaseSource)),
      ),
      const _ArtistNewsShelf(),
      if (includeNewReleases) _NewReleasesShelf(onOpenAll: _openNewReleases),
    ];
  }

  List<Widget> _recentSections() {
    return <Widget>[
      _AsyncShelf<rust.UiTrack>(
        title: '最近播放歌曲',
        value: ref.watch(onlineNeteaseRecentSongsProvider),
        itemsBuilder: (tracks) => _trackItems(tracks, '网易云最近播放', max: 20),
        onRetry: () => ref.invalidate(onlineNeteaseRecentSongsProvider),
      ),
      _AsyncShelf<rust_online.UiOnlinePlaylist>(
        title: '最近播放歌单',
        value: ref.watch(onlineNeteaseRecentPlaylistsProvider),
        itemsBuilder: _playlistItems,
        onRetry: () => ref.invalidate(onlineNeteaseRecentPlaylistsProvider),
      ),
      _AsyncShelf<rust_online.UiOnlineAlbum>(
        title: '最近播放专辑',
        value: ref.watch(onlineNeteaseRecentAlbumsProvider),
        itemsBuilder: _albumItems,
        onRetry: () => ref.invalidate(onlineNeteaseRecentAlbumsProvider),
      ),
      _AsyncShelf<OnlineArtist>(
        title: '最近播放艺术家',
        value: ref.watch(onlineNeteaseRecentArtistsProvider),
        itemsBuilder: _artistItems,
        onRetry: () => ref.invalidate(onlineNeteaseRecentArtistsProvider),
      ),
    ];
  }

  List<Widget> _extraSections() {
    return <Widget>[
      _AsyncShelf<rust.UiTrack>(
        title: '今日推荐',
        value: ref.watch(onlineDailySongsProvider),
        itemsBuilder: (tracks) => _trackItems(tracks, '今日推荐', max: 12),
        onRetry: () => ref.invalidate(onlineDailySongsProvider),
      ),
      _AsyncShelf<rust.UiTrack>(
        title: '私人 FM',
        value: ref.watch(onlinePersonalFmPreviewProvider),
        itemsBuilder: (tracks) => _trackItems(tracks, '私人 FM'),
        onRetry: () => ref.invalidate(onlinePersonalFmPreviewProvider),
      ),
      _AsyncShelf<rust_online.UiOnlineTopList>(
        title: '排行榜',
        value: ref.watch(onlineTopListsProvider(_neteaseSource)),
        itemsBuilder: _topListItems,
        onRetry: () => ref.invalidate(onlineTopListsProvider(_neteaseSource)),
      ),
    ];
  }

  void _openNewReleases() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SpotifyNewReleasesPage()),
    );
  }

  List<SpotifyShelfItem> _playlistItems(
    List<rust_online.UiOnlinePlaylist> playlists,
  ) {
    return playlists
        .map(
          (playlist) => SpotifyShelfItem(
            title: playlist.name,
            subtitle: playlist.creator ?? '播放列表',
            coverUrl: playlist.coverUrl,
            onTap: () => _openPlaylist(playlist),
          ),
        )
        .toList(growable: false);
  }

  List<SpotifyShelfItem> _albumItems(List<rust_online.UiOnlineAlbum> albums) {
    return albums
        .map(
          (album) => SpotifyShelfItem(
            title: album.name,
            subtitle: album.artist ?? '专辑',
            coverUrl: album.coverUrl,
            onTap: () => _openAlbum(album),
          ),
        )
        .toList(growable: false);
  }

  List<SpotifyShelfItem> _trackItems(
    List<rust.UiTrack> tracks,
    String source, {
    int? max,
  }) {
    final count = max == null
        ? tracks.length
        : (tracks.length < max ? tracks.length : max);
    return <SpotifyShelfItem>[
      for (var index = 0; index < count; index++)
        SpotifyShelfItem(
          title: tracks[index].title,
          subtitle: tracks[index].artist,
          coverUrl: tracks[index].coverId,
          onPlay: () => ref
              .read(playerProvider.notifier)
              .load(tracks, index, source: source),
          onTap: () => ref
              .read(playerProvider.notifier)
              .load(tracks, index, source: source),
        ),
    ];
  }

  List<SpotifyShelfItem> _artistItems(List<OnlineArtist> artists) {
    return artists
        .map(
          (artist) => SpotifyShelfItem(
            title: artist.name,
            subtitle: '艺术家',
            coverUrl: artist.coverUrl,
            onTap: () => _showComingSoon('艺人详情页暂未开放'),
          ),
        )
        .toList(growable: false);
  }

  List<SpotifyShelfItem> _homeItems(List<rust_online.UiOnlineHomeItem> items) {
    return items
        .map(
          (item) => SpotifyShelfItem(
            title: item.title,
            subtitle: item.subtitle.trim().isEmpty
                ? item.artists
                : item.subtitle,
            coverUrl: item.coverUrl,
            onTap: () {
              if (item.kind == 'list') {
                _openPlaylistId(
                  id: item.id,
                  title: item.title,
                  subtitle: item.artists,
                  coverUrl: item.coverUrl,
                  source: item.source,
                );
              } else if (item.kind == 'album' || item.kind == 'digitalAlbum') {
                _openAlbumId(
                  id: item.id,
                  title: item.title,
                  subtitle: item.artists,
                  coverUrl: item.coverUrl,
                  source: item.source,
                );
              }
            },
          ),
        )
        .toList(growable: false);
  }

  List<SpotifyShelfItem> _topListItems(
    List<rust_online.UiOnlineTopList> topLists,
  ) {
    return topLists
        .map(
          (topList) => SpotifyShelfItem(
            title: topList.name,
            subtitle: topList.updateFrequency ?? '排行榜',
            coverUrl: topList.coverUrl,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SpotifyTopListPage(topList: topList),
              ),
            ),
          ),
        )
        .toList(growable: false);
  }

  void _showComingSoon(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _openPlaylist(rust_online.UiOnlinePlaylist playlist) {
    _openPlaylistId(
      id: playlist.id,
      title: playlist.name,
      subtitle: playlist.creator,
      coverUrl: playlist.coverUrl,
      source: playlist.source,
    );
  }

  void _openPlaylistId({
    required String id,
    required String title,
    String? subtitle,
    String? coverUrl,
    String source = _neteaseSource,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SpotifyCollectionPage(
          kind: SpotifyCollectionKind.playlist,
          source: source,
          id: id,
          title: title,
          subtitle: subtitle,
          coverUrl: coverUrl,
        ),
      ),
    );
  }

  void _openAlbum(rust_online.UiOnlineAlbum album) {
    _openAlbumId(
      id: album.id,
      title: album.name,
      subtitle: album.artist,
      coverUrl: album.coverUrl,
      source: album.source,
    );
  }

  void _openAlbumId({
    required String id,
    required String title,
    String? subtitle,
    String? coverUrl,
    String source = _neteaseSource,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SpotifyCollectionPage(
          kind: SpotifyCollectionKind.album,
          source: source,
          id: id,
          title: title,
          subtitle: subtitle,
          coverUrl: coverUrl,
        ),
      ),
    );
  }
}

class _HomeChip extends StatelessWidget {
  const _HomeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? SpotifyTokens.textBase : SpotifyTokens.tintedBase,
      borderRadius: BorderRadius.circular(500),
      child: InkWell(
        borderRadius: BorderRadius.circular(500),
        onTap: onTap,
        child: Container(
          height: SpotifyTokens.chipHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? SpotifyTokens.black : SpotifyTokens.textBase,
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeQuickPicks extends ConsumerWidget {
  const _HomeQuickPicks({required this.tracks});

  final List<rust.UiTrack> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tracks.isEmpty) return const SizedBox.shrink();
    final items = tracks.take(6).toList(growable: false);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final columns = constraints.maxWidth >= 900 ? 3 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: 64,
          ),
          itemCount: items.length,
          itemBuilder: (BuildContext context, int index) {
            final track = items[index];
            return SpotifyQuickPick(
              title: track.title,
              coverUrl: track.coverId,
              onTap: () => ref
                  .read(playerProvider.notifier)
                  .load(tracks, index, source: '快捷播放'),
            );
          },
        );
      },
    );
  }
}

class _AsyncShelf<T> extends StatelessWidget {
  const _AsyncShelf({
    required this.title,
    required this.value,
    required this.itemsBuilder,
    this.onRetry,
  });

  final String title;
  final AsyncValue<List<T>> value;
  final List<SpotifyShelfItem> Function(List<T> data) itemsBuilder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => _ShelfMessage(title: title, message: '加载中…'),
      error: (Object error, StackTrace? stack) =>
          _ShelfMessage(title: title, message: '加载失败', onRetry: onRetry),
      data: (List<T> data) {
        final items = itemsBuilder(data);
        if (items.isEmpty) return const SizedBox.shrink();
        return SpotifyShelf(title: title, items: items);
      },
    );
  }
}

class _ShelfMessage extends StatelessWidget {
  const _ShelfMessage({
    required this.title,
    required this.message,
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Text(
                message,
                style: const TextStyle(
                  color: SpotifyTokens.textSubdued,
                  fontSize: 13,
                ),
              ),
              if (onRetry != null) ...<Widget>[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: SpotifyTokens.textBase,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('重试'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentMixedShelf extends ConsumerWidget {
  const _RecentMixedShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(onlineNeteaseRecentSongsProvider);
    final playlists = ref.watch(onlineNeteaseRecentPlaylistsProvider);
    final albums = ref.watch(onlineNeteaseRecentAlbumsProvider);
    final artists = ref.watch(onlineNeteaseRecentArtistsProvider);
    final allLoading =
        songs.isLoading &&
        playlists.isLoading &&
        albums.isLoading &&
        artists.isLoading;
    if (allLoading) {
      return const _ShelfMessage(title: '最近播放', message: '加载中…');
    }
    final items = <SpotifyShelfItem>[
      for (final playlist
          in (playlists.value ?? const <rust_online.UiOnlinePlaylist>[]).take(
            6,
          ))
        SpotifyShelfItem(
          title: playlist.name,
          subtitle: '歌单 · ${playlist.creator ?? '播放列表'}',
          coverUrl: playlist.coverUrl,
          onTap: () => _openPlaylist(context, playlist),
        ),
      for (final album
          in (albums.value ?? const <rust_online.UiOnlineAlbum>[]).take(6))
        SpotifyShelfItem(
          title: album.name,
          subtitle: '专辑 · ${album.artist ?? '专辑'}',
          coverUrl: album.coverUrl,
          onTap: () => _openAlbum(context, album),
        ),
      for (final artist in (artists.value ?? const <OnlineArtist>[]).take(6))
        SpotifyShelfItem(
          title: artist.name,
          subtitle: '艺术家',
          coverUrl: artist.coverUrl,
          onTap: () => _showArtistPlaceholder(context),
        ),
      for (
        var index = 0;
        index < (songs.value ?? const <rust.UiTrack>[]).length && index < 6;
        index++
      )
        SpotifyShelfItem(
          title: songs.value![index].title,
          subtitle: '歌曲 · ${songs.value![index].artist}',
          coverUrl: songs.value![index].coverId,
          onTap: () => ref
              .read(playerProvider.notifier)
              .load(songs.value!, index, source: '网易云最近播放'),
          onPlay: () => ref
              .read(playerProvider.notifier)
              .load(songs.value!, index, source: '网易云最近播放'),
        ),
    ];
    if (items.isEmpty) {
      final hasError =
          songs.hasError ||
          playlists.hasError ||
          albums.hasError ||
          artists.hasError;
      if (hasError) {
        return _ShelfMessage(
          title: '最近播放',
          message: '加载失败',
          onRetry: () {
            ref.invalidate(onlineNeteaseRecentSongsProvider);
            ref.invalidate(onlineNeteaseRecentPlaylistsProvider);
            ref.invalidate(onlineNeteaseRecentAlbumsProvider);
            ref.invalidate(onlineNeteaseRecentArtistsProvider);
          },
        );
      }
      return const SizedBox.shrink();
    }
    return SpotifyShelf(title: '最近播放', items: items);
  }

  void _openPlaylist(
    BuildContext context,
    rust_online.UiOnlinePlaylist playlist,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SpotifyCollectionPage(
          kind: SpotifyCollectionKind.playlist,
          source: playlist.source,
          id: playlist.id,
          title: playlist.name,
          subtitle: playlist.creator,
          coverUrl: playlist.coverUrl,
        ),
      ),
    );
  }

  void _openAlbum(BuildContext context, rust_online.UiOnlineAlbum album) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SpotifyCollectionPage(
          kind: SpotifyCollectionKind.album,
          source: album.source,
          id: album.id,
          title: album.name,
          subtitle: album.artist,
          coverUrl: album.coverUrl,
        ),
      ),
    );
  }

  void _showArtistPlaceholder(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('艺人详情页暂未开放'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
  }
}

class _ArtistNewsShelf extends StatelessWidget {
  const _ArtistNewsShelf();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('艺人新动向', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text(
            '接口接入后展示艺人动态',
            style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _NewReleasesShelf extends ConsumerWidget {
  const _NewReleasesShelf({required this.onOpenAll});

  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(onlineAlbumNewestProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        albums.when(
          loading: () => const _ShelfMessage(title: '新发行', message: '加载中…'),
          error: (Object error, StackTrace? stack) => _ShelfMessage(
            title: '新发行',
            message: '加载失败',
            onRetry: () => ref.invalidate(onlineAlbumNewestProvider),
          ),
          data: (List<rust_online.UiOnlineAlbum> items) {
            if (items.isEmpty) return const SizedBox.shrink();
            return SpotifyShelf(
              title: '新发行',
              items: items
                  .map(
                    (album) => SpotifyShelfItem(
                      title: album.name,
                      subtitle: album.artist ?? '专辑',
                      coverUrl: album.coverUrl,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SpotifyCollectionPage(
                            kind: SpotifyCollectionKind.album,
                            source: album.source,
                            id: album.id,
                            title: album.name,
                            subtitle: album.artist,
                            coverUrl: album.coverUrl,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(growable: false),
            );
          },
        ),
        TextButton(
          onPressed: onOpenAll,
          style: TextButton.styleFrom(
            foregroundColor: SpotifyTokens.textBase,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('查看全部新碟'),
        ),
      ],
    );
  }
}

class _StylePlaceholder extends StatelessWidget {
  const _StylePlaceholder({required this.tagName});

  final String tagName;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.explore_outlined,
            color: SpotifyTokens.textSubdued,
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(tagName, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Text(
            '曲风详情页暂未开放',
            style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
