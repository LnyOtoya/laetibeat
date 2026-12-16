import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../features/player/player_provider.dart';
import '../../../../features/library/remote_browser_provider.dart';
import '../../../../features/library/subsonic_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_cover.dart';
import '../widgets/spotify_media.dart';

class SpotifySubsonicHomeView extends ConsumerWidget {
  const SpotifySubsonicHomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servers = ref.watch(subsonicServersProvider).value ?? const [];
    if (servers.isEmpty) {
      return const Center(
        child: Text(
          '还没有配置 Subsonic / Navidrome\n请先在设置中连接服务器',
          textAlign: TextAlign.center,
          style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 16),
        ),
      );
    }
    final server = servers.first;
    final remoteTracks =
        ref.watch(remoteAllTracksProvider(server.id)).value ?? const [];
    final remoteAlbums =
        ref.watch(remoteAllAlbumsProvider(server.id)).value ?? const [];
    final remoteArtists =
        ref.watch(remoteArtistsProvider(server.id)).value ?? const [];
    final tracks = remoteTracks
        .map((track) => remoteTrackToUiTrack(track, server.id))
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      children: <Widget>[
        Text(server.name, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 16),
        if (tracks.isNotEmpty)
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
                itemCount: tracks.length > 6 ? 6 : tracks.length,
                itemBuilder: (BuildContext context, int index) {
                  return SpotifyQuickPick(
                    title: tracks[index].title,
                    coverBuilder: (size) => SpotifyCover(
                      track: tracks[index],
                      size: size,
                      borderRadius: SpotifyTokens.radiusBaseAll,
                    ),
                    onTap: () => ref
                        .read(playerProvider.notifier)
                        .load(tracks, index, source: server.name),
                  );
                },
              );
            },
          ),
        const SizedBox(height: 28),
        if (tracks.isNotEmpty)
          SpotifyShelf(
            title: '全部歌曲',
            items: <SpotifyShelfItem>[
              for (var index = 0; index < tracks.length && index < 12; index++)
                SpotifyShelfItem(
                  title: tracks[index].title,
                  subtitle: tracks[index].artist,
                  coverBuilder: (size) =>
                      SpotifyCover(track: tracks[index], size: size),
                  onTap: () => ref
                      .read(playerProvider.notifier)
                      .load(tracks, index, source: server.name),
                ),
            ],
          ),
        if (remoteAlbums.isNotEmpty)
          SpotifyShelf(
            title: '专辑',
            items: remoteAlbums
                .map(
                  (album) => SpotifyShelfItem(
                    title: album.title,
                    subtitle: album.artist,
                    coverBuilder: (size) => SpotifyCover(
                      remoteSourceId: server.id,
                      remoteCoverId: album.coverId,
                      size: size,
                    ),
                  ),
                )
                .toList(growable: false),
          ),
        if (remoteArtists.isNotEmpty)
          SpotifyShelf(
            title: '艺术家',
            items: remoteArtists
                .map(
                  (artist) => SpotifyShelfItem(
                    title: artist.name,
                    subtitle: artist.albumCount == null
                        ? '艺术家'
                        : '${artist.albumCount} 张专辑',
                    coverBuilder: (size) => SpotifyCover(
                      remoteSourceId: server.id,
                      remoteCoverId: artist.coverId,
                      size: size,
                    ),
                  ),
                )
                .toList(growable: false),
          ),
      ],
    );
  }
}
