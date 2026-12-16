import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_mode.dart';
import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';
import 'spotify_collection_page.dart';
import 'spotify_local_home_view.dart';
import 'spotify_subsonic_home_view.dart';
import 'spotify_top_list_page.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_media.dart';

/// Spotify 桌面首页：真实 provider 数据接入。
class SpotifyHomeView extends ConsumerWidget {
  const SpotifyHomeView({super.key});

  static const String _source = 'netease';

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

    final daily = ref.watch(onlineDailySongsProvider);
    final fm = ref.watch(onlinePersonalFmPreviewProvider);
    final radar = ref.watch(onlineRadarPlaylistsProvider);
    final personalized = ref.watch(onlineRecommendPlaylistsProvider(_source));
    final topLists = ref.watch(onlineTopListsProvider(_source));
    final feed = ref.watch(onlineHomeFeedProvider((source: _source)));
    final recommended = _recommendedBlock(feed.value?.blocks);
    final dailyTracks = daily.value ?? const <rust.UiTrack>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      children: <Widget>[
        _QuickPicks(tracks: dailyTracks),
        if (dailyTracks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 28),
          SpotifyShelf(
            title: '今日推荐',
            items: <SpotifyShelfItem>[
              for (
                var index = 0;
                index < dailyTracks.length && index < 12;
                index++
              )
                _trackItem(ref, dailyTracks, index, '今日推荐'),
            ],
          ),
        ],
        if (recommended != null && recommended.items.isNotEmpty)
          SpotifyShelf(
            title: '推荐歌单',
            items: recommended.items
                .where((item) => item.kind != 'song')
                .map((item) => _homeItem(context, item))
                .toList(growable: false),
          ),
        if (fm.value?.isNotEmpty == true)
          SpotifyShelf(
            title: '私人 FM',
            items: <SpotifyShelfItem>[
              for (var index = 0; index < fm.value!.length; index++)
                _trackItem(ref, fm.value!, index, '私人 FM'),
            ],
          ),
        if (radar.value?.isNotEmpty == true)
          SpotifyShelf(
            title: '雷达歌单',
            items: radar.value!
                .map((playlist) => _playlistItem(context, playlist))
                .toList(growable: false),
          ),
        if (personalized.value?.isNotEmpty == true)
          SpotifyShelf(
            title: '个性化推荐',
            items: personalized.value!
                .map((playlist) => _playlistItem(context, playlist))
                .toList(growable: false),
          ),
        if (topLists.value?.isNotEmpty == true)
          SpotifyShelf(
            title: '排行榜',
            items: topLists.value!
                .map((topList) => _topListItem(context, topList))
                .toList(growable: false),
          ),
      ],
    );
  }

  static rust_online.UiOnlineHomeBlock? _recommendedBlock(
    List<rust_online.UiOnlineHomeBlock>? blocks,
  ) {
    if (blocks == null) return null;
    for (final block in blocks) {
      if ((block.code == 'HOMEPAGE_BLOCK_PLAYLIST_RCMD' ||
              block.title.contains('推荐歌单')) &&
          block.items.isNotEmpty) {
        return block;
      }
    }
    return null;
  }

  static SpotifyShelfItem _trackItem(
    WidgetRef ref,
    List<rust.UiTrack> tracks,
    int index,
    String source,
  ) {
    final track = tracks[index];
    return SpotifyShelfItem(
      title: track.title,
      subtitle: track.artist,
      coverUrl: track.coverId,
      onTap: () =>
          ref.read(playerProvider.notifier).load(tracks, index, source: source),
    );
  }

  static SpotifyShelfItem _playlistItem(
    BuildContext context,
    rust_online.UiOnlinePlaylist playlist,
  ) {
    return SpotifyShelfItem(
      title: playlist.name,
      subtitle: playlist.creator ?? '播放列表',
      coverUrl: playlist.coverUrl,
      onTap: () => Navigator.of(context).push(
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
      ),
    );
  }

  static SpotifyShelfItem _homeItem(
    BuildContext context,
    rust_online.UiOnlineHomeItem item,
  ) {
    final kind = switch (item.kind) {
      'list' => SpotifyCollectionKind.playlist,
      'album' || 'digitalAlbum' => SpotifyCollectionKind.album,
      _ => null,
    };
    return SpotifyShelfItem(
      title: item.title,
      subtitle: item.subtitle.trim().isEmpty ? item.artists : item.subtitle,
      coverUrl: item.coverUrl,
      onTap: kind == null
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SpotifyCollectionPage(
                  kind: kind,
                  source: item.source,
                  id: item.id,
                  title: item.title,
                  subtitle: item.artists,
                  coverUrl: item.coverUrl,
                ),
              ),
            ),
    );
  }

  static SpotifyShelfItem _topListItem(
    BuildContext context,
    rust_online.UiOnlineTopList topList,
  ) {
    return SpotifyShelfItem(
      title: topList.name,
      subtitle: topList.updateFrequency ?? '排行榜',
      coverUrl: topList.coverUrl,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SpotifyTopListPage(topList: topList),
        ),
      ),
    );
  }
}

class _QuickPicks extends ConsumerWidget {
  const _QuickPicks({required this.tracks});

  final List<rust.UiTrack> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    if (tracks.isEmpty) {
      return Text('晚上好', style: theme.textTheme.headlineLarge);
    }
    final items = tracks.take(6).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('晚上好', style: theme.textTheme.headlineLarge),
        const SizedBox(height: 16),
        LayoutBuilder(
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
                      .load(items, index, source: '快捷播放'),
                );
              },
            );
          },
        ),
      ],
    );
  }
}
