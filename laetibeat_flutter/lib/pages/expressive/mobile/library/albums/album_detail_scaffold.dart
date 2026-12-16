import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../src/rust/api/simple.dart' as rust;
import '../../../../../features/player/cover_provider.dart';
import '../../../../../features/player/player_provider.dart';
import '../playlists/playlist_actions.dart';
import '../widgets/library_detail_scaffold.dart';

/// 本地与 OpenSubsonic 共用的专辑详情内容。
class AlbumDetailScaffold extends StatelessWidget {
  const AlbumDetailScaffold({
    super.key,
    required this.title,
    required this.artist,
    required this.releaseText,
    required this.coverBytes,
    required this.tracksSection,
    required this.isPlaying,
    required this.onPlayPause,
    required this.onPlayAll,
    required this.onShuffle,
    required this.isFavorite,
    required this.onFavorite,
    this.trackCount,
    this.durationSeconds,
    this.info,
    this.onRefresh,
  });

  final String title;
  final String artist;
  final String releaseText;
  final Uint8List? coverBytes;
  final Widget tracksSection;
  final bool isPlaying;
  final VoidCallback onPlayPause;
  final VoidCallback onPlayAll;
  final VoidCallback onShuffle;
  final bool isFavorite;
  final VoidCallback onFavorite;
  final int? trackCount;
  final int? durationSeconds;
  final Widget? info;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = trackCount ?? 0;
    final duration = durationSeconds ?? 0;
    return LibraryDetailScaffold(
      title: title,
      coverBytes: coverBytes,
      onRefresh: onRefresh,
      header: LibraryDetailHeader(
        coverBytes: coverBytes,
        title: title,
        creatorName: artist,
        meta:
            '$releaseText · ${l10n.albumSummary('$count', _formatDuration(duration, l10n.durationUnknown))}',
        actionBar: LibraryDetailActions(
          isFavorite: isFavorite,
          onFavorite: onFavorite,
          onPlayAll: onPlayAll,
          favoriteLabel: '收藏专辑',
          unfavoriteLabel: '取消收藏专辑',
        ),
      ),
      sections: <Widget>[
        if (info != null)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppLayout.pageGutter,
            ),
            child: info,
          ),
        tracksSection,
      ],
    );
  }

  static String _formatDuration(int seconds, String unknown) {
    if (seconds <= 0) return unknown;
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) return '$hours:${minutes.toString().padLeft(2, '0')}:00';
    return '$minutes:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}

/// 专辑曲目列表：按碟号分组，曲目使用网易云专辑详情的行走样式。
class AlbumTrackList extends StatelessWidget {
  const AlbumTrackList({
    super.key,
    required this.tracks,
    required this.onPlayIndex,
  });

  final List<rust.UiTrack> tracks;
  final ValueChanged<int> onPlayIndex;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final l10n = AppLocalizations.of(context);
    if (tracks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Center(child: Text(l10n.noTracks)),
      );
    }

    final groups = <int, List<rust.UiTrack>>{};
    for (final track in tracks) {
      groups
          .putIfAbsent(track.discNumber ?? 1, () => <rust.UiTrack>[])
          .add(track);
    }
    final discs = groups.keys.toList()..sort();
    final multiDisc = discs.length > 1;
    final children = <Widget>[];
    var globalIndex = 0;

    for (final disc in discs) {
      final discTracks = groups[disc]!;
      final startIndex = globalIndex;
      if (multiDisc) {
        children.add(
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              startIndex == 0 ? AppSpacing.xs : AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.discNumber(disc),
                style: theme.typeScale.titleSmall.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
      }
      children.add(
        m3e_core.M3ESegmentedList.builder(
          listPadding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: discTracks.length,
          onTap: (int index) => onPlayIndex(startIndex + index),
          decoration: m3e_core.M3ESegmentedListDecoration(
            color: theme.colorScheme.secondaryContainer,
            splashColor: theme.colorScheme.onSecondaryContainer.withValues(
              alpha: 0.12,
            ),
            highlightColor: theme.colorScheme.onSecondaryContainer.withValues(
              alpha: 0.08,
            ),
            hoverColor: theme.colorScheme.onSecondaryContainer.withValues(
              alpha: 0.08,
            ),
            outerRadius: 24,
            innerRadius: 12,
            pressedRadius: 8,
            pressedScale: 0.98,
            hoveredRadius: 16,
            gap: 4,
            padding: const EdgeInsets.all(4),
            margin: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
          ),
          itemBuilder: (BuildContext context, int index) {
            final track = discTracks[index];
            final number = (track.trackNumber ?? index + 1).toString().padLeft(
              2,
              '0',
            );
            return m3e_core.M3EListItem(
              minHeight: 60,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: _AlbumTrackCover(track: track),
              headline: Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              supportingText: Text(
                track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              headlineStyle: theme.typeScale.bodyMedium.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
              supportingTextStyle: theme.typeScale.bodySmall.copyWith(
                color: theme.colorScheme.onSecondaryContainer.withValues(
                  alpha: 0.9,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    number,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: theme.colorScheme.onSecondaryContainer.withValues(
                        alpha: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _AlbumTrackMenu(
                    track: track,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ],
              ),
            );
          },
        ),
      );
      globalIndex += discTracks.length;
      if (multiDisc) children.add(const SizedBox(height: AppSpacing.md));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _AlbumTrackCover extends ConsumerWidget {
  const _AlbumTrackCover({required this.track});

  final rust.UiTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final bytes = ref.watch(trackCoverProvider(track)).value;
    final hasArt = bytes != null && bytes.isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox.square(
        dimension: 52,
        child: hasArt
            ? Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true)
            : ColoredBox(
                color: scheme.surfaceContainerHighest,
                child: Icon(
                  M3EIcons.music_note,
                  size: 22,
                  color: scheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }
}

class _AlbumTrackMenu extends ConsumerWidget {
  const _AlbumTrackMenu({required this.track, required this.color});

  final rust.UiTrack track;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return m3e_core.M3EPopupMenuButton<String>(
      tooltip: l10n.more,
      icon: const Icon(M3EIcons.more_vert),
      iconSize: 20,
      iconColor: color,
      triggerStyle: m3e_core.M3EButtonStyle.text,
      triggerDecoration: const m3e_core.M3EButtonDecoration(
        minimumSize: Size(40, 40),
        fixedSize: Size(40, 40),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      itemBuilder: (BuildContext context) =>
          <m3e_core.M3EPopupMenuEntry<String>>[
            m3e_core.M3EPopupMenuItem<String>(
              value: 'next',
              child: Text(l10n.playNext),
            ),
            m3e_core.M3EPopupMenuItem<String>(
              value: 'playlist',
              child: Text(l10n.addToPlaylist),
            ),
          ],
      onSelected: (String value) {
        switch (value) {
          case 'next':
            ref.read(playerProvider.notifier).insertNext(<rust.UiTrack>[track]);
          case 'playlist':
            showAddToPlaylistSheet(context, ref, <rust.UiTrack>[track]);
        }
      },
    );
  }
}
