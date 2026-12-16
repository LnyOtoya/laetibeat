import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/lx.dart' as rust_lx;
import 'package:laetibeat/src/rust/api/playlists.dart' as rust_playlists;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/features/player/cover_provider.dart';
import 'package:laetibeat/features/player/player_provider.dart';
import 'package:laetibeat/features/library/music_library_provider.dart';
import 'package:laetibeat/features/library/playlist_provider.dart';
import 'package:laetibeat/features/library/favorites_provider.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/components/navigation/app_page_bar.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import 'playlist_cover.dart';
import 'playlist_detail_scaffold.dart';
import 'playlist_dialogs.dart';
import '../../../../../widgets/player/lx_playback_ui.dart';

/// 本地歌单详情页。
class LocalPlaylistDetailPage extends ConsumerStatefulWidget {
  const LocalPlaylistDetailPage({super.key, required this.playlistId});

  final int playlistId;

  @override
  ConsumerState<LocalPlaylistDetailPage> createState() =>
      _LocalPlaylistDetailPageState();
}

class _LocalPlaylistDetailPageState
    extends ConsumerState<LocalPlaylistDetailPage> {
  int get _playlistId => widget.playlistId;

  void _message(String text) {
    if (!mounted) return;
    M3ESnackbar.show(context, message: text);
  }

  Future<void> _rename(rust_playlists.UiLocalPlaylistSummary playlist) async {
    final name = await showPlaylistNameDialog(
      context,
      initialName: playlist.name,
      title: AppLocalizations.of(context).playlistRename,
    );
    if (name == null || !mounted) return;
    try {
      await rust_playlists.renameLocalPlaylist(id: _playlistId, name: name);
      ref.invalidate(localPlaylistDetailProvider(_playlistId));
      ref.invalidate(localPlaylistsProvider);
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _delete(rust_playlists.UiLocalPlaylistSummary playlist) async {
    final confirmed = await showDeletePlaylistConfirm(
      context,
      name: playlist.name,
    );
    if (!confirmed || !mounted) return;
    try {
      await rust_playlists.deleteLocalPlaylist(id: _playlistId);
      ref.invalidate(localPlaylistsProvider);
      if (!mounted) return;
      Navigator.of(context).maybePop();
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _sync(rust_playlists.UiLocalPlaylistSummary playlist) async {
    final source = playlist.source;
    final sourceListId = playlist.sourceListId;
    if (source == null || sourceListId == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await M3EDialog.show<bool>(
      context,
      dialog: M3EDialog(
        title: l10n.playlistSync,
        icon: const Icon(M3EIcons.sync),
        content: Text(l10n.playlistSyncConfirm),
        actions: <Widget>[
          M3EButton(
            label: Text(l10n.actionCancel),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          M3EButton(
            label: Text(l10n.playlistSync),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final detail = await rust_lx.getLxPlaylistAll(
        platform: source,
        playlistId: sourceListId,
      );
      final inputs = playlistInputsFromLxDetail(detail);
      await rust_playlists.replaceLocalPlaylistTracks(
        playlistId: _playlistId,
        tracks: inputs,
      );
      ref.invalidate(localPlaylistDetailProvider(_playlistId));
      ref.invalidate(localPlaylistsProvider);
      if (mounted) _message(l10n.playlistSyncSuccess);
    } catch (error) {
      _message(error.toString());
    }
  }

  Future<void> _showActions(
    rust_playlists.UiLocalPlaylistSummary playlist,
  ) async {
    final l10n = AppLocalizations.of(context);
    final canSync = playlist.source != null && playlist.sourceListId != null;
    final actions = <String>[
      l10n.actionRename,
      if (canSync) l10n.playlistSync,
      l10n.actionDelete,
    ];
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        final theme = M3ETheme.of(sheetContext);
        return SafeArea(
          top: false,
          child: M3EList(
            itemCount: actions.length,
            color: theme.colorScheme.surfaceContainerHigh,
            variant: M3ECardVariant.filled,
            onTap: (int index) {
              Navigator.of(sheetContext).pop();
              if (index == 0) {
                _rename(playlist);
              } else if (canSync && index == 1) {
                _sync(playlist);
              } else {
                _delete(playlist);
              }
            },
            itemBuilder: (BuildContext context, int index) {
              final isDelete = index == actions.length - 1;
              final isSync = canSync && index == 1;
              return M3EListItem(
                leading: Icon(
                  isDelete
                      ? M3EIcons.delete
                      : isSync
                      ? M3EIcons.sync
                      : M3EIcons.edit,
                ),
                headline: actions[index],
                showDivider: index < actions.length - 1,
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _removeItem(rust_playlists.UiLocalPlaylistItem item) async {
    try {
      await rust_playlists.removeLocalPlaylistItem(
        playlistId: _playlistId,
        itemId: item.id,
      );
      ref.invalidate(localPlaylistDetailProvider(_playlistId));
      ref.invalidate(localPlaylistsProvider);
    } catch (error) {
      _message(error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = M3ETheme.of(context);
    final l10n = AppLocalizations.of(context);
    final detailAsync = ref.watch(localPlaylistDetailProvider(_playlistId));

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
        if (detail == null) {
          return _PlaylistStatePage(
            theme: baseTheme,
            child: Center(child: Text(l10n.playlistEmpty)),
          );
        }
        final playlist = detail.playlist;
        final localTracks =
            ref.watch(musicLibraryProvider).value?.tracks ??
            const <rust.UiTrack>[];
        final resolved = resolveLocalPlaylistTracks(localTracks, detail);
        final playable = <rust.UiTrack>[];
        final playableIndexByItem = <int, int>{};
        for (var index = 0; index < resolved.length; index += 1) {
          final track = resolved[index];
          if (track != null) {
            playableIndexByItem[index] = playable.length;
            playable.add(track);
          }
        }

        final cover = resolveLocalPlaylistCoverSource(ref, playlist);
        final fallbackBytes = playable.isEmpty
            ? null
            : ref.watch(trackCoverProvider(playable.first)).value;
        final heroBytes =
            cover.bytes ?? (cover.url == null ? fallbackBytes : null);
        final items = detail.items;
        final trackIds = <String>{for (final item in items) item.trackId};
        final isCurrent = ref.watch(
          playerProvider.select((PlayerState player) {
            final current = player.current;
            return current != null && trackIds.contains(current.id);
          }),
        );
        final isPlaying =
            ref.watch(
              playerProvider.select((PlayerState player) => player.isPlaying),
            ) &&
            isCurrent;
        final favoriteKey = 'local:$_playlistId';
        final isFavorite = ref.watch(
          favoritePlaylistsProvider.select((ids) => ids.contains(favoriteKey)),
        );
        final entries = <PlaylistTrackEntry>[
          for (var index = 0; index < items.length; index += 1)
            PlaylistTrackEntry(
              id: items[index].id.toString(),
              title: items[index].title,
              artist: items[index].artist,
              album: items[index].album,
              track: resolved[index],
              onRemove: () => _removeItem(items[index]),
            ),
        ];

        void playFrom(int itemIndex) {
          final playIndex = playableIndexByItem[itemIndex];
          if (playIndex == null) {
            _message(l10n.sourceUnavailable);
            return;
          }
          ref
              .read(playerProvider.notifier)
              .load(playable, playIndex, source: playlist.name);
        }

        void togglePlayback() {
          final notifier = ref.read(playerProvider.notifier);
          if (isCurrent) {
            notifier.toggle();
            return;
          }
          if (playable.isEmpty) return;
          notifier.load(playable, 0, source: playlist.name);
        }

        void shufflePlay() {
          if (playable.isEmpty) return;
          ref
              .read(playerProvider.notifier)
              .playShuffled(playable, source: playlist.name);
        }

        return PlaylistDetailScaffold(
          title: playlist.name,
          sourceLabel: _sourceLabel(l10n, playlist),
          metaText: l10n.albumSummary(
            '${playlist.itemCount.toInt()}',
            _formatTotalDuration(playlist.durationSeconds.toInt()),
          ),
          coverBytes: heroBytes,
          coverUrl: cover.url,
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
            ref.invalidate(localPlaylistDetailProvider(_playlistId));
            await ref.read(localPlaylistDetailProvider(_playlistId).future);
          },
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

String _sourceLabel(
  AppLocalizations l10n,
  rust_playlists.UiLocalPlaylistSummary playlist,
) {
  final remote = playlist.source != null || playlist.coverSource == 'lx';
  if (!remote) return l10n.librarySourceLocal;
  final platform = playlist.source ?? playlist.coverSourceId ?? 'kw';
  return 'LX · ${lxPlatformLabel(l10n, platform)}';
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
