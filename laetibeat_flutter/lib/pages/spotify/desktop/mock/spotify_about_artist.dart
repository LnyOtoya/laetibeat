import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../features/online/online_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import 'mock_data.dart';
import 'mock_real_adapter.dart';
import 'mock_widgets.dart';

class SpotifyAboutArtistCard extends ConsumerWidget {
  const SpotifyAboutArtistCard({
    super.key,
    required this.track,
    required this.onOpen,
  });

  final MockTrack track;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final realTrack = track.realTrack;
    if (realTrack == null) {
      return _buildCard(
        imageUrl: track.coverUrl,
        fallbackColor: track.color,
        name: track.artist,
        description: '这位艺术家的简介会显示在这里。Spotify 的 About the artist 卡片由照片、名字和简介组成。',
        onOpen: onOpen,
      );
    }

    var artistId = realTrack.artistId.trim();
    if (artistId.isEmpty && track.artist.trim().isNotEmpty) {
      final search = ref.watch(
        onlineArtistSearchProvider((
          source: realTrack.source,
          query: track.artist.trim(),
          limit: 1,
          offset: 0,
        )),
      );
      if (search.isLoading) {
        return _buildCard(
          imageUrl: track.coverUrl,
          fallbackColor: track.color,
          name: track.artist,
          description: '正在加载艺术家信息…',
          onOpen: onOpen,
        );
      }
      artistId = search.value?.firstOrNull?.id ?? '';
    }
    if (artistId.isEmpty) {
      return _buildCard(
        imageUrl: track.coverUrl,
        fallbackColor: track.color,
        name: track.artist,
        description: '暂无艺术家简介',
        onOpen: onOpen,
      );
    }

    final detailAsync = ref.watch(onlineArtistDetailProvider(artistId));
    return detailAsync.when(
      loading: () => _buildCard(
        imageUrl: track.coverUrl,
        fallbackColor: track.color,
        name: track.artist,
        description: '正在加载艺术家信息…',
        onOpen: onOpen,
      ),
      error: (Object error, StackTrace? stack) => _buildCard(
        imageUrl: track.coverUrl,
        fallbackColor: track.color,
        name: track.artist,
        description: '艺术家信息加载失败',
        onOpen: onOpen,
      ),
      data: (detail) {
        final imageUrl = (detail.coverUrl?.trim().isNotEmpty ?? false)
            ? detail.coverUrl
            : (detail.avatarUrl?.trim().isNotEmpty ?? false)
            ? detail.avatarUrl
            : track.coverUrl;
        final descParts = <String>[
          if (detail.aliases.isNotEmpty) detail.aliases.join(' / '),
          if (detail.identifyDesc.trim().isNotEmpty) detail.identifyDesc.trim(),
          if (detail.briefDesc.trim().isNotEmpty) detail.briefDesc.trim(),
        ];
        final stats = <String>[
          if (detail.trackCount > 0) '${detail.trackCount} 首歌曲',
          if (detail.albumCount > 0) '${detail.albumCount} 张专辑',
        ];
        return _buildCard(
          imageUrl: imageUrl,
          fallbackColor: mockColorForId(artistId),
          name: detail.name.trim().isEmpty ? track.artist : detail.name,
          description: descParts.isEmpty ? '暂无艺术家简介' : descParts.join('\n'),
          stats: stats.join(' · '),
          onOpen: onOpen,
        );
      },
    );
  }

  Widget _buildCard({
    required String? imageUrl,
    required Color fallbackColor,
    required String name,
    required String description,
    required VoidCallback onOpen,
    String stats = '',
  }) {
    return Container(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundElevatedBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  MockArtwork(
                    color: fallbackColor,
                    icon: Icons.person,
                    size: 300,
                    coverUrl: imageUrl,
                    radius: BorderRadius.zero,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment(0, .1),
                        colors: <Color>[Color(0x99000000), Colors.transparent],
                      ),
                    ),
                  ),
                  const Positioned(
                    left: 16,
                    top: 16,
                    child: Text(
                      '关于艺术家',
                      style: TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (stats.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      stats,
                      style: const TextStyle(
                        color: SpotifyTokens.textSubdued,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    description,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SpotifyTokens.textSubdued,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
