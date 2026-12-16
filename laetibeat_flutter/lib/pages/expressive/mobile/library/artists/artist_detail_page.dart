import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../src/rust/api/subsonic.dart' as rust_subsonic;
import '../../../../../features/player/cover_provider.dart';
import '../../../../../features/player/player_provider.dart';
import '../../../../../features/library/remote_browser_provider.dart';
import '../../mobile_navigation.dart';
import '../../routes.dart';
import '../albums/album_detail_page.dart';
import 'artist_detail_scaffold.dart';
import 'artist_subpages.dart';

/// 艺术家详情页（OpenSubsonic）。
class ArtistDetailPage extends ConsumerStatefulWidget {
  const ArtistDetailPage({
    super.key,
    required this.sourceId,
    required this.artist,
  });

  final String sourceId;
  final rust_subsonic.UiRemoteArtist artist;

  @override
  ConsumerState<ArtistDetailPage> createState() => _ArtistDetailPageState();
}

class _ArtistDetailPageState extends ConsumerState<ArtistDetailPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final coverBytes = ref
        .watch(
          remoteCoverProvider((
            sourceId: widget.sourceId,
            coverId: widget.artist.coverId,
          )),
        )
        .value;
    final albumsAsync = ref.watch(
      remoteAlbumsProvider((
        sourceId: widget.sourceId,
        artistId: widget.artist.id,
      )),
    );
    final biographyAsync = ref.watch(
      remoteArtistBiographyProvider((
        sourceId: widget.sourceId,
        artistId: widget.artist.id,
      )),
    );
    final remoteTracks =
        ref.watch(remoteAllTracksProvider(widget.sourceId)).value ??
        const <rust_subsonic.UiRemoteTrack>[];
    final tracks = remoteTracks
        .where(
          (track) =>
              track.artistId == widget.artist.id ||
              track.artist == widget.artist.name,
        )
        .map((track) => remoteTrackToUiTrack(track, widget.sourceId))
        .toList(growable: false);
    final albums = albumsAsync.value ?? const <rust_subsonic.UiRemoteAlbum>[];
    final albumCount = albums.isNotEmpty
        ? albums.length
        : widget.artist.albumCount?.toInt() ?? 0;

    void openAlbum(rust_subsonic.UiRemoteAlbum album) {
      pushMobileRootPage(
        context,
        AlbumDetailPage(sourceId: widget.sourceId, album: album),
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
            _formatApproxDuration(album.durationSeconds?.toInt(), l10n),
          ].join(' · '),
          cover: _RemoteAlbumCover(
            sourceId: widget.sourceId,
            coverId: album.coverId,
          ),
          onTap: () => openAlbum(album),
        ),
    ];

    return ArtistDetailScaffold(
      title: widget.artist.name,
      coverBytes: coverBytes,
      stats: <ArtistStat>[
        ArtistStat(
          icon: M3EIcons.album,
          label: l10n.totalAlbums('$albumCount'),
        ),
        ArtistStat(
          icon: M3EIcons.music_note,
          label: l10n.librarySongsCount(tracks.length),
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
          onRefresh: () async {
            ref.invalidate(remoteAllTracksProvider(widget.sourceId));
            await ref.read(remoteAllTracksProvider(widget.sourceId).future);
          },
        ),
        name: MobileRoutes.libraryArtists,
      ),
      onViewAllAlbums: () => pushMobileRootPage(
        context,
        ArtistAllAlbumsPage(
          artistName: widget.artist.name,
          albums: albumEntries,
          onRefresh: () async {
            ref.invalidate(
              remoteAlbumsProvider((
                sourceId: widget.sourceId,
                artistId: widget.artist.id,
              )),
            );
            await ref.read(
              remoteAlbumsProvider((
                sourceId: widget.sourceId,
                artistId: widget.artist.id,
              )).future,
            );
          },
        ),
        name: MobileRoutes.libraryArtists,
      ),
      albums: albumEntries,
      biography: biographyAsync,
      onRefresh: () async {
        ref.invalidate(
          remoteAlbumsProvider((
            sourceId: widget.sourceId,
            artistId: widget.artist.id,
          )),
        );
        await ref.read(
          remoteAlbumsProvider((
            sourceId: widget.sourceId,
            artistId: widget.artist.id,
          )).future,
        );
      },
    );
  }
}

class _RemoteAlbumCover extends ConsumerWidget {
  const _RemoteAlbumCover({required this.sourceId, required this.coverId});

  final String sourceId;
  final String? coverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final id = coverId;
    final bytes = id == null || id.isEmpty
        ? null
        : ref
              .watch(remoteCoverProvider((sourceId: sourceId, coverId: id)))
              .value;
    final hasArt = bytes != null && bytes.isNotEmpty;
    if (hasArt) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        cacheWidth: 512,
      );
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

String _formatApproxDuration(int? seconds, AppLocalizations l10n) {
  if (seconds == null || seconds <= 0) return l10n.durationUnknown;
  final minutes = (seconds / 60).round();
  if (minutes <= 0) return l10n.lessThanMinute;
  return l10n.approxMinutes(minutes);
}
