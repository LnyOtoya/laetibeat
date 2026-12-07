import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../src/rust/api/online.dart' as rust_online;
import '../../../src/rust/api/simple.dart' as rust;
import '../../../widgets/player/player_provider.dart';
import '../../../widgets/settings/online_provider.dart';
import '../spotify_tokens.dart';
import '../widgets/spotify_media.dart';

/// Spotify 桌面首页：真实 provider 数据接入。
class SpotifyHomeView extends ConsumerWidget {
  const SpotifyHomeView({super.key});

  static const String _source = 'netease';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            items: radar.value!.map(_playlistItem).toList(growable: false),
          ),
        if (personalized.value?.isNotEmpty == true)
          SpotifyShelf(
            title: '个性化推荐',
            items: personalized.value!
                .map(_playlistItem)
                .toList(growable: false),
          ),
        if (topLists.value?.isNotEmpty == true)
          SpotifyShelf(
            title: '排行榜',
            items: topLists.value!.map(_topListItem).toList(growable: false),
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

  static SpotifyShelfItem _playlistItem(rust_online.UiOnlinePlaylist playlist) {
    return SpotifyShelfItem(
      title: playlist.name,
      subtitle: playlist.creator ?? '播放列表',
      coverUrl: playlist.coverUrl,
    );
  }

  static SpotifyShelfItem _homeItem(
    BuildContext context,
    rust_online.UiOnlineHomeItem item,
  ) {
    return SpotifyShelfItem(
      title: item.title,
      subtitle: item.subtitle.trim().isEmpty ? item.artists : item.subtitle,
      coverUrl: item.coverUrl,
      onTap: () => _showPending(context),
    );
  }

  static SpotifyShelfItem _topListItem(rust_online.UiOnlineTopList topList) {
    return SpotifyShelfItem(
      title: topList.name,
      subtitle: topList.updateFrequency ?? '排行榜',
      coverUrl: topList.coverUrl,
    );
  }

  static void _showPending(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('详情页将在下一阶段接入'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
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
