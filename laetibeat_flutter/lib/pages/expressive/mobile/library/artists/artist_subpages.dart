import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../src/rust/api/simple.dart' as rust;
import '../../../../../features/player/cover_provider.dart';
import '../widgets/collection_widgets.dart';
import 'artist_detail_scaffold.dart';

/// 网易云歌手页「查看全部歌曲」。
class ArtistAllSongsPage extends StatelessWidget {
  const ArtistAllSongsPage({
    super.key,
    required this.artistName,
    required this.tracks,
    required this.onPlay,
    this.onRefresh,
  });

  final String artistName;
  final List<rust.UiTrack> tracks;
  final ValueChanged<int> onPlay;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final content = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              artistName,
              style: theme.typeScale.titleLarge.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: tracks.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: Center(child: Text('暂无歌曲')),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: m3e_core.M3ESegmentedList.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: tracks.length,
                    onTap: onPlay,
                    decoration: m3e_core.M3ESegmentedListDecoration(
                      color: Color.alphaBlend(
                        scheme.secondaryContainer.withValues(alpha: 0.55),
                        scheme.surface,
                      ),
                      outerRadius: 24,
                      innerRadius: 12,
                      pressedRadius: 8,
                      pressedScale: 0.98,
                      hoveredRadius: 16,
                      gap: 2,
                      padding: const EdgeInsets.all(4),
                      margin: EdgeInsets.zero,
                    ),
                    itemBuilder: (BuildContext context, int index) =>
                        _ArtistTrackTile(track: tracks[index]),
                  ),
                ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 40)),
      ],
    );
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '全部歌曲'),
      body: onRefresh == null
          ? content
          : m3e_core.M3EPullToRefreshIndicator(
              onRefresh: onRefresh!,
              style: m3e_core.M3EPullToRefreshStyle(
                containerColor: scheme.surfaceContainerHigh,
                indicatorColor: scheme.primary,
              ),
              child: content,
            ),
    );
  }
}

/// 网易云歌手页「查看更多」专辑。
class ArtistAllAlbumsPage extends StatelessWidget {
  const ArtistAllAlbumsPage({
    super.key,
    required this.artistName,
    required this.albums,
    this.onRefresh,
  });

  final String artistName;
  final List<ArtistAlbumEntry> albums;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: <Widget>[
        Text(
          artistName,
          style: theme.typeScale.titleLarge.copyWith(color: scheme.onSurface),
        ),
        const SizedBox(height: AppSpacing.md),
        if (albums.isEmpty)
          const Center(child: Text('暂无专辑'))
        else
          CollectionGrid(
            entries: <CollectionEntry>[
              for (final album in albums)
                CollectionEntry(
                  title: album.title,
                  subtitle: album.meta,
                  cover: album.cover,
                  onTap: album.onTap,
                ),
            ],
          ),
      ],
    );
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '专辑'),
      body: onRefresh == null
          ? content
          : m3e_core.M3EPullToRefreshIndicator(
              onRefresh: onRefresh!,
              style: m3e_core.M3EPullToRefreshStyle(
                containerColor: scheme.surfaceContainerHigh,
                indicatorColor: scheme.primary,
              ),
              child: content,
            ),
    );
  }
}

class _ArtistTrackTile extends ConsumerWidget {
  const _ArtistTrackTile({required this.track});

  final rust.UiTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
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
