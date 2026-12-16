import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../src/rust/api/simple.dart' as rust;
import '../../../../../features/player/cover_provider.dart';
import '../../../../../features/player/player_provider.dart';
import '../../../../../features/library/music_library_provider.dart';
import '../../mobile_navigation.dart';
import '../../routes.dart';
import '../albums/local_album_detail_page.dart';
import 'artist_detail_scaffold.dart';
import 'artist_subpages.dart';

/// 本地艺术家详情页。
class LocalArtistDetailPage extends ConsumerStatefulWidget {
  const LocalArtistDetailPage({super.key, required this.artist});

  final rust.UiArtist artist;

  @override
  ConsumerState<LocalArtistDetailPage> createState() =>
      _LocalArtistDetailPageState();
}

class _LocalArtistDetailPageState extends ConsumerState<LocalArtistDetailPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(musicLibraryProvider).value;
    final allTracks = state?.tracks ?? const <rust.UiTrack>[];
    final tracks = allTracks
        .where(
          (track) =>
              track.artistId == widget.artist.id ||
              track.artist == widget.artist.name ||
              track.albumArtist == widget.artist.name,
        )
        .toList(growable: false);
    final albumIds = tracks.map((track) => track.albumId).toSet();
    final albums = (state?.albums ?? const <rust.UiAlbum>[])
        .where(
          (album) =>
              album.artist == widget.artist.name || albumIds.contains(album.id),
        )
        .toList(growable: false);
    final tracksById = <String, rust.UiTrack>{
      for (final track in allTracks) track.id: track,
    };
    final coverTrack = tracksById[widget.artist.coverTrackId];
    final coverBytes = coverTrack == null
        ? null
        : ref.watch(trackCoverProvider(coverTrack)).value;

    void openAlbum(rust.UiAlbum album) {
      pushMobileRootPage(
        context,
        LocalAlbumDetailPage(album: album),
        name: MobileRoutes.albumDetail,
      );
    }

    void playTrack(int index) {
      if (tracks.isEmpty) return;
      ref
          .read(playerProvider.notifier)
          .load(tracks, index, source: widget.artist.name);
    }

    final albumEntries = <ArtistAlbumEntry>[
      for (final album in albums)
        ArtistAlbumEntry(
          title: album.title,
          meta: <String>[
            if (album.year != null) '${album.year}',
            l10n.librarySongsCount(album.trackCount),
          ].join(' · '),
          cover: _LocalAlbumCover(track: tracksById[album.coverTrackId]),
          onTap: () => openAlbum(album),
        ),
    ];

    return ArtistDetailScaffold(
      title: widget.artist.name,
      coverBytes: coverBytes,
      stats: <ArtistStat>[
        ArtistStat(
          icon: M3EIcons.music_note,
          label: l10n.librarySongsCount(tracks.length),
        ),
        ArtistStat(
          icon: M3EIcons.album,
          label: l10n.totalAlbums('${albums.length}'),
        ),
      ],
      topTracks: tracks,
      onPlayTopTrack: playTrack,
      onViewAllSongs: () => pushMobileRootPage(
        context,
        ArtistAllSongsPage(
          artistName: widget.artist.name,
          tracks: tracks,
          onPlay: playTrack,
          onRefresh: () => ref.read(musicLibraryProvider.notifier).rescan(),
        ),
        name: MobileRoutes.libraryArtists,
      ),
      onViewAllAlbums: () => pushMobileRootPage(
        context,
        ArtistAllAlbumsPage(
          artistName: widget.artist.name,
          albums: albumEntries,
          onRefresh: () => ref.read(musicLibraryProvider.notifier).rescan(),
        ),
        name: MobileRoutes.libraryArtists,
      ),
      albums: albumEntries,
      onRefresh: () => ref.read(musicLibraryProvider.notifier).rescan(),
    );
  }
}

class _LocalAlbumCover extends ConsumerWidget {
  const _LocalAlbumCover({required this.track});

  final rust.UiTrack? track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final track = this.track;
    final bytes = track == null
        ? null
        : ref.watch(trackCoverProvider(track)).value;
    final hasArt = bytes != null && bytes.isNotEmpty;
    if (hasArt) {
      return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
    }
    return ColoredBox(
      color: scheme.secondaryContainer,
      child: Center(
        child: Icon(
          M3EIcons.album,
          size: 28,
          color: scheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
