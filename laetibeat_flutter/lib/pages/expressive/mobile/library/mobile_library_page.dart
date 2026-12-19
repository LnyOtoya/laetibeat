import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_mode.dart';
import '../../../../skins/expressive/design/design.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../features/online/online_image.dart';
import '../../../../features/stats/local_listen_footprint_provider.dart';
import '../../../../features/settings/appearance_color_settings.dart';
import '../../../../skins/expressive/design/theme/color_palette_settings.dart';
import '../mobile_navigation.dart';
import '../routes.dart';
import '../../../../features/library/library_refresh.dart';
import '../../../../features/library/library_source_filter.dart';
import 'mobile_library_subpages.dart';
import 'online/online_detail_pages.dart';
import 'online/online_fans_page.dart';
import 'online/online_follows_page.dart';
import 'online/online_level_page.dart';
import 'online/online_music_gene_page.dart';
import 'subsonic_songs_page.dart';
import 'online/online_widgets.dart';
import '../stats/online_listen_footprint_page.dart';

Future<void> _refreshOnlineLibrary(WidgetRef ref) async {
  await ref.read(onlineActionsProvider).clearCache();
  ref.invalidate(onlineUserProfileProvider);
  ref.invalidate(onlineLikedPlaylistProvider);
  ref.invalidate(onlineCreatedPlaylistsPageProvider);
  ref.invalidate(onlineCollectedPlaylistsPageProvider);
  ref.invalidate(onlineCollectedAlbumsPageProvider);
  await Future.wait<Object?>(<Future<Object?>>[
    ref.read(onlineUserProfileProvider.future),
    ref.read(onlineLikedPlaylistProvider.future),
    ref.read(onlineCreatedPlaylistsPageProvider((page: 1, limit: 30)).future),
    ref.read(onlineCollectedPlaylistsPageProvider((page: 1, limit: 30)).future),
    ref.read(onlineCollectedAlbumsPageProvider((page: 1, limit: 25)).future),
  ]);
}

/// 媒体库首页。
///
/// 只做内容入口，不再直接展示歌曲/专辑/艺术家列表。具体内容页保留原有
/// 布局，后续在各自页面内接入来源筛选。
class MobileLibraryPage extends ConsumerWidget {
  const MobileLibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    final appMode = ref.watch(appModeProvider);
    final localSegments = <_LibrarySegment>[
      _LibrarySegment(
        icon: M3EIcons.library_music,
        title: '歌曲',
        routeName: MobileRoutes.librarySongs,
        page: const MobileLibrarySongsPage(
          sourceFilter: LibrarySourceFilter.local,
          title: '歌曲',
        ),
      ),
      _LibrarySegment(
        icon: M3EIcons.person,
        title: '艺人',
        routeName: MobileRoutes.libraryArtists,
        page: const MobileLibraryArtistsPage(
          sourceFilter: LibrarySourceFilter.local,
        ),
      ),
      _LibrarySegment(
        icon: M3EIcons.queue_music,
        title: '歌单',
        routeName: MobileRoutes.libraryPlaylists,
        page: const MobileLibraryPlaylistsPage(
          sourceFilter: LibrarySourceFilter.local,
        ),
      ),
      _LibrarySegment(
        icon: M3EIcons.album,
        title: '专辑',
        routeName: MobileRoutes.libraryAlbums,
        page: const MobileLibraryAlbumsPage(
          sourceFilter: LibrarySourceFilter.local,
        ),
      ),
    ];

    final subsonicSegments = <_LibrarySegment>[
      _LibrarySegment(
        icon: M3EIcons.favorite,
        title: '私服歌曲',
        routeName: MobileRoutes.librarySongs,
        page: const SubsonicSongsPage(),
      ),
      _LibrarySegment(
        icon: M3EIcons.person,
        title: '艺人',
        routeName: MobileRoutes.libraryArtists,
        page: const MobileLibraryArtistsPage(
          sourceFilter: LibrarySourceFilter.navidrome,
        ),
      ),
      _LibrarySegment(
        icon: M3EIcons.queue_music,
        title: '歌单',
        routeName: MobileRoutes.libraryPlaylists,
        page: const MobileLibraryPlaylistsPage(
          sourceFilter: LibrarySourceFilter.navidrome,
        ),
      ),
      _LibrarySegment(
        icon: M3EIcons.album,
        title: '专辑',
        routeName: MobileRoutes.libraryAlbums,
        page: const MobileLibraryAlbumsPage(
          sourceFilter: LibrarySourceFilter.navidrome,
        ),
      ),
      _LibrarySegment(
        icon: M3EIcons.download,
        title: '已下载',
        routeName: MobileRoutes.libraryDownloads,
        page: const _LibraryPlaceholderPage(
          title: '已下载',
          message: '下载管理将在这里显示',
          icon: M3EIcons.download,
          showLayout: false,
        ),
      ),
    ];

    const onlineLiked = _LibrarySegment(
      icon: M3EIcons.favorite,
      title: '我喜欢的音乐',
      routeName: MobileRoutes.librarySongs,
      page: OnlineLikedSongsPage(),
    );
    const onlineDownloads = _LibrarySegment(
      icon: M3EIcons.download,
      title: '已下载',
      routeName: MobileRoutes.libraryDownloads,
      page: _LibraryPlaceholderPage(
        title: '已下载',
        message: '下载管理将在这里显示',
        icon: M3EIcons.download,
        showLayout: false,
      ),
    );
    const onlinePlaylistCreated = _LibrarySegment(
      icon: M3EIcons.queue_music,
      title: '创建的歌单',
      routeName: MobileRoutes.libraryPlaylists,
      page: OnlinePlaylistCollectionPage(title: '创建的歌单', kind: 'created'),
    );
    const onlinePlaylistCollected = _LibrarySegment(
      icon: M3EIcons.playlist_add,
      title: '收藏的歌单',
      routeName: MobileRoutes.libraryPlaylists,
      page: OnlinePlaylistCollectionPage(title: '收藏的歌单', kind: 'collected'),
    );
    const onlineAlbums = _LibrarySegment(
      icon: M3EIcons.album,
      title: '收藏的专辑',
      routeName: MobileRoutes.libraryAlbums,
      page: OnlineAlbumCollectionPage(),
    );

    final onlineMode = appMode.usesOnlineHost;
    final segments = switch (appMode) {
      AppMode.subsonic => subsonicSegments,
      AppMode.netease || AppMode.qq => const <_LibrarySegment>[],
      AppMode.local => localSegments,
    };
    final sectionTitle = switch (appMode) {
      AppMode.subsonic => '私服音乐',
      AppMode.local => '本地音乐',
      AppMode.netease || AppMode.qq => '我的音乐',
    };
    final sectionKey = ValueKey<String>('library_group_${appMode.id}');

    void openSegment(_LibrarySegment segment) {
      final page = segment.page;
      if (page == null) return;
      pushMobileRootPage(context, page, name: segment.routeName);
    }

    Widget buildSection(
      String title,
      Key key,
      List<_LibrarySegment> segments, {
      AppTextRole titleRole = AppTextRole.titleMedium,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppSectionHeader(
            title: title,
            titleRole: titleRole,
            padding: const EdgeInsets.only(
              top: AppSpacing.sm,
              bottom: AppSpacing.xs,
            ),
          ),
          _LibrarySegmentedList(
            key: key,
            segments: segments,
            onOpen: openSegment,
          ),
        ],
      );
    }

    final libraryList = ListView(
      controller: ref.watch(mobileLibraryScrollControllerProvider),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        top: onlineMode ? AppSpacing.xl : AppSpacing.sm,
        bottom: AppSpacing.lg + bottomInset,
      ),
      children: <Widget>[
        if (onlineMode) ...<Widget>[
          const _OnlineUserProfileCard(),
          const SizedBox(height: AppSpacing.xl),
          _OnlineLibraryQuickRow(
            onLiked: () => openSegment(onlineLiked),
            onDownloads: () => openSegment(onlineDownloads),
          ),
          const SizedBox(height: AppSpacing.xl),
          buildSection(
            '歌单',
            const ValueKey<String>('library_group_playlists'),
            const <_LibrarySegment>[
              onlinePlaylistCreated,
              onlinePlaylistCollected,
            ],
            titleRole: AppTextRole.titleLarge,
          ),
          const SizedBox(height: AppSpacing.lg),
          buildSection(
            '专辑',
            const ValueKey<String>('library_group_albums'),
            const <_LibrarySegment>[onlineAlbums],
            titleRole: AppTextRole.titleLarge,
          ),
        ] else ...<Widget>[buildSection(sectionTitle, sectionKey, segments)],
      ],
    );

    return AppScaffold(
      background: AppSurfaceLevel.base,
      safeArea: false,
      appBar: AppPageBar.tab(
        title: l10n.libraryTitle,
        backgroundColor: scheme.surfaceContainerHigh,
        actionsBuilder: (bool _) => mobileTabBarActions(context),
      ),
      body: onlineMode
          ? m3e_core.M3EPullToRefreshIndicator(
              onRefresh: () => _refreshOnlineLibrary(ref),
              onError: (Object error, StackTrace stack) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('刷新失败：$error')));
              },
              style: m3e_core.M3EPullToRefreshStyle(
                containerColor: scheme.surfaceContainerHigh,
                indicatorColor: scheme.primary,
              ),
              child: libraryList,
            )
          : m3e_core.M3EPullToRefreshIndicator(
              onRefresh: () =>
                  ref.read(libraryRefreshServiceProvider).refresh(),
              onError: (Object error, StackTrace stack) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('刷新失败：$error')));
              },
              style: m3e_core.M3EPullToRefreshStyle(
                containerColor: scheme.surfaceContainerHigh,
                indicatorColor: scheme.primary,
              ),
              child: libraryList,
            ),
    );
  }
}

/// 网易云媒体库顶部的两个快捷入口：我喜欢的音乐 + 已下载占位。
class _OnlineLibraryQuickRow extends StatelessWidget {
  const _OnlineLibraryQuickRow({
    required this.onLiked,
    required this.onDownloads,
  });

  final VoidCallback onLiked;
  final VoidCallback onDownloads;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    return SizedBox(
      height: 104,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            flex: 2,
            child: _OnlineQuickEntry(
              icon: M3EIcons.favorite,
              title: '我喜欢的音乐',
              subtitle: '你收藏的歌曲',
              background: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
              iconBackground: scheme.primary,
              iconForeground: scheme.onPrimary,
              onTap: onLiked,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 1,
            child: _OnlineQuickEntry(
              icon: M3EIcons.download,
              title: '已下载',
              subtitle: '入口占位',
              background: scheme.surfaceContainerHigh,
              foreground: scheme.onSurface,
              iconBackground: scheme.surfaceContainerHighest,
              iconForeground: scheme.onSurfaceVariant,
              onTap: onDownloads,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnlineQuickEntry extends StatelessWidget {
  const _OnlineQuickEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.foreground,
    required this.iconBackground,
    required this.iconForeground,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color background;
  final Color foreground;
  final Color iconBackground;
  final Color iconForeground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: background,
      expanded: true,
      borderRadius: BorderRadius.circular(AppRadii.xl),
      padding: const EdgeInsets.all(AppSpacing.md),
      onPressed: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          M3EShapeContainer.cookie12Sided(
            width: 36,
            height: 36,
            child: ColoredBox(
              color: iconBackground,
              child: Icon(icon, size: 20, color: iconForeground),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.titleSmall.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.bodySmall.copyWith(
                  color: foreground.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OnlineUserProfileCard extends ConsumerWidget {
  const _OnlineUserProfileCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(onlineUserProfileProvider);
    return profile.when(
      loading: () => const _ProfileSurface(
        child: SizedBox(
          height: 160,
          child: Center(
            child: M3ELoadingIndicator(
              variant: M3ELoadingIndicatorVariant.contained,
            ),
          ),
        ),
      ),
      error: (Object error, StackTrace? stack) => _ProfileSurface(
        child: Row(
          children: <Widget>[
            Icon(
              M3EIcons.lock,
              color: M3ETheme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '无法获取网易云账号信息',
                style: M3ETheme.of(context).typeScale.bodyMedium,
              ),
            ),
            M3EButton(
              style: M3EButtonStyle.tonal,
              size: M3EButtonSize.sm,
              label: const Text('重试'),
              onPressed: () => ref.invalidate(onlineUserProfileProvider),
            ),
          ],
        ),
      ),
      data: (OnlineUserProfile value) =>
          _OnlineUserProfileContent(profile: value),
    );
  }
}

class _ProfileSurface extends StatelessWidget {
  const _ProfileSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      level: AppSurfaceLevel.container,
      borderRadius: AppRadii.xlAll,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: child,
    );
  }
}

class _OnlineUserProfileContent extends ConsumerWidget {
  const _OnlineUserProfileContent({required this.profile});

  final OnlineUserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final mode = ref.watch(appModeProvider);
    final source = mode.hostId ?? 'netease';
    final isQq = source == 'qq';
    final activeMemberships = profile.activeMemberships;
    final chips = activeMemberships.isEmpty
        ? <Widget>[
            M3EChip(
              label: isQq && profile.accountType.trim().isNotEmpty
                  ? profile.accountType.trim()
                  : '普通用户',
              type: M3EChipType.assist,
            ),
          ]
        : <Widget>[
            for (final membership in activeMemberships)
              _membershipChip(membership),
          ];
    final localListenSeconds = isQq
        ? ref.watch(localListenTotalSecondsProvider('qq')).value
        : null;
    final listenHours = (localListenSeconds ?? profile.listenSeconds) ~/ 3600;
    final signature = profile.signature.trim();
    final blockScheme = isQq
        ? _profileAvatarScheme(ref, scheme, profile.avatarUrl)
        : scheme;
    final gender = profile.gender.trim();
    final constellation = profile.constellation.trim();
    final location = profile.location.trim();
    final bodySmall = theme.typeScale.bodySmall;
    final textScaler = MediaQuery.textScalerOf(context);
    final signatureLineHeight =
        textScaler.scale(bodySmall.fontSize ?? 12) * (bodySmall.height ?? 1.4);

    return _ProfileSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 96,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: chips,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    M3EShapeContainer.cookie12Sided(
                      width: 80,
                      height: 80,
                      child: OnlineCover(url: profile.avatarUrl, size: 80),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      profile.nickname.isEmpty
                          ? '${onlineSourceLabel(source)}用户'
                          : profile.nickname,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.titleLarge.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (!isQq)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: signatureLineHeight * 3,
                        ),
                        child: Text(
                          signature.isEmpty ? ' ' : signature,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: bodySmall.copyWith(color: scheme.onSurface),
                        ),
                      )
                    else if (signature.isNotEmpty)
                      Text(
                        signature,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: bodySmall.copyWith(color: scheme.onSurface),
                      ),
                    if (isQq) ...<Widget>[
                      if (gender.isNotEmpty ||
                          constellation.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: <Widget>[
                            if (gender.isNotEmpty && gender != '未知')
                              _ProfileMetaBlock(
                                label: gender,
                                background: blockScheme.secondaryContainer,
                                foreground: blockScheme.onSecondaryContainer,
                              ),
                            if (constellation.isNotEmpty)
                              _ProfileMetaBlock(
                                label: constellation,
                                background: blockScheme.tertiaryContainer,
                                foreground: blockScheme.onTertiaryContainer,
                              ),
                          ],
                        ),
                      ],
                      if (location.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.xs),
                        _ProfileMetaBlock(
                          label: 'IP属地：$location',
                          background: blockScheme.primaryContainer,
                          foreground: blockScheme.onPrimaryContainer,
                          large: true,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          M3EButtonGroup(
            type: M3EButtonGroupType.connected,
            shape: M3EButtonShape.round,
            size: M3EButtonSize.sm,
            style: M3EButtonStyle.tonal,
            overflow: M3EButtonGroupOverflow.scroll,
            actions: <M3EButtonGroupAction>[
              M3EButtonGroupAction(
                icon: const Icon(M3EIcons.person),
                label: Text(_compactCount(profile.follows)),
                tooltip: '关注',
                semanticLabel: '${profile.follows} 关注',
              ),
              M3EButtonGroupAction(
                icon: const Icon(M3EIcons.favorite),
                label: Text(_compactCount(profile.followeds)),
                tooltip: '粉丝',
                semanticLabel: '${profile.followeds} 粉丝',
              ),
              if (isQq)
                const M3EButtonGroupAction(
                  icon: Icon(M3EIcons.fingerprint),
                  tooltip: '音乐基因',
                  semanticLabel: '音乐基因',
                )
              else
                M3EButtonGroupAction(
                  icon: const Icon(M3EIcons.star),
                  label: Text('${profile.level}'),
                  tooltip: '等级',
                  semanticLabel: '等级 ${profile.level}',
                ),
              M3EButtonGroupAction(
                icon: const Icon(M3EIcons.bar_chart),
                label: Text('$listenHours'),
                tooltip: '听歌时长',
                semanticLabel: '$listenHours 小时',
              ),
            ],
            onSelectedIndexChanged: (int? index) {
              if (index == null) return;
              switch (index) {
                case 0:
                  pushMobileRootPage(
                    context,
                    const OnlineFollowsPage(),
                    name: MobileRoutes.libraryArtists,
                  );
                case 1:
                  pushMobileRootPage(
                    context,
                    OnlineFansPage(
                      uid: profile.uid.toString(),
                      total: profile.followeds,
                    ),
                    name: MobileRoutes.libraryArtists,
                  );
                case 2:
                  pushMobileRootPage(
                    context,
                    isQq
                        ? const OnlineMusicGenePage()
                        : const OnlineLevelPage(),
                    name: MobileRoutes.libraryArtists,
                  );
                case 3:
                  pushMobileRootPage(
                    context,
                    const OnlineListenFootprintPage(),
                    name: MobileRoutes.stats,
                  );
              }
            },
          ),
        ],
      ),
    );
  }

  static String _compactCount(int value) {
    if (value >= 100000000) {
      return '${(value / 100000000).toStringAsFixed(1)}亿';
    }
    if (value >= 10000) {
      return '${(value / 10000).toStringAsFixed(1)}万';
    }
    return '$value';
  }
}

Widget _membershipChip(OnlineMembership membership) {
  final chip = M3EChip(label: membership.label, type: M3EChipType.assist);
  if (membership.expiresAt <= 0) return chip;
  final expires = DateTime.fromMillisecondsSinceEpoch(membership.expiresAt);
  final date =
      '${expires.year}-${expires.month.toString().padLeft(2, '0')}-${expires.day.toString().padLeft(2, '0')}';
  return Tooltip(message: '到期时间 $date', child: chip);
}

M3EColorScheme _profileAvatarScheme(
  WidgetRef ref,
  M3EColorScheme fallback,
  String avatarUrl,
) {
  final url = avatarUrl.trim();
  if (url.isEmpty) return fallback;
  final seed = ref.watch(onlineCoverColorProvider(url)).value;
  if (seed == null) return fallback;
  final paletteStyle = ref.watch(colorPaletteStyleProvider);
  final intensity = ref.watch(appThemeIntensityProvider);
  final themed = MaterialYouColorScheme.fromSeed(
    seed,
    brightness: fallback.brightness,
    variant:
        paletteStyle.variant ??
        MaterialYouColorScheme.artworkVariantForSeed(seed),
    contrastLevel: intensity.contrastLevel,
    chromaMultiplier: intensity.chromaMultiplier,
  );
  final expressive = MaterialYouColorScheme.expressiveSurfaces(themed);
  return ref.watch(amoledThemeProvider)
      ? MaterialYouColorScheme.amoledSurfaces(expressive)
      : expressive;
}

class _ProfileMetaBlock extends StatelessWidget {
  const _ProfileMetaBlock({
    required this.label,
    required this.background,
    required this.foreground,
    this.large = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final style =
        (large ? theme.typeScale.bodyMedium : theme.typeScale.labelMedium)
            .copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
              height: 1.25,
            );
    if (large) {
      return M3EShapeContainer(
        kind: M3EShapeKind.square,
        color: background,
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Text(
            label,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      );
    }
    return M3EShapeContainer(
      kind: M3EShapeKind.pill,
      color: background,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Text(label, style: style),
      ),
    );
  }
}

class _LibrarySegment {
  const _LibrarySegment({
    required this.icon,
    required this.title,
    required this.routeName,
    this.page,
  });

  final IconData icon;
  final String title;
  final String routeName;
  final Widget? page;

  bool get enabled => page != null;
}

class _LibrarySegmentedList extends StatelessWidget {
  const _LibrarySegmentedList({
    super.key,
    required this.segments,
    required this.onOpen,
  });

  final List<_LibrarySegment> segments;
  final ValueChanged<_LibrarySegment> onOpen;

  @override
  Widget build(BuildContext context) {
    return m3e_core.M3ESegmentedList.builder(
      itemCount: segments.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      listPadding: EdgeInsets.zero,
      isEnabled: (int index) => segments[index].enabled,
      onTap: (int index) => onOpen(segments[index]),
      semanticLabelBuilder: (int index) => segments[index].title,
      decoration: const m3e_core.M3ESegmentedListDecoration(
        outerRadius: 24.0,
        innerRadius: 12.0,
        pressedRadius: 8.0,
        pressedScale: 0.98,
        hoveredRadius: 16.0,
        gap: 2.0,
        padding: EdgeInsets.all(4.0),
        // 页面壳已经应用 16dp page gutter；这里不再叠加横向 margin，
        // 保证列表距屏幕两侧正好是 AppSpacing.lg。
        margin: EdgeInsets.symmetric(
          horizontal: AppSpacing.none,
          vertical: 5.0,
        ),
      ),
      itemBuilder: (BuildContext context, int index) {
        final segment = segments[index];
        return m3e_core.M3EListItem(
          enabled: segment.enabled,
          minHeight: 48,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Icon(segment.icon, size: 20),
          headline: Text(
            segment.title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          trailing: segment.enabled
              ? const Icon(M3EIcons.chevron_right, size: 20)
              : null,
        );
      },
    );
  }
}

class _LibraryPlaceholderPage extends StatelessWidget {
  const _LibraryPlaceholderPage({
    required this.title,
    required this.message,
    required this.icon,
    this.showLayout = true,
  });

  final String title;
  final String message;
  final IconData icon;

  /// 列表类入口显示禁用的布局按钮；已下载这类非列表页隐藏。
  final bool showLayout;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppPageBar.subpage(
        title: title,
        onSearch: () => openMobileSearch(context),
        showLayout: showLayout,
      ),
      body: AppEmptyState(title: title, message: message, icon: icon),
    );
  }
}
