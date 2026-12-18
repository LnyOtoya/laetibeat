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
import '../widgets/library_detail_scaffold.dart';
import 'playlist_actions.dart';

class PlaylistTrackEntry {
  const PlaylistTrackEntry({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.track,
    required this.onRemove,
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final rust.UiTrack? track;
  final VoidCallback onRemove;
}

/// 本地与 OpenSubsonic 共用的歌单详情内容。
class PlaylistDetailScaffold extends StatelessWidget {
  const PlaylistDetailScaffold({
    super.key,
    required this.title,
    required this.sourceLabel,
    required this.metaText,
    required this.coverBytes,
    required this.coverUrl,
    required this.entries,
    required this.isPlaying,
    required this.isFavorite,
    required this.onPlayPause,
    required this.onPlayAll,
    required this.onShuffle,
    required this.onFavorite,
    required this.onPlayEntry,
    this.onMenu,
    this.onRefresh,
    this.description,
    this.creatorName,
    this.infoTitle,
    this.infoText,
    this.onInfoTap,
  });

  final String title;
  final String sourceLabel;
  final String metaText;
  final Uint8List? coverBytes;
  final String? coverUrl;
  final List<PlaylistTrackEntry> entries;
  final bool isPlaying;
  final bool isFavorite;
  final VoidCallback onPlayPause;
  final VoidCallback onPlayAll;
  final VoidCallback onShuffle;
  final VoidCallback onFavorite;
  final ValueChanged<int> onPlayEntry;
  final VoidCallback? onMenu;
  final Future<void> Function()? onRefresh;
  final Widget? description;
  final String? creatorName;
  final String? infoTitle;
  final String? infoText;
  final VoidCallback? onInfoTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LibraryDetailScaffold(
      title: title,
      coverBytes: coverBytes,
      onMenu: onMenu,
      onRefresh: onRefresh,
      header: LibraryDetailHeader(
        coverBytes: coverBytes,
        coverUrl: coverUrl,
        title: title,
        subtitle: sourceLabel,
        creatorName: creatorName,
        meta: metaText,
        infoTitle: infoTitle,
        infoText: infoText,
        onInfoTap: onInfoTap,
        actionBar: LibraryDetailActions(
          isFavorite: isFavorite,
          onFavorite: onFavorite,
          onPlayAll: onPlayAll,
          favoriteLabel: '收藏歌单',
          unfavoriteLabel: '取消收藏歌单',
        ),
      ),
      sections: <Widget>[
        ?description,
        if (entries.isEmpty)
          _EmptyPlaylistCard(l10n: l10n)
        else
          _PlaylistTrackList(entries: entries, onPlayEntry: onPlayEntry),
      ],
    );
  }
}

class _PlaylistTrackList extends StatelessWidget {
  const _PlaylistTrackList({required this.entries, required this.onPlayEntry});

  final List<PlaylistTrackEntry> entries;
  final ValueChanged<int> onPlayEntry;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return m3e_core.M3ESegmentedList.builder(
      listPadding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      onTap: onPlayEntry,
      decoration: m3e_core.M3ESegmentedListDecoration(
        color: scheme.secondaryContainer,
        splashColor: scheme.onSecondaryContainer.withValues(alpha: 0.12),
        highlightColor: scheme.onSecondaryContainer.withValues(alpha: 0.08),
        hoverColor: scheme.onSecondaryContainer.withValues(alpha: 0.08),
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
        final entry = entries[index];
        return m3e_core.M3EListItem(
          minHeight: 64,
          leading: _PlaylistTrackCover(track: entry.track),
          headline: Text(entry.title),
          supportingText: Text(
            <String>[
              entry.artist,
              entry.album,
            ].where((value) => value.isNotEmpty).join(' · '),
          ),
          headlineStyle: theme.typeScale.bodyLarge.copyWith(
            color: scheme.onSecondaryContainer,
          ),
          supportingTextStyle: theme.typeScale.bodyMedium.copyWith(
            color: scheme.onSecondaryContainer.withValues(alpha: 0.9),
          ),
          trailing: _PlaylistTrackMenu(
            track: entry.track,
            color: scheme.onSecondaryContainer,
            onRemove: entry.onRemove,
          ),
        );
      },
    );
  }
}

class _PlaylistTrackCover extends ConsumerWidget {
  const _PlaylistTrackCover({required this.track});

  final rust.UiTrack? track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final track = this.track;
    final bytes = track == null
        ? null
        : ref.watch(trackCoverProvider(track)).value;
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
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }
}

class _PlaylistTrackMenu extends ConsumerWidget {
  const _PlaylistTrackMenu({
    required this.track,
    required this.color,
    required this.onRemove,
  });

  final rust.UiTrack? track;
  final Color color;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final playable = track != null;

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
              enabled: playable,
              child: Text(l10n.playNext),
            ),
            m3e_core.M3EPopupMenuItem<String>(
              value: 'playlist',
              enabled: playable,
              child: Text(l10n.addToPlaylist),
            ),
            m3e_core.M3EPopupMenuItem<String>(
              value: 'remove',
              child: Text(l10n.playlistRemoveTrack),
            ),
          ],
      onSelected: (String value) {
        switch (value) {
          case 'next':
            if (track != null) {
              ref.read(playerProvider.notifier).insertNext(<rust.UiTrack>[
                track!,
              ]);
            }
          case 'playlist':
            if (track != null) {
              showAddToPlaylistSheet(context, ref, <rust.UiTrack>[track!]);
            }
          case 'remove':
            onRemove();
        }
      },
    );
  }
}

class _EmptyPlaylistCard extends StatelessWidget {
  const _EmptyPlaylistCard({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppLayout.pageGutter,
        vertical: AppSpacing.md,
      ),
      child: M3ECard(
        variant: M3ECardVariant.filled,
        color: scheme.surfaceContainerHigh,
        expanded: true,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: <Widget>[
              Icon(
                M3EIcons.queue_music,
                size: 40,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.playlistNoTracks,
                style: theme.typeScale.titleMedium.copyWith(
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
