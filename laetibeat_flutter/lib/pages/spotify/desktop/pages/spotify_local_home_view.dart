import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/player_provider.dart';
import '../../../../features/library/music_library_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_cover.dart';
import '../widgets/spotify_media.dart';

class SpotifyLocalHomeView extends ConsumerWidget {
  const SpotifyLocalHomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(musicLibraryProvider).value;
    final tracks = library?.tracks ?? const <rust.UiTrack>[];
    if (tracks.isEmpty) {
      return const Center(
        child: Text(
          '本地音乐库还没有歌曲\n请在设置中选择音乐目录并扫描',
          textAlign: TextAlign.center,
          style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 16),
        ),
      );
    }

    final recent = List<rust.UiTrack>.of(tracks)
      ..sort(
        (a, b) =>
            (b.modifiedMs?.toInt() ?? 0).compareTo(a.modifiedMs?.toInt() ?? 0),
      );

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      children: <Widget>[
        Text('本地音乐', style: Theme.of(context).textTheme.headlineLarge),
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
              itemCount: tracks.length > 6 ? 6 : tracks.length,
              itemBuilder: (BuildContext context, int index) {
                final track = tracks[index];
                return SpotifyQuickPick(
                  title: track.title,
                  coverBuilder: (size) => SpotifyCover(
                    track: track,
                    size: size,
                    borderRadius: SpotifyTokens.radiusBaseAll,
                  ),
                  onTap: () => ref
                      .read(playerProvider.notifier)
                      .load(tracks, index, source: '本地音乐'),
                );
              },
            );
          },
        ),
        const SizedBox(height: 28),
        SpotifyShelf(
          title: '最近添加',
          items: <SpotifyShelfItem>[
            for (var index = 0; index < recent.length && index < 12; index++)
              SpotifyShelfItem(
                title: recent[index].title,
                subtitle: recent[index].artist,
                coverBuilder: (size) =>
                    SpotifyCover(track: recent[index], size: size),
                onTap: () => ref
                    .read(playerProvider.notifier)
                    .load(recent, index, source: '本地音乐'),
              ),
          ],
        ),
        if (library != null && library.albums.isNotEmpty)
          SpotifyShelf(
            title: '专辑',
            items: library.albums
                .map((album) {
                  final coverTrack = tracks
                      .where((track) => track.id == album.coverTrackId)
                      .firstOrNull;
                  return SpotifyShelfItem(
                    title: album.title,
                    subtitle: album.artist,
                    coverBuilder: coverTrack == null
                        ? null
                        : (size) => SpotifyCover(track: coverTrack, size: size),
                  );
                })
                .toList(growable: false),
          ),
        if (library != null && library.artists.isNotEmpty)
          SpotifyShelf(
            title: '艺术家',
            items: library.artists
                .map((artist) {
                  final coverTrack = tracks
                      .where((track) => track.id == artist.coverTrackId)
                      .firstOrNull;
                  return SpotifyShelfItem(
                    title: artist.name,
                    subtitle: '${artist.trackCount} 首歌曲',
                    coverBuilder: coverTrack == null
                        ? null
                        : (size) => SpotifyCover(track: coverTrack, size: size),
                  );
                })
                .toList(growable: false),
          ),
      ],
    );
  }
}
