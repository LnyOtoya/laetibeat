import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_cover.dart';
import '../widgets/spotify_track_row.dart';

enum SpotifyCollectionKind { playlist, album }

class SpotifyCollectionPage extends ConsumerWidget {
  const SpotifyCollectionPage({
    super.key,
    required this.kind,
    required this.source,
    required this.id,
    required this.title,
    this.subtitle,
    this.coverUrl,
  });

  final SpotifyCollectionKind kind;
  final String source;
  final String id;
  final String title;
  final String? subtitle;
  final String? coverUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (source: source, id: id, limit: 500, offset: 0);
    final tracks = kind == SpotifyCollectionKind.playlist
        ? ref.watch(onlinePlaylistTracksPageProvider(key))
        : ref.watch(onlineAlbumTracksPageProvider(key));

    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: tracks.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: SpotifyTokens.green),
        ),
        error: (Object error, StackTrace? stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              '加载失败：$error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: SpotifyTokens.textSubdued),
            ),
          ),
        ),
        data: (List<rust.UiTrack> value) {
          return CustomScrollView(
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: _Header(
                  kindLabel: kind == SpotifyCollectionKind.playlist
                      ? '播放列表'
                      : '专辑',
                  title: title,
                  subtitle: subtitle,
                  coverUrl: coverUrl,
                  trackCount: value.length,
                  onPlay: value.isEmpty
                      ? null
                      : () => ref
                            .read(playerProvider.notifier)
                            .load(value, 0, source: title),
                ),
              ),
              if (value.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      '暂无歌曲',
                      style: TextStyle(color: SpotifyTokens.textSubdued),
                    ),
                  ),
                )
              else
                SliverList.builder(
                  itemCount: value.length,
                  itemBuilder: (BuildContext context, int index) {
                    return SpotifyTrackRow(
                      index: index,
                      track: value[index],
                      onTap: () => ref
                          .read(playerProvider.notifier)
                          .load(value, index, source: title),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.kindLabel,
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    required this.trackCount,
    required this.onPlay,
  });

  final String kindLabel;
  final String title;
  final String? subtitle;
  final String? coverUrl;
  final int trackCount;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          SpotifyCover(
            url: coverUrl,
            size: 192,
            borderRadius: SpotifyTokens.radiusBaseAll,
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  kindLabel,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: SpotifyTokens.textSubdued,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontSize: 48,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (subtitle?.trim().isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: SpotifyTokens.textSubdued,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text('$trackCount 首', style: theme.textTheme.bodySmall),
                const SizedBox(height: 16),
                IconButton(
                  tooltip: '播放全部',
                  onPressed: onPlay,
                  style: IconButton.styleFrom(
                    backgroundColor: SpotifyTokens.green,
                    foregroundColor: SpotifyTokens.black,
                    disabledBackgroundColor: SpotifyTokens.backgroundHighlight,
                    fixedSize: const Size(56, 56),
                  ),
                  icon: const Icon(Icons.play_arrow, size: 30),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
