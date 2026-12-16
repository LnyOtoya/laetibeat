import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../widgets/online_cover.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../desktop_navigation.dart';
import '../shell/desktop_shell_controller.dart';
import 'desktop_online_tracks_page.dart';

/// 网易云模式的桌面首页。
class DesktopNeteaseHomePage extends ConsumerWidget {
  const DesktopNeteaseHomePage({super.key});

  static const String _source = 'netease';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statuses = ref.watch(onlinePlatformStatusesProvider);

    return statuses.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (Object error, StackTrace? stack) => _StatusMessage(
        icon: M3EIcons.cloud_off,
        title: '无法获取登录状态',
        message: '$error',
        onRetry: () => ref.invalidate(onlinePlatformStatusesProvider),
      ),
      data: (List<rust_online.UiOnlinePlatformStatus> list) {
        if (!onlineHasCookie(list, _source)) {
          return _LoginPrompt(
            onOpenSettings: () => ref
                .read(desktopShellProvider.notifier)
                .selectDestination(DesktopDestination.settings),
          );
        }
        return const _HomeContent();
      },
    );
  }
}

class _LoginPrompt extends StatelessWidget {
  const _LoginPrompt({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: EdgeInsets.all(theme.spacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              M3EShapeContainer.circle(
                width: 72,
                height: 72,
                color: scheme.primaryContainer,
                child: Icon(
                  M3EIcons.login,
                  size: 32,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              SizedBox(height: theme.spacing.lg),
              Text('需要登录网易云', style: theme.typeScale.titleLarge),
              SizedBox(height: theme.spacing.sm),
              Text(
                '登录后即可显示首页推荐、最近播放和你的播放列表。',
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: theme.spacing.lg),
              M3EButton(
                label: const Text('打开设置'),
                style: M3EButtonStyle.filled,
                onPressed: onOpenSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeContent extends ConsumerWidget {
  const _HomeContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final feed = ref.watch(
      onlineHomeFeedProvider((source: DesktopNeteaseHomePage._source)),
    );
    final blocks = _visibleBlocks(feed.value?.blocks);

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          theme.spacing.lg,
          theme.spacing.lg,
          theme.spacing.lg,
          theme.spacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '网易云音乐',
                        style: theme.typeScale.headlineMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: theme.spacing.xs),
                      Text(
                        '今日推荐与为你准备的内容',
                        style: theme.typeScale.bodyMedium.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                M3EIconButton(
                  size: M3EIconButtonSize.sm,
                  icon: const Icon(M3EIcons.refresh),
                  tooltip: '刷新首页',
                  onPressed: () {
                    ref.invalidate(onlineDailySongsProvider);
                    ref.invalidate(onlineHomeFeedProvider);
                  },
                ),
              ],
            ),
            SizedBox(height: theme.spacing.xl),
            const _DailySection(),
            if (blocks.isNotEmpty) ...<Widget>[
              SizedBox(height: theme.spacing.xl),
              for (var index = 0; index < blocks.length; index++) ...<Widget>[
                _HomeBlockSection(block: blocks[index]),
                if (index < blocks.length - 1)
                  SizedBox(height: theme.spacing.xl),
              ],
            ],
          ],
        ),
      ),
    );
  }

  static List<rust_online.UiOnlineHomeBlock> _visibleBlocks(
    List<rust_online.UiOnlineHomeBlock>? blocks,
  ) {
    if (blocks == null) return const <rust_online.UiOnlineHomeBlock>[];
    const hiddenCodes = <String>{
      'HOMEPAGE_BANNER',
      'HOMEPAGE_BLOCK_OLD_DRAGON_BALL',
      'HOMEPAGE_PODCAST24',
      'HOMEPAGE_BLOCK_STYLE_RCMD',
      'HOMEPAGE_BLOCK_MGC_PLAYLIST',
      'HOMEPAGE_MUSIC_PODCAST_RCMD_BLOCK',
      'HOMPAGE_BLOCK_VIP_RCMD',
      'HOMEPAGE_BLOCK_OFFICIAL_PLAYLIST',
      'HOMEPAGE_BLOCK_YUNCUN_PRODUCED',
      'HOMEPAGE_BLOCK_VIDEO_PLAYLIST',
      'HOMEPAGE_BLOCK_NEW_HOT_COMMENT',
      'HOMEPAGE_BLOCK_NEW_ALBUM_NEW_SONG',
      'HOMEPAGE_BLOCK_HOT_TOPIC',
      'HOMEPAGE_BLOCK_TAILORED_SONG',
    };
    return blocks
        .where(
          (block) =>
              !hiddenCodes.contains(block.code) &&
              block.title.trim().isNotEmpty &&
              block.items.any((item) => item.kind != 'song'),
        )
        .toList(growable: false);
  }
}

class _DailySection extends ConsumerWidget {
  const _DailySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final tracks = ref.watch(onlineDailySongsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SectionHeader(
          title: '今日推荐',
          subtitle: '根据你的口味推荐',
          trailing: tracks.value == null || tracks.value!.isEmpty
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    M3EButton(
                      label: const Text('随机播放'),
                      style: M3EButtonStyle.tonal,
                      size: M3EButtonSize.sm,
                      onPressed: () => ref
                          .read(playerProvider.notifier)
                          .playShuffled(tracks.value!, source: '今日推荐'),
                    ),
                    SizedBox(width: theme.spacing.xs),
                    M3EButton(
                      label: const Text('播放全部'),
                      style: M3EButtonStyle.filled,
                      size: M3EButtonSize.sm,
                      onPressed: () => ref
                          .read(playerProvider.notifier)
                          .load(tracks.value!, 0, source: '今日推荐'),
                    ),
                  ],
                ),
        ),
        SizedBox(height: theme.spacing.md),
        tracks.when(
          loading: () => const SizedBox(
            height: 180,
            child: Center(
              child: M3ELoadingIndicator(
                variant: M3ELoadingIndicatorVariant.contained,
              ),
            ),
          ),
          error: (Object error, StackTrace? stack) => _InlineMessage(
            message: '今日推荐加载失败：$error',
            onRetry: () => ref.invalidate(onlineDailySongsProvider),
          ),
          data: (List<rust.UiTrack> value) {
            if (value.isEmpty) {
              return const _InlineMessage(message: '今天还没有推荐歌曲');
            }
            final visible = value.take(12).toList(growable: false);
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 190,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.76,
              ),
              itemCount: visible.length,
              itemBuilder: (BuildContext context, int index) {
                final track = visible[index];
                return _DailyTrackCard(
                  track: track,
                  onTap: () => ref
                      .read(playerProvider.notifier)
                      .load(visible, index, source: '今日推荐'),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _DailyTrackCard extends StatelessWidget {
  const _DailyTrackCard({required this.track, required this.onTap});

  final rust.UiTrack track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return OnlineCover(
                  url: track.coverId,
                  size: constraints.maxWidth,
                  borderRadius: BorderRadius.zero,
                );
              },
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                theme.spacing.sm,
                theme.spacing.xs,
                theme.spacing.sm,
                theme.spacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeBlockSection extends StatelessWidget {
  const _HomeBlockSection({required this.block});

  final rust_online.UiOnlineHomeBlock block;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final cards = block.items
        .where((item) => item.kind != 'song')
        .toList(growable: false);
    if (cards.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SectionHeader(title: block.title, subtitle: '为你推荐'),
        SizedBox(height: theme.spacing.md),
        SizedBox(
          height: 224,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cards.length,
            separatorBuilder: (_, _) => SizedBox(width: theme.spacing.md),
            itemBuilder: (BuildContext context, int index) {
              return _HomeBlockCard(item: cards[index]);
            },
          ),
        ),
      ],
    );
  }
}

class _HomeBlockCard extends StatelessWidget {
  const _HomeBlockCard({required this.item});

  final rust_online.UiOnlineHomeItem item;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final meta = _cardMeta(item);

    return SizedBox(
      width: 156,
      child: M3ECard(
        variant: M3ECardVariant.filled,
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        padding: EdgeInsets.zero,
        onPressed: () => _open(context, item),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return OnlineCover(
                    url: item.coverUrl,
                    size: constraints.maxWidth,
                    borderRadius: BorderRadius.zero,
                  );
                },
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  theme.spacing.sm,
                  theme.spacing.xs,
                  theme.spacing.sm,
                  theme.spacing.xs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (meta.isNotEmpty) ...<Widget>[
                      SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.bodySmall.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, rust_online.UiOnlineHomeItem item) {
    if (item.id.isEmpty) return;
    final kind = switch (item.kind) {
      'list' => DesktopOnlineCollectionKind.playlist,
      'album' || 'digitalAlbum' => DesktopOnlineCollectionKind.album,
      _ => null,
    };
    if (kind == null) {
      M3ESnackbar.show(context, message: '该内容类型暂未接入桌面详情');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DesktopOnlineTracksPage(
          kind: kind,
          source: item.source,
          id: item.id,
          title: item.title,
          subtitle: item.artists,
          coverUrl: item.coverUrl,
        ),
      ),
    );
  }

  static String _cardMeta(rust_online.UiOnlineHomeItem item) {
    final parts = <String>[];
    if (item.trackCount > 0) parts.add('${item.trackCount} 首');
    if (parts.isEmpty && item.artists.trim().isNotEmpty) {
      return item.artists.trim();
    }
    return parts.join(' · ');
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: theme.typeScale.titleLarge.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null && subtitle!.trim().isNotEmpty) ...<Widget>[
                SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: EdgeInsets.all(theme.spacing.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Icon(M3EIcons.info, color: scheme.onSurfaceVariant),
          SizedBox(width: theme.spacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.typeScale.bodyMedium.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (onRetry != null)
            M3EButton(
              label: const Text('重试'),
              style: M3EButtonStyle.tonal,
              size: M3EButtonSize.sm,
              onPressed: onRetry,
            ),
        ],
      ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: EdgeInsets.all(theme.spacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 40, color: scheme.onSurfaceVariant),
              SizedBox(height: theme.spacing.md),
              Text(title, style: theme.typeScale.titleMedium),
              SizedBox(height: theme.spacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.typeScale.bodySmall.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              SizedBox(height: theme.spacing.lg),
              M3EButton(
                label: const Text('重试'),
                style: M3EButtonStyle.filled,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
