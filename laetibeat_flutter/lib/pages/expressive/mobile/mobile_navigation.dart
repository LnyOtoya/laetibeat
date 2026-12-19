import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_destination.dart';
import '../../../app/app_mode.dart';
import '../../../skins/expressive/design/design.dart';
import '../../../features/player/player_provider.dart';
import '../../../features/online/online_provider.dart';
import '../../../features/stats/local_listen_footprint_provider.dart';
import 'library/online/online_detail_pages.dart';
import 'library/online/online_widgets.dart';
import 'routes.dart';

final mobileSelectedDestinationProvider =
    NotifierProvider<MobileSelectedDestinationNotifier, AppDestination>(
      MobileSelectedDestinationNotifier.new,
    );

class MobileSelectedDestinationNotifier extends Notifier<AppDestination> {
  AppDestination _previous = AppDestination.home;

  /// 进入搜索 tab 前的一级目的地，用于搜索页返回。
  AppDestination get previous => _previous;

  @override
  AppDestination build() => ref.read(appModeProvider).mobileInitialDestination;

  void select(AppDestination destination) {
    if (state == destination) return;
    _previous = state;
    state = destination;
  }
}

/// 请求搜索页聚焦搜索框。每次自增触发一次焦点请求。
class MobileSearchFocusRequestNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void request() => state++;
}

final mobileSearchFocusRequestProvider =
    NotifierProvider<MobileSearchFocusRequestNotifier, int>(
      MobileSearchFocusRequestNotifier.new,
    );

/// 首页一级页面的滚动控制器，供重复点击首页 tab 时回到顶部。
final mobileHomeScrollControllerProvider = Provider<ScrollController>((ref) {
  final controller = ScrollController();
  ref.onDispose(controller.dispose);
  return controller;
});

/// 媒体库一级页面的滚动控制器，供重复点击媒体库 tab 时回到顶部。
final mobileLibraryScrollControllerProvider = Provider<ScrollController>((ref) {
  final controller = ScrollController();
  ref.onDispose(controller.dispose);
  return controller;
});

/// 移动端唯一的页面 Navigator。
///
/// Shell 是它外层的持久 UI；Tab 选择由 [mobileSelectedDestinationProvider]
/// 管理，所有详情页、设置页和播放器页面都进入这条路由栈。
final GlobalKey<NavigatorState> mobileRootNavigatorKey =
    GlobalKey<NavigatorState>();

/// 当前最上层的移动端路由名，供外层 Shell 决定底部导航是否显示。
final ValueNotifier<String?> mobileCurrentRouteName = ValueNotifier<String?>(
  MobileRoutes.home,
);

/// 打开搜索一级目的地。
///
/// 二级页顶部栏的搜索动作统一走这里：先回到 Shell 根路由，再选中搜索
/// 目的地；搜索不再是 push 出来的页面。
void openMobileSearch(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  final navigator = mobileRootNavigatorKey.currentState;
  if (navigator != null && navigator.canPop()) {
    navigator.popUntil((Route<dynamic> route) => route.isFirst);
  }
  container
      .read(mobileSelectedDestinationProvider.notifier)
      .select(AppDestination.search);
  container.read(mobileSearchFocusRequestProvider.notifier).request();
}

/// 一级页面折叠 AppBar 的公共动作：最近 / 统计 / 一起听 / 设置。
List<Widget> mobileTabBarActions(BuildContext context) {
  return <Widget>[
    M3EIconButton(
      key: const ValueKey<String>('tab-recent'),
      variant: M3EIconButtonVariant.standard,
      icon: const Icon(M3EIcons.history),
      tooltip: '最近播放',
      onPressed: () => pushMobileRootPage(
        context,
        const MobileRecentPage(),
        name: MobileRoutes.recent,
      ),
    ),
    M3EIconButton(
      key: const ValueKey<String>('tab-settings'),
      variant: M3EIconButtonVariant.standard,
      icon: const Icon(M3EIcons.settings),
      tooltip: '设置',
      onPressed: () =>
          _mobileRootNavigator(context).pushNamed(MobileRoutes.settings),
    ),
  ];
}

class MobileRecentPage extends ConsumerWidget {
  const MobileRecentPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final mode = ref.watch(appModeProvider);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.subpage(
        title: '最近播放',
        onSearch: () => openMobileSearch(context),
        showLayout: false,
        backgroundColor: scheme.surface,
        actions: <Widget>[
          if (mode == AppMode.netease || mode == AppMode.qq)
            M3EIconButton(
              variant: M3EIconButtonVariant.standard,
              size: M3EIconButtonSize.sm,
              icon: const Icon(M3EIcons.refresh),
              tooltip: '刷新',
              onPressed: () {
                if (mode == AppMode.netease) {
                  ref.invalidate(onlineNeteaseRecentSongsProvider);
                  ref.invalidate(onlineNeteaseRecentPlaylistsProvider);
                  ref.invalidate(onlineNeteaseRecentAlbumsProvider);
                } else {
                  ref.invalidate(localRecentTracksProvider);
                }
              },
            ),
          M3EIconButton(
            variant: M3EIconButtonVariant.standard,
            size: M3EIconButtonSize.sm,
            icon: const Icon(M3EIcons.search),
            tooltip: '搜索',
            onPressed: () => openMobileSearch(context),
          ),
        ],
      ),
      body: switch (mode) {
        AppMode.netease => const _NeteaseRecentBody(),
        AppMode.qq => const _QqRecentBody(),
        _ => Center(child: Text('${mode.label}最近播放暂未接入')),
      },
    );
  }
}

enum _RecentKind { songs, playlists, albums }

class _NeteaseRecentBody extends ConsumerStatefulWidget {
  const _NeteaseRecentBody();

  @override
  ConsumerState<_NeteaseRecentBody> createState() => _NeteaseRecentBodyState();
}

class _NeteaseRecentBodyState extends ConsumerState<_NeteaseRecentBody> {
  _RecentKind _kind = _RecentKind.songs;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: M3EButtonGroup(
            type: M3EButtonGroupType.connected,
            shape: M3EButtonShape.round,
            size: M3EButtonSize.sm,
            style: M3EButtonStyle.tonal,
            selectedIndex: _kind.index,
            onSelectedIndexChanged: (int? index) {
              if (index == null) return;
              setState(() => _kind = _RecentKind.values[index]);
            },
            actions: const <M3EButtonGroupAction>[
              M3EButtonGroupAction(label: Text('歌曲')),
              M3EButtonGroupAction(label: Text('歌单')),
              M3EButtonGroupAction(label: Text('专辑')),
            ],
          ),
        ),
        Expanded(
          child: switch (_kind) {
            _RecentKind.songs => _RecentSongsList(),
            _RecentKind.playlists => _RecentPlaylistsList(),
            _RecentKind.albums => _RecentAlbumsList(),
          },
        ),
      ],
    );
  }
}

class _QqRecentBody extends ConsumerWidget {
  const _QqRecentBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(
      localRecentTracksProvider((source: 'qq', limit: 100)),
    );
    return songs.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (error, _) => _RecentError(
        message: 'QQ 音乐最近播放加载失败',
        detail: error.toString(),
        onRetry: () => ref.invalidate(localRecentTracksProvider),
      ),
      data: (tracks) {
        if (tracks.isEmpty) {
          return const _RecentEmpty(message: 'QQ 音乐暂无最近播放歌曲');
        }
        return m3e_core.M3ESegmentedList.builder(
          itemCount: tracks.length,
          listPadding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          onTap: (int index) => ref
              .read(playerProvider.notifier)
              .load(tracks, index, source: 'QQ 最近播放'),
          decoration: _recentListDecoration,
          itemBuilder: (BuildContext context, int index) {
            final track = tracks[index];
            return m3e_core.M3EListItem(
              headline: Text(track.title),
              supportingText: Text(track.artist),
              leading: OnlineCover(url: track.coverId, size: 48),
            );
          },
        );
      },
    );
  }
}

class _RecentSongsList extends ConsumerWidget {
  const _RecentSongsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(onlineNeteaseRecentSongsProvider);
    return songs.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (error, _) => _RecentError(
        message: '网易云最近播放加载失败',
        detail: error.toString(),
        onRetry: () => ref.invalidate(onlineNeteaseRecentSongsProvider),
      ),
      data: (tracks) {
        if (tracks.isEmpty) {
          return const _RecentEmpty(message: '网易云暂无最近播放歌曲');
        }
        return m3e_core.M3ESegmentedList.builder(
          itemCount: tracks.length,
          listPadding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          onTap: (int index) => ref
              .read(playerProvider.notifier)
              .load(tracks, index, source: '网易云最近播放'),
          decoration: _recentListDecoration,
          itemBuilder: (BuildContext context, int index) {
            final track = tracks[index];
            return m3e_core.M3EListItem(
              headline: Text(track.title),
              supportingText: Text(track.artist),
              leading: OnlineCover(url: track.coverId, size: 48),
            );
          },
        );
      },
    );
  }
}

class _RecentPlaylistsList extends ConsumerWidget {
  const _RecentPlaylistsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(onlineNeteaseRecentPlaylistsProvider);
    return playlists.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (error, _) => _RecentError(
        message: '网易云最近歌单加载失败',
        detail: error.toString(),
        onRetry: () => ref.invalidate(onlineNeteaseRecentPlaylistsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const _RecentEmpty(message: '网易云暂无最近播放歌单');
        }
        return m3e_core.M3ESegmentedList.builder(
          itemCount: items.length,
          listPadding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          onTap: (int index) => pushMobileRootPage(
            context,
            OnlinePlaylistDetailPage(playlist: items[index]),
            name: MobileRoutes.libraryArtists,
          ),
          decoration: _recentListDecoration,
          itemBuilder: (BuildContext context, int index) {
            final playlist = items[index];
            final supporting = <String>[
              if (playlist.creator?.isNotEmpty == true) playlist.creator!,
              if (playlist.trackCount > 0) '${playlist.trackCount} 首',
            ].join(' · ');
            return m3e_core.M3EListItem(
              headline: Text(playlist.name),
              supportingText: Text(supporting),
              leading: OnlineCover(url: playlist.coverUrl, size: 48),
            );
          },
        );
      },
    );
  }
}

class _RecentAlbumsList extends ConsumerWidget {
  const _RecentAlbumsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(onlineNeteaseRecentAlbumsProvider);
    return albums.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (error, _) => _RecentError(
        message: '网易云最近专辑加载失败',
        detail: error.toString(),
        onRetry: () => ref.invalidate(onlineNeteaseRecentAlbumsProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const _RecentEmpty(message: '网易云暂无最近播放专辑');
        }
        return m3e_core.M3ESegmentedList.builder(
          itemCount: items.length,
          listPadding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          onTap: (int index) => pushMobileRootPage(
            context,
            OnlineAlbumDetailPage(album: items[index]),
            name: MobileRoutes.libraryArtists,
          ),
          decoration: _recentListDecoration,
          itemBuilder: (BuildContext context, int index) {
            final album = items[index];
            final supporting = <String>[
              if (album.artist?.isNotEmpty == true) album.artist!,
              if (album.trackCount > 0) '${album.trackCount} 首',
            ].join(' · ');
            return m3e_core.M3EListItem(
              headline: Text(album.name),
              supportingText: Text(supporting),
              leading: OnlineCover(url: album.coverUrl, size: 48),
            );
          },
        );
      },
    );
  }
}

const _recentListDecoration = m3e_core.M3ESegmentedListDecoration(
  outerRadius: 24,
  innerRadius: 16,
  pressedRadius: 8,
  pressedScale: 0.98,
  hoveredRadius: 16,
  gap: 6,
  padding: EdgeInsets.all(4),
  margin: EdgeInsets.symmetric(horizontal: 12, vertical: 5),
);

class _RecentEmpty extends StatelessWidget {
  const _RecentEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(child: Text(message));
}

class _RecentError extends StatelessWidget {
  const _RecentError({
    required this.message,
    required this.detail,
    required this.onRetry,
  });

  final String message;
  final String detail;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(message),
            const SizedBox(height: AppSpacing.sm),
            Text(detail, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            TextButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}

class MobileListenTogetherPage extends StatelessWidget {
  const MobileListenTogetherPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.subpage(
        title: '一起听',
        onSearch: () => openMobileSearch(context),
        showLayout: false,
        backgroundColor: scheme.surface,
        actions: const <Widget>[],
      ),
      body: const Center(child: Text('一起听 将在后续接入')),
    );
  }
}

class MobileNavigatorObserver extends NavigatorObserver {
  void _setRoute(Route<dynamic>? route) {
    final String? name = route?.settings.name;
    // M3ECard 的 container transform 会 push 一个无 route name 的页面；
    // 此时保留上一个命名路由，避免底部导航误切回首页。
    if (name == null) return;
    mobileCurrentRouteName.value = name;
  }

  // Dialog / ModalBottomSheet / PopupMenu 等覆盖层不应改变当前页面。
  bool _isPopup(Route<dynamic>? route) => route is PopupRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isPopup(route)) return;
    _setRoute(route);
  }

  /// 返回到无名路由时，必须清空当前路由名。
  ///
  /// Shell 根路由和部分 `M3ECard` 容器路由没有 settings.name。此前这里
  /// 直接复用上一个命名路由，导致从二级页返回后 navbar 继续按二级页隐藏；
  /// 进入 MiniPlayer 再退出时路由栈变化才恢复。
  void _setRouteAfterPop(Route<dynamic>? previousRoute) {
    final String? name = previousRoute?.settings.name;
    if (name == null || name.isEmpty) {
      mobileCurrentRouteName.value = null;
      return;
    }
    mobileCurrentRouteName.value = name;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isPopup(route)) return;
    _setRouteAfterPop(previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isPopup(route)) return;
    _setRouteAfterPop(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (_isPopup(newRoute)) return;
    final String? name = newRoute?.settings.name ?? oldRoute?.settings.name;
    if (name == null || name.isEmpty) {
      mobileCurrentRouteName.value = null;
      return;
    }
    mobileCurrentRouteName.value = name;
  }
}

final MobileNavigatorObserver mobileNavigatorObserver =
    MobileNavigatorObserver();

/// 将移动端业务页面推入唯一的页面路由栈。
Future<T?> pushMobileRootPage<T>(
  BuildContext context,
  Widget page, {
  String? name,
}) {
  final NavigatorState navigator = _mobileRootNavigator(context);
  return navigator.push<T>(
    MaterialPageRoute<T>(
      settings: name == null ? null : RouteSettings(name: name),
      builder: (_) => page,
    ),
  );
}

/// Full Player route on the shared page stack.
///
/// Uses its own transition so the mini player remains underneath while the
/// full player fades/slides in. The artwork itself is animated by a Hero.
Route<T> mobileFullPlayerRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    settings: const RouteSettings(name: MobileRoutes.playback),
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) => page,
    transitionsBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.08),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
  );
}

/// Push the full player on the same stack as the page that opened it.
Future<T?> pushMobileFullPlayer<T>(BuildContext context, Widget page) async {
  if (mobileCurrentRouteName.value == MobileRoutes.playback) return null;
  return _mobileRootNavigator(context).push<T>(mobileFullPlayerRoute<T>(page));
}

NavigatorState _mobileRootNavigator(BuildContext context) {
  final NavigatorState? navigator =
      mobileRootNavigatorKey.currentState ??
      Navigator.maybeOf(context, rootNavigator: true);
  if (navigator == null) {
    throw FlutterError(
      'Mobile navigation was requested without a mounted root Navigator.',
    );
  }
  return navigator;
}
