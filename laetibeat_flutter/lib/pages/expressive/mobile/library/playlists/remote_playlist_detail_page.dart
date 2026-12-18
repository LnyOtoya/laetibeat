import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/subsonic.dart' as rust_subsonic;
import 'package:laetibeat/features/player/cover_provider.dart';
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/features/library/playlist_provider.dart';
import 'package:laetibeat/features/library/remote_browser_provider.dart';
import 'package:laetibeat/features/library/favorites_provider.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import 'playlist_detail_scaffold.dart';
import 'playlist_dialogs.dart';

/// Navidrome（OpenSubsonic）歌单详情页。
class RemotePlaylistDetailPage extends ConsumerStatefulWidget {
  const RemotePlaylistDetailPage({
    super.key,
    required this.sourceId,
    required this.playlist,
  });

  final String sourceId;
  final rust_subsonic.UiRemotePlaylist playlist;

  @override
  ConsumerState<RemotePlaylistDetailPage> createState() =>
      _RemotePlaylistDetailPageState();
}

class _RemotePlaylistDetailPageState
    extends ConsumerState<RemotePlaylistDetailPage> {
  RemotePlaylistKey get _key =>
      (sourceId: widget.sourceId, playlistId: widget.playlist.id);

  void _message(String text) {
    if (!mounted) return;
    M3ESnackbar.show(context, message: text);
  }

  Future<void> _rename(rust_subsonic.UiRemotePlaylist current) async {
    final name = await showPlaylistNameDialog(
      context,
      initialName: current.name,
      title: AppLocalizations.of(context).playlistRename,
    );
    if (name == null || !mounted) return;
    try {
      await rust_subsonic.subsonicUpdatePlaylist(
        sourceId: widget.sourceId,
        playlistId: current.id,
        name: name,
        addSongIds: const [],
        removeIndexes: const [],
      );
      ref.invalidate(remotePlaylistDetailProvider(_key));
      ref.invalidate(remotePlaylistsProvider(widget.sourceId));
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _delete(rust_subsonic.UiRemotePlaylist current) async {
    final confirmed = await showDeletePlaylistConfirm(
      context,
      name: current.name,
    );
    if (!confirmed || !mounted) return;
    try {
      await rust_subsonic.subsonicDeletePlaylist(
        sourceId: widget.sourceId,
        playlistId: current.id,
      );
      ref.invalidate(remotePlaylistsProvider(widget.sourceId));
      if (!mounted) return;
      Navigator.of(context).maybePop();
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _showActions(rust_subsonic.UiRemotePlaylist current) async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        final theme = M3ETheme.of(sheetContext);
        return SafeArea(
          top: false,
          child: M3EList(
            itemCount: 2,
            color: theme.colorScheme.surfaceContainerHigh,
            variant: M3ECardVariant.filled,
            onTap: (int index) {
              Navigator.of(sheetContext).pop();
              if (index == 0) {
                _rename(current);
              } else {
                _delete(current);
              }
            },
            itemBuilder: (BuildContext context, int index) {
              return M3EListItem(
                leading: Icon(index == 0 ? M3EIcons.edit : M3EIcons.delete),
                headline: index == 0 ? l10n.actionRename : l10n.actionDelete,
                showDivider: index == 0,
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _removeTrack({
    required String playlistId,
    required int index,
  }) async {
    try {
      await rust_subsonic.subsonicUpdatePlaylist(
        sourceId: widget.sourceId,
        playlistId: playlistId,
        addSongIds: const [],
        removeIndexes: <int>[index],
      );
      ref.invalidate(remotePlaylistDetailProvider(_key));
      ref.invalidate(remotePlaylistsProvider(widget.sourceId));
    } catch (error) {
      _message(error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = M3ETheme.of(context);
    final l10n = AppLocalizations.of(context);
    final detailAsync = ref.watch(remotePlaylistDetailProvider(_key));

    return detailAsync.when(
      loading: () => _PlaylistStatePage(
        theme: baseTheme,
        child: const Center(
          child: M3ELoadingIndicator(
            variant: M3ELoadingIndicatorVariant.contained,
          ),
        ),
      ),
      error: (Object error, StackTrace stackTrace) => _PlaylistStatePage(
        theme: baseTheme,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '${l10n.loadPlaylistsFailed}\n$error',
            textAlign: TextAlign.center,
            style: baseTheme.typeScale.bodyMedium.copyWith(
              color: baseTheme.colorScheme.error,
            ),
          ),
        ),
      ),
      data: (detail) {
        final playlist = detail.playlist;
        final tracks = detail.tracks
            .map((track) => remoteTrackToUiTrack(track, widget.sourceId))
            .toList(growable: false);
        final coverId = playlist.coverId;
        final coverBytes = coverId == null || coverId.isEmpty
            ? null
            : ref
                  .watch(
                    remoteCoverProvider((
                      sourceId: widget.sourceId,
                      coverId: coverId,
                    )),
                  )
                  .value;
        final fallbackBytes = tracks.isEmpty
            ? null
            : ref.watch(trackCoverProvider(tracks.first)).value;
        final heroBytes = coverBytes ?? fallbackBytes;
        final trackIds = <String>{for (final track in tracks) track.id};
        final isCurrent = ref.watch(
          playerProvider.select((PlayerState player) {
            final current = player.current;
            return current != null &&
                current.source == 'opensubsonic' &&
                current.sourceId == widget.sourceId &&
                trackIds.contains(current.id);
          }),
        );
        final isPlaying =
            ref.watch(
              playerProvider.select((PlayerState player) => player.isPlaying),
            ) &&
            isCurrent;
        final favoriteKey = '${widget.sourceId}:${playlist.id}';
        final isFavorite = ref.watch(
          favoritePlaylistsProvider.select((ids) => ids.contains(favoriteKey)),
        );
        final entries = <PlaylistTrackEntry>[
          for (var index = 0; index < tracks.length; index += 1)
            PlaylistTrackEntry(
              id: tracks[index].id,
              title: tracks[index].title,
              artist: tracks[index].artist,
              album: tracks[index].album,
              track: tracks[index],
              onRemove: () =>
                  _removeTrack(playlistId: playlist.id, index: index),
            ),
        ];

        void playFrom(int index) {
          if (tracks.isEmpty) return;
          ref
              .read(playerProvider.notifier)
              .load(tracks, index, source: playlist.name);
        }

        void togglePlayback() {
          final notifier = ref.read(playerProvider.notifier);
          if (isCurrent) {
            notifier.toggle();
            return;
          }
          if (tracks.isEmpty) return;
          notifier.load(tracks, 0, source: playlist.name);
        }

        void shufflePlay() {
          if (tracks.isEmpty) return;
          ref
              .read(playerProvider.notifier)
              .playShuffled(tracks, source: playlist.name);
        }

        final count = playlist.songCount?.toInt() ?? tracks.length;
        final totalSeconds =
            playlist.durationSeconds?.toInt() ??
            tracks.fold<int>(
              0,
              (sum, track) => sum + track.durationSeconds.toInt(),
            );
        final comment = playlist.comment?.trim() ?? '';

        return PlaylistDetailScaffold(
          title: playlist.name,
          sourceLabel: 'Subsonic',
          creatorName: playlist.owner,
          metaText: l10n.albumSummary(
            '$count',
            _formatTotalDuration(totalSeconds),
          ),
          coverBytes: heroBytes,
          coverUrl: null,
          entries: entries,
          isPlaying: isPlaying,
          isFavorite: isFavorite,
          onPlayPause: togglePlayback,
          onPlayAll: () => playFrom(0),
          onShuffle: shufflePlay,
          onFavorite: () {
            ref.read(favoritePlaylistsProvider.notifier).toggle(favoriteKey);
          },
          onPlayEntry: playFrom,
          onMenu: () => _showActions(playlist),
          onRefresh: () async {
            ref.invalidate(remotePlaylistDetailProvider(_key));
            await ref.read(remotePlaylistDetailProvider(_key).future);
          },
          infoTitle: '歌单简介',
          infoText: comment.isEmpty ? null : comment,
          onInfoTap: comment.isEmpty
              ? null
              : () => _showPlaylistInfo(context, comment),
        );
      },
    );
  }
}

class _PlaylistStatePage extends StatelessWidget {
  const _PlaylistStatePage({required this.theme, required this.child});

  final M3EThemeData theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppPageBar.detail(),
      body: child,
    );
  }
}

Future<void> _showPlaylistInfo(BuildContext context, String comment) {
  return M3EDialog.show<void>(
    context,
    dialog: M3EDialog(
      title: '歌单简介',
      icon: const Icon(M3EIcons.info),
      content: SingleChildScrollView(child: SelectableText(comment)),
      actions: <Widget>[
        M3EButton(
          label: const Text('关闭'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

String _formatTotalDuration(int seconds) {
  if (seconds <= 0) return '--';
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final rest = (seconds % 60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$rest';
  }
  return '$minutes:$rest';
}
