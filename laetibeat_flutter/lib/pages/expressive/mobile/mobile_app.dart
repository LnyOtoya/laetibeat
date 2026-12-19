import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_destination.dart';
import '../../../app/app_mode.dart';
import '../../../skins/expressive/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/feedback/app_haptics.dart';
import '../../../shared/layout/app_bottom_inset.dart';
import '../../../widgets/app_update/app_update_dialog.dart';
import '../../../features/player/player_provider.dart';
import 'home/mobile_home_page.dart';
import 'library/mobile_library_page.dart';
import 'library/mobile_library_subpages.dart';
import 'mobile_navigation.dart';
import 'player/mini_player.dart';
import 'player/player_surface.dart';
import 'routes.dart';
import 'search/mobile_search_page.dart';
import 'settings/about/mobile_about_settings_page.dart';
import 'settings/appearance/mobile_color_mapping_page.dart';
import 'settings/content/mobile_content_settings_page.dart';
import 'settings/mobile_settings_page.dart';
import 'stats/mobile_stats_page.dart';

/// 移动端 Shell。
///
/// [child] 是唯一的 MaterialApp root Navigator。Shell 持久覆盖其上方，
/// 负责底部导航、MiniPlayer 和页面底部 inset。
class MobileShell extends ConsumerStatefulWidget {
  const MobileShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends ConsumerState<MobileShell>
    with SingleTickerProviderStateMixin {
  late final PlayerSurfaceController _playerSurfaceController;

  @override
  void initState() {
    super.initState();
    _playerSurfaceController = PlayerSurfaceController(vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeCheckAppUpdate(context, ref);
    });
  }

  @override
  void dispose() {
    _playerSurfaceController.dispose();
    super.dispose();
  }

  List<M3ENavigationBarDestination> _destinations(
    AppLocalizations l10n,
    List<AppDestination> tabs,
  ) {
    return tabs
        .map((tab) {
          final icon = switch (tab) {
            AppDestination.home => M3EIcons.home,
            AppDestination.search => M3EIcons.search,
            AppDestination.library => M3EIcons.music_note,
            AppDestination.stats => M3EIcons.bar_chart,
            _ => M3EIcons.more_horiz,
          };
          final label = switch (tab) {
            AppDestination.home => l10n.navHome,
            AppDestination.search => l10n.searchTitle,
            AppDestination.library => l10n.navLibrary,
            AppDestination.stats => l10n.statisticsTitle,
            _ => tab.name,
          };
          return M3ENavigationBarDestination(
            icon: Icon(icon),
            selectedIcon: Icon(icon),
            label: label,
          );
        })
        .toList(growable: false);
  }

  bool _showNavigationBar(String? route) {
    return route == null || route == MobileRoutes.home;
  }

  double _resolvedNavigationBarHeight(BuildContext context) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double labelHeight = scaler.scale(M3ENavBarConstants.labelLineHeight);
    final double naturalHeight =
        M3ENavBarConstants.verticalPaddingTop +
        M3ENavBarConstants.indicatorHeight +
        M3ENavBarConstants.verticalIconLabelGap +
        labelHeight +
        M3ENavBarConstants.verticalPaddingBottom;
    final double contentHeight = math.max(
      M3ENavBarConstants.heightSmall,
      naturalHeight,
    );
    return contentHeight + MediaQuery.paddingOf(context).bottom;
  }

  bool _showMiniPlayer(String? route) {
    if (route == MobileRoutes.playback ||
        route == MobileRoutes.onlineUserChat ||
        route == MobileRoutes.settings ||
        (route?.startsWith('/settings/') ?? false)) {
      return false;
    }
    return true;
  }

  void _scrollToTop(ScrollController controller) {
    if (!controller.hasClients) return;
    controller.animateTo(
      0,
      duration: AppMotion.standard,
      curve: AppMotion.standardCurve,
    );
  }

  void _selectTab(AppDestination destination) {
    final mode = ref.read(appModeProvider);
    if (!mode.mobileDestinations.contains(destination)) return;

    final current = ref.read(mobileSelectedDestinationProvider);
    if (current == destination) {
      switch (destination) {
        case AppDestination.home:
          _scrollToTop(ref.read(mobileHomeScrollControllerProvider));
        case AppDestination.library:
          _scrollToTop(ref.read(mobileLibraryScrollControllerProvider));
        case AppDestination.search:
          ref.read(mobileSearchFocusRequestProvider.notifier).request();
        default:
          break;
      }
      return;
    }

    if (current == AppDestination.search) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    ref.read(mobileSelectedDestinationProvider.notifier).select(destination);
    if (destination == AppDestination.search) {
      ref.read(mobileSearchFocusRequestProvider.notifier).request();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(appModeProvider);
    final tabs = mode.mobileDestinations;
    final bool hasTrack = ref.watch(
      playerProvider.select((state) => state.current != null),
    );

    ref.listen<AppMode>(appModeProvider, (AppMode? previous, AppMode next) {
      if (previous == next) return;
      final selectedDestination = ref.read(mobileSelectedDestinationProvider);
      if (next.mobileDestinations.contains(selectedDestination)) return;
      ref
          .read(mobileSelectedDestinationProvider.notifier)
          .select(next.mobileInitialDestination);
    });

    final selectedDestination = ref.watch(mobileSelectedDestinationProvider);
    return ValueListenableBuilder<String?>(
      valueListenable: mobileCurrentRouteName,
      builder: (BuildContext context, String? routeName, Widget? _) {
        final destination = tabs.contains(selectedDestination)
            ? selectedDestination
            : tabs.first;
        final int selectedIndex = tabs.indexOf(destination);
        final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
        final bool showNavigationBar =
            _showNavigationBar(routeName) && !keyboardOpen;
        final bool showMiniPlayer =
            hasTrack && _showMiniPlayer(routeName) && !keyboardOpen;
        // 播放页展开期间保留 MiniPlayer 的 State：拖动上拉时 route 会先入栈，
        // 若此时卸载 MiniPlayer，正在进行的指针手势会落到已销毁的 State 上，
        // 并在松手时因无法访问 context 或无法 pop route 卡住整个界面。
        final bool keepMiniPlayerMounted =
            hasTrack &&
            !keyboardOpen &&
            (showMiniPlayer || routeName == MobileRoutes.playback);

        final M3ENavigationBar? navBar = showNavigationBar
            ? M3ENavigationBar(
                key: const ValueKey<String>('mobile_m3e_navigation_bar'),
                destinations: _destinations(l10n, tabs),
                selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
                onDestinationSelected: (int index) {
                  if (index < 0 || index >= tabs.length) return;
                  _selectTab(tabs[index]);
                },
                size: M3ENavBarSize.small,
                labelBehavior: M3ENavBarLabelBehavior.alwaysShow,
                backgroundColor: theme.colorScheme.surfaceContainerHigh,
                indicatorColor: theme.colorScheme.secondaryContainer,
                autoLayout: true,
                safeArea: true,
              )
            : null;

        final double safeBottom = MediaQuery.paddingOf(context).bottom;
        final double navigationBarHeight = showNavigationBar
            ? _resolvedNavigationBarHeight(context)
            : 0;
        final double miniPlayerHeight = showMiniPlayer
            ? MiniPlayer.resolvedHeight(context) +
                  (showNavigationBar ? 0 : safeBottom)
            : 0;
        final double chromeHeight = navigationBarHeight + miniPlayerHeight;

        Widget? miniPlayer;
        if (keepMiniPlayerMounted) {
          miniPlayer = MiniPlayer(
            controller: _playerSurfaceController,
            standalone: !showNavigationBar,
          );
          if (!showNavigationBar) {
            miniPlayer = SafeArea(top: false, child: miniPlayer);
          }
        }

        final body = Stack(
          children: <Widget>[
            Positioned.fill(child: widget.child),
            if (showNavigationBar || keepMiniPlayerMounted)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedBuilder(
                  animation: _playerSurfaceController,
                  builder: (BuildContext context, Widget? child) {
                    final double progress = _playerSurfaceController.progress;
                    final double screenHeight = MediaQuery.sizeOf(
                      context,
                    ).height;
                    final double navTop = screenHeight - navigationBarHeight;
                    final double sourceBottom =
                        (_playerSurfaceController.sourceTop +
                                _playerSurfaceController.sourceHeight)
                            .clamp(0.0, screenHeight);
                    final double pageBottom =
                        sourceBottom +
                        (screenHeight - sourceBottom) *
                            _playerSurfaceController.bottomProgress;
                    final double coveredNav = progress <= 0.01
                        ? 0.0
                        : (pageBottom - navTop).clamp(
                            0.0,
                            navigationBarHeight,
                          );
                    return IgnorePointer(
                      ignoring: progress > 0.01,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (miniPlayer != null)
                            Offstage(
                              offstage: !showMiniPlayer,
                              child: Opacity(
                                opacity: progress > 0.001 ? 0 : 1,
                                child: miniPlayer,
                              ),
                            ),
                          if (showNavigationBar)
                            ClipRect(
                              key: const ValueKey<String>(
                                'mobile_shell_nav_cover_clip',
                              ),
                              clipper: _BottomCoveredClipper(coveredNav),
                              child: navBar!,
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );

        return TapHapticDetector(
          child: Scaffold(
            backgroundColor: theme.colorScheme.surface,
            resizeToAvoidBottomInset: false,
            body: AppBottomInsetScope(bottomInset: chromeHeight, child: body),
          ),
        );
      },
    );
  }
}

/// 一级目的地容器。Tab 切换只改变选中状态，不进入页面返回栈。
class MobileShellPage extends ConsumerStatefulWidget {
  const MobileShellPage({super.key});

  @override
  ConsumerState<MobileShellPage> createState() => _MobileShellPageState();
}

class _MobileShellPageState extends ConsumerState<MobileShellPage> {
  final Set<AppDestination> _visitedDestinations = <AppDestination>{};
  final Map<AppDestination, Widget> _pages = <AppDestination, Widget>{};

  @override
  void initState() {
    super.initState();
    _visitedDestinations.add(ref.read(mobileSelectedDestinationProvider));
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(appModeProvider);
    final destinations = mode.mobileDestinations;
    final selectedDestination = ref.watch(mobileSelectedDestinationProvider);
    final destination = destinations.contains(selectedDestination)
        ? selectedDestination
        : mode.mobileInitialDestination;
    _visitedDestinations.add(destination);

    return IndexedStack(
      index: destinations.indexOf(destination),
      children: destinations
          .map((AppDestination tab) {
            if (!_visitedDestinations.contains(tab)) {
              return SizedBox.shrink(
                key: ValueKey<String>('unvisited-${tab.name}'),
              );
            }
            return KeyedSubtree(
              key: ValueKey<AppDestination>(tab),
              child: _pages.putIfAbsent(tab, () => _pageFor(tab)),
            );
          })
          .toList(growable: false),
    );
  }

  Widget _pageFor(AppDestination destination) {
    return switch (destination) {
      AppDestination.home => const MobileHomePage(),
      AppDestination.search => const MobileSearchPage(),
      AppDestination.library => const MobileLibraryPage(),
      AppDestination.stats => const MobileStatsPage(),
      _ => const MobileHomePage(),
    };
  }
}

/// 移动端 root Navigator 的路由表。
Route<dynamic>? mobileOnGenerateRoute(RouteSettings settings) {
  final Widget? page = switch (settings.name) {
    MobileRoutes.home => const MobileHomePage(),
    MobileRoutes.library => const MobileLibraryPage(),
    MobileRoutes.librarySongs => const MobileLibrarySongsPage(),
    MobileRoutes.libraryPlaylists => const MobileLibraryPlaylistsPage(),
    MobileRoutes.libraryArtists => const MobileLibraryArtistsPage(),
    MobileRoutes.libraryAlbums => const MobileLibraryAlbumsPage(),
    MobileRoutes.libraryPodcasts => const MobileLibraryPage(),
    MobileRoutes.search => const MobileSearchPage(),
    MobileRoutes.stats => const MobileStatsPage(),
    MobileRoutes.recent => const MobileRecentPage(),
    MobileRoutes.listenTogether => const MobileListenTogetherPage(),
    MobileRoutes.settings => const MobileSettingsPage(),
    MobileRoutes.aboutSettings => const MobileAboutSettingsPage(),
    MobileRoutes.colorMapping => const MobileColorMappingPage(),
    MobileRoutes.contentSettings => const MobileContentSettingsPage(),
    _ => null,
  };

  if (page == null) return null;
  return MaterialPageRoute<void>(settings: settings, builder: (_) => page);
}

class _BottomCoveredClipper extends CustomClipper<Rect> {
  const _BottomCoveredClipper(this.coveredHeight);

  final double coveredHeight;

  @override
  Rect getClip(Size size) {
    final double top = coveredHeight.clamp(0.0, size.height);
    return Rect.fromLTRB(0, top, size.width, size.height);
  }

  @override
  bool shouldReclip(covariant _BottomCoveredClipper oldClipper) {
    return oldClipper.coveredHeight != coveredHeight;
  }
}
