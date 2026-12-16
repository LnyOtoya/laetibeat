import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/player/cover_provider.dart';
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/features/library/favorites_provider.dart';
import 'package:laetibeat/features/library/music_library_provider.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../l10n/generated/app_localizations.dart';
import 'album_detail_scaffold.dart';

/// 本地专辑详情页。
class LocalAlbumDetailPage extends ConsumerWidget {
  const LocalAlbumDetailPage({super.key, required this.album});

  final rust.UiAlbum album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(musicLibraryProvider).value;
    final tracksById = <String, rust.UiTrack>{
      for (final track in state?.tracks ?? const <rust.UiTrack>[])
        track.id: track,
    };
    final tracks = <rust.UiTrack>[
      for (final id in album.trackIds)
        if (tracksById[id] != null) tracksById[id]!,
    ];
    if (tracks.isEmpty) {
      tracks.addAll(
        (state?.tracks ?? const <rust.UiTrack>[]).where(
          (track) => track.albumId == album.id,
        ),
      );
    }
    final coverTrack =
        tracksById[album.coverTrackId] ??
        (tracks.isEmpty ? null : tracks.first);
    final coverBytes = coverTrack == null
        ? null
        : ref.watch(trackCoverProvider(coverTrack)).value;
    final totalSeconds = tracks.fold<int>(
      0,
      (sum, track) => sum + track.durationSeconds.toInt(),
    );
    final favoriteKey = 'local:${album.id}';
    final isFavorite = ref.watch(
      favoriteAlbumsProvider.select((ids) => ids.contains(favoriteKey)),
    );
    final isCurrentAlbum = ref.watch(
      playerProvider.select((PlayerState player) {
        final current = player.current;
        return current != null &&
            current.source == 'local' &&
            current.albumId == album.id;
      }),
    );
    final isAlbumPlaying = ref.watch(
      playerProvider.select((PlayerState player) {
        if (!player.isPlaying) return false;
        final current = player.current;
        return current != null &&
            current.source == 'local' &&
            current.albumId == album.id;
      }),
    );

    void play(int index) {
      if (tracks.isEmpty) return;
      ref
          .read(playerProvider.notifier)
          .load(tracks, index, source: album.title);
    }

    void togglePlayback() {
      final notifier = ref.read(playerProvider.notifier);
      if (isCurrentAlbum) {
        notifier.toggle();
        return;
      }
      if (tracks.isEmpty) return;
      notifier.load(tracks, 0, source: album.title);
    }

    void shufflePlay() {
      if (tracks.isEmpty) return;
      ref
          .read(playerProvider.notifier)
          .playShuffled(tracks, source: album.title);
    }

    return AlbumDetailScaffold(
      title: album.title,
      artist: album.artist,
      releaseText: l10n.releaseDate(album.year?.toString() ?? l10n.unknown),
      coverBytes: coverBytes,
      tracksSection: AlbumTrackList(tracks: tracks, onPlayIndex: play),
      trackCount: tracks.length,
      durationSeconds: totalSeconds,
      isPlaying: isAlbumPlaying,
      onPlayPause: togglePlayback,
      onPlayAll: () => play(0),
      onShuffle: shufflePlay,
      isFavorite: isFavorite,
      onFavorite: () =>
          ref.read(favoriteAlbumsProvider.notifier).toggle(favoriteKey),
      onRefresh: () => ref.read(musicLibraryProvider.notifier).rescan(),
    );
  }
}
