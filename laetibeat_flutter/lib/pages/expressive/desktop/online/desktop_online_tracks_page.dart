import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../widgets/online_cover.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';

enum DesktopOnlineCollectionKind { playlist, album }

/// 桌面在线歌单 / 专辑详情。
///
/// 作为内容区嵌套 Navigator 的一层，保留左侧栏和右侧播放器 Dock。
class DesktopOnlineTracksPage extends ConsumerWidget {
  const DesktopOnlineTracksPage({
    super.key,
    required this.kind,
    required this.source,
    required this.id,
    required this.title,
    this.subtitle,
    this.coverUrl,
  });

  final DesktopOnlineCollectionKind kind;
  final String source;
  final String id;
  final String title;
  final String? subtitle;
  final String? coverUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final key = (source: source, id: id, limit: 500, offset: 0);
    final tracks = kind == DesktopOnlineCollectionKind.playlist
        ? ref.watch(onlinePlaylistTracksPageProvider(key))
        : ref.watch(onlineAlbumTracksPageProvider(key));
    final loadedTracks = tracks.value ?? const <rust.UiTrack>[];

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Header(
            title: title,
            subtitle: subtitle,
            coverUrl: coverUrl,
            tracks: loadedTracks,
            onBack: () => Navigator.of(context).maybePop(),
            onPlayAll: loadedTracks.isEmpty
                ? null
                : () => ref
                      .read(playerProvider.notifier)
                      .load(loadedTracks, 0, source: title),
          ),
          Expanded(
            child: tracks.when(
              loading: () => const Center(
                child: M3ELoadingIndicator(
                  variant: M3ELoadingIndicatorVariant.contained,
                ),
              ),
              error: (Object error, StackTrace? stack) => Center(
                child: Padding(
                  padding: EdgeInsets.all(theme.spacing.xl),
                  child: Text(
                    '加载失败：$error',
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (List<rust.UiTrack> value) {
                if (value.isEmpty) {
                  return Center(
                    child: Text(
                      '暂无歌曲',
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                return _TrackList(
                  tracks: value,
                  onPlay: (index) => ref
                      .read(playerProvider.notifier)
                      .load(value, index, source: title),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    required this.tracks,
    required this.onBack,
    required this.onPlayAll,
  });

  final String title;
  final String? subtitle;
  final String? coverUrl;
  final List<rust.UiTrack> tracks;
  final VoidCallback onBack;
  final VoidCallback? onPlayAll;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Padding(
        padding: EdgeInsets.all(theme.spacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            M3EIconButton(
              size: M3EIconButtonSize.sm,
              icon: const Icon(M3EIcons.arrow_back),
              tooltip: '返回',
              onPressed: onBack,
            ),
            SizedBox(width: theme.spacing.md),
            OnlineCover(
              url: coverUrl,
              size: 120,
              borderRadius: BorderRadius.circular(16),
            ),
            SizedBox(width: theme.spacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.headlineMedium.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null &&
                      subtitle!.trim().isNotEmpty) ...<Widget>[
                    SizedBox(height: theme.spacing.xs),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  SizedBox(height: theme.spacing.sm),
                  Text(
                    tracks.isEmpty ? '正在加载歌曲…' : '${tracks.length} 首',
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (onPlayAll != null) ...<Widget>[
                    SizedBox(height: theme.spacing.md),
                    M3EButton(
                      label: const Text('播放全部'),
                      style: M3EButtonStyle.filled,
                      size: M3EButtonSize.sm,
                      onPressed: onPlayAll,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackList extends StatelessWidget {
  const _TrackList({required this.tracks, required this.onPlay});

  final List<rust.UiTrack> tracks;
  final ValueChanged<int> onPlay;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: EdgeInsets.symmetric(vertical: 4),
      itemCount: tracks.length,
      itemBuilder: (BuildContext context, int index) {
        final track = tracks[index];
        return M3EListItem(
          onTap: () => onPlay(index),
          leading: SizedBox(
            width: 28,
            child: Text(
              '${index + 1}',
              textAlign: TextAlign.center,
              style: M3ETheme.of(context).typeScale.bodySmall.copyWith(
                color: M3ETheme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          headline: track.title,
          supportingText: track.artist,
          trailingText: track.duration,
        );
      },
    );
  }
}
