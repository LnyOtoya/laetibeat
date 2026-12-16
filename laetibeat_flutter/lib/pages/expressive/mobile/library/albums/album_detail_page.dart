import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../src/rust/api/subsonic.dart' as rust_subsonic;
import '../../../../../features/player/cover_provider.dart';
import '../../../../../features/player/player_provider.dart';
import '../../../../../features/library/remote_browser_provider.dart';
import '../../../../../features/library/favorites_provider.dart';
import 'album_detail_scaffold.dart';

/// 专辑详情页（OpenSubsonic）。
class AlbumDetailPage extends ConsumerWidget {
  const AlbumDetailPage({
    super.key,
    required this.sourceId,
    required this.album,
  });

  final String sourceId;
  final rust_subsonic.UiRemoteAlbum album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tracksAsync = ref.watch(
      remoteTracksProvider((sourceId: sourceId, albumId: album.id)),
    );
    final tracks = (tracksAsync.value ?? const <rust_subsonic.UiRemoteTrack>[])
        .map((track) => remoteTrackToUiTrack(track, sourceId))
        .toList(growable: false);
    final coverBytes = ref
        .watch(
          remoteCoverProvider((sourceId: sourceId, coverId: album.coverId)),
        )
        .value;
    final totalSeconds = tracks.fold<int>(
      0,
      (sum, track) => sum + track.durationSeconds.toInt(),
    );
    final favoriteKey = '$sourceId:${album.id}';
    final isFavorite = ref.watch(
      favoriteAlbumsProvider.select((ids) => ids.contains(favoriteKey)),
    );
    final isCurrentAlbum = ref.watch(
      playerProvider.select((PlayerState player) {
        final current = player.current;
        return current != null &&
            current.source == 'opensubsonic' &&
            current.sourceId == sourceId &&
            current.albumId == album.id;
      }),
    );
    final isAlbumPlaying = ref.watch(
      playerProvider.select((PlayerState player) {
        if (!player.isPlaying) return false;
        final current = player.current;
        return current != null &&
            current.source == 'opensubsonic' &&
            current.sourceId == sourceId &&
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

    final tracksSection = tracksAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
        child: Center(
          child: M3ELoadingIndicator(
            variant: M3ELoadingIndicatorVariant.contained,
          ),
        ),
      ),
      error: (Object error, StackTrace stackTrace) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.pageGutter,
          vertical: AppSpacing.lg,
        ),
        child: Text(
          '${l10n.loadTracksFailed}\n$error',
          textAlign: TextAlign.center,
          style: M3ETheme.of(context).typeScale.bodyMedium.copyWith(
            color: M3ETheme.of(context).colorScheme.error,
          ),
        ),
      ),
      data: (List<rust_subsonic.UiRemoteTrack> list) {
        final uiTracks = list
            .map((track) => remoteTrackToUiTrack(track, sourceId))
            .toList(growable: false);
        return AlbumTrackList(tracks: uiTracks, onPlayIndex: play);
      },
    );

    return AlbumDetailScaffold(
      title: album.title,
      artist: album.artist,
      releaseText: l10n.releaseDate(album.year?.toString() ?? l10n.unknown),
      coverBytes: coverBytes,
      tracksSection: tracksSection,
      trackCount: (album.songCount?.toInt() ?? 0) > 0
          ? album.songCount!.toInt()
          : tracks.length,
      durationSeconds: (album.durationSeconds?.toInt() ?? 0) > 0
          ? album.durationSeconds!.toInt()
          : totalSeconds,
      isPlaying: isAlbumPlaying,
      onPlayPause: togglePlayback,
      onPlayAll: () => play(0),
      onShuffle: shufflePlay,
      isFavorite: isFavorite,
      onFavorite: () =>
          ref.read(favoriteAlbumsProvider.notifier).toggle(favoriteKey),
      onRefresh: () async {
        ref.invalidate(
          remoteTracksProvider((sourceId: sourceId, albumId: album.id)),
        );
        await ref.read(
          remoteTracksProvider((sourceId: sourceId, albumId: album.id)).future,
        );
      },
    );
  }
}
