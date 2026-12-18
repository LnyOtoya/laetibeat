import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../l10n/generated/app_localizations.dart';
import '../../../../../shared/layout/app_bottom_inset.dart';
import '../../../../../src/rust/api/simple.dart' as rust;
import '../../../../../features/player/cover_provider.dart';

class ArtistStat {
  const ArtistStat({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

class ArtistAlbumEntry {
  const ArtistAlbumEntry({
    required this.title,
    required this.meta,
    required this.cover,
    required this.onTap,
  });

  final String title;
  final String meta;
  final Widget cover;
  final VoidCallback onTap;
}

/// 网易云风格歌手详情页。
class ArtistDetailScaffold extends StatelessWidget {
  const ArtistDetailScaffold({
    super.key,
    required this.title,
    required this.coverBytes,
    required this.stats,
    required this.topTracks,
    required this.onPlayTopTrack,
    required this.albums,
    this.alias,
    this.headerAction,
    this.biography,
    this.onRefresh,
    this.onViewAllSongs,
    this.onViewAllAlbums,
  });

  final String title;
  final Uint8List? coverBytes;
  final List<ArtistStat> stats;
  final List<rust.UiTrack> topTracks;
  final ValueChanged<int> onPlayTopTrack;
  final List<ArtistAlbumEntry> albums;
  final String? alias;
  final Widget? headerAction;
  final AsyncValue<String?>? biography;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onViewAllSongs;
  final VoidCallback? onViewAllAlbums;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final visibleTracks = topTracks.take(5).toList(growable: false);
    final visibleAlbums = albums.take(5).toList(growable: false);
    final bio = biography;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.detail(title: title),
      body: _withRefresh(
        context,
        CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: _ArtistHeader(
                title: title,
                alias: alias,
                coverBytes: coverBytes,
                stats: stats,
                action: headerAction,
              ),
            ),
            if (visibleTracks.isNotEmpty)
              SliverToBoxAdapter(
                child: _Section(
                  title: l10n.topSongs,
                  action: onViewAllSongs == null
                      ? null
                      : M3EButton(
                          style: M3EButtonStyle.tonal,
                          shape: M3EButtonShape.round,
                          onPressed: onViewAllSongs,
                          child: const Text('查看全部歌曲'),
                        ),
                  child: m3e_core.M3ESegmentedList.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: visibleTracks.length,
                    onTap: onPlayTopTrack,
                    decoration: _trackDecoration(scheme),
                    itemBuilder: (BuildContext context, int index) {
                      return _ArtistTrackRow(
                        track: visibleTracks[index],
                        theme: theme,
                        scheme: scheme,
                      );
                    },
                  ),
                ),
              ),
            if (visibleAlbums.isNotEmpty)
              SliverToBoxAdapter(
                child: _Section(
                  title: l10n.artistAlbums,
                  action: onViewAllAlbums == null
                      ? null
                      : M3EButton(
                          style: M3EButtonStyle.tonal,
                          shape: M3EButtonShape.round,
                          onPressed: onViewAllAlbums,
                          child: const Text('查看全部专辑'),
                        ),
                  child: SizedBox(
                    height: 184,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: visibleAlbums.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: AppSpacing.md),
                      itemBuilder: (BuildContext context, int index) {
                        final album = visibleAlbums[index];
                        return SizedBox(
                          width: 124,
                          child: M3ECard(
                            variant: M3ECardVariant.filled,
                            color: scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(AppRadii.lg),
                            padding: EdgeInsets.zero,
                            onPressed: album.onTap,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(AppRadii.lg),
                                    ),
                                    child: album.cover,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(AppSpacing.xs),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        album.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.typeScale.bodyMedium
                                            .copyWith(
                                              color: scheme.onSurface,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      Text(
                                        album.meta,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.typeScale.bodySmall
                                            .copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            if (bio != null)
              SliverToBoxAdapter(
                child: _Section(
                  title: '艺人百科',
                  child: _ArtistBiography(biography: bio),
                ),
              ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40 + AppBottomInsetScope.bottomInsetOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _withRefresh(BuildContext context, Widget child) {
    final refresh = onRefresh;
    if (refresh == null) return child;
    final scheme = M3ETheme.of(context).colorScheme;
    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: refresh,
      onError: (Object error, StackTrace stack) {
        M3ESnackbar.show(context, message: '刷新失败：$error');
      },
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary,
      ),
      child: child,
    );
  }

  static m3e_core.M3ESegmentedListDecoration _trackDecoration(
    M3EColorScheme scheme,
  ) {
    return m3e_core.M3ESegmentedListDecoration(
      color: Color.alphaBlend(
        scheme.secondaryContainer.withValues(alpha: 0.55),
        scheme.surface,
      ),
      splashColor: scheme.onSurface.withValues(alpha: 0.12),
      highlightColor: scheme.onSurface.withValues(alpha: 0.08),
      hoverColor: scheme.onSurface.withValues(alpha: 0.08),
      outerRadius: 24,
      innerRadius: 12,
      pressedRadius: 8,
      pressedScale: 0.98,
      hoveredRadius: 16,
      gap: 2,
      padding: const EdgeInsets.all(4),
      margin: EdgeInsets.zero,
    );
  }
}

class _ArtistHeader extends StatelessWidget {
  const _ArtistHeader({
    required this.title,
    required this.coverBytes,
    required this.stats,
    this.alias,
    this.action,
  });

  final String title;
  final String? alias;
  final Uint8List? coverBytes;
  final List<ArtistStat> stats;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        AppSpacing.lg,
        AppLayout.pageGutter,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              M3EShapeContainer.cookie12Sided(
                width: 156,
                height: 156,
                child: _ArtistCover(bytes: coverBytes),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.headlineLarge.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (alias != null && alias!.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        alias!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.bodyMedium.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (action != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.md),
                      action!,
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (stats.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final stat in stats) _StatChip(stat: stat),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ArtistCover extends StatelessWidget {
  const _ArtistCover({required this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    final hasArt = bytes != null && bytes!.isNotEmpty;
    if (hasArt) {
      return Image.memory(
        bytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        width: 156,
        height: 156,
      );
    }
    return ColoredBox(
      color: scheme.secondaryContainer,
      child: Center(
        child: Icon(
          M3EIcons.person,
          size: 56,
          color: scheme.onSecondaryContainer,
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.stat});

  final ArtistStat stat;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(stat.icon, size: 18, color: scheme.onSecondaryContainer),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            stat.label,
            style: M3ETheme.of(
              context,
            ).typeScale.labelSmall.copyWith(color: scheme.onSecondaryContainer),
          ),
        ],
      ),
    );
  }
}

class _ArtistTrackRow extends ConsumerWidget {
  const _ArtistTrackRow({
    required this.track,
    required this.theme,
    required this.scheme,
  });

  final rust.UiTrack track;
  final M3EThemeData theme;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(trackCoverProvider(track)).value;
    final hasArt = bytes != null && bytes.isNotEmpty;
    return m3e_core.M3EListItem(
      minHeight: 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(16),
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
      ),
      headline: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.typeScale.bodyLarge.copyWith(color: scheme.onSurface),
      ),
      supportingText: Text(
        track.artist,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.typeScale.bodySmall.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _ArtistBiography extends StatelessWidget {
  const _ArtistBiography({required this.biography});

  final AsyncValue<String?>? biography;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final content = biography?.value?.trim() ?? '';
    final text = content.isEmpty ? '暂无信息' : content;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Text(
        text,
        maxLines: 6,
        overflow: TextOverflow.ellipsis,
        style: theme.typeScale.bodyMedium.copyWith(
          color: scheme.onSurfaceVariant,
          height: 1.5,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        AppSpacing.md,
        AppLayout.pageGutter,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: theme.typeScale.titleLarge.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          child,
        ],
      ),
    );
  }
}
