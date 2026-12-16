import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/services/window_service.dart';
import '../../../../app/app_mode.dart';
import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/player_provider.dart';
import '../../../../features/library/remote_browser_provider.dart';
import '../../../../features/library/music_library_provider.dart';
import '../../../../features/library/subsonic_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../pages/spotify_collection_page.dart';
import '../pages/spotify_fullscreen_page.dart';
import '../pages/spotify_home_view.dart';
import '../pages/spotify_search_page.dart';
import '../pages/spotify_settings_page.dart';
import '../widgets/spotify_cover.dart';
import '../widgets/spotify_shortcuts_dialog.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';

/// Spotify 桌面壳：TopBar + 左侧 Library + 主内容 + Now Playing + PlayerBar。
class SpotifyShell extends ConsumerStatefulWidget {
  const SpotifyShell({super.key});

  @override
  ConsumerState<SpotifyShell> createState() => _SpotifyShellState();
}

class _SpotifyShellState extends ConsumerState<SpotifyShell> {
  bool _leftCollapsed = false;
  bool _rightVisible = true;
  _RightPanelKind _rightPanel = _RightPanelKind.nowPlaying;
  final GlobalKey<NavigatorState> _mainNavigatorKey =
      GlobalKey<NavigatorState>();

  void _goHome() {
    _mainNavigatorKey.currentState?.popUntil((Route<dynamic> route) {
      return route.isFirst;
    });
  }

  void _openPlaylist(rust_online.UiOnlinePlaylist playlist) {
    _mainNavigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => SpotifyCollectionPage(
          kind: SpotifyCollectionKind.playlist,
          source: playlist.source,
          id: playlist.id,
          title: playlist.name,
          subtitle: playlist.creator,
          coverUrl: playlist.coverUrl,
        ),
      ),
    );
  }

  void _openFullscreen(BuildContext context, {bool lyrics = false}) {
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) =>
            SpotifyFullscreenPage(initialShowLyrics: lyrics),
      ),
    );
  }

  void _openAlbum(rust_online.UiOnlineAlbum album) {
    _mainNavigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => SpotifyCollectionPage(
          kind: SpotifyCollectionKind.album,
          source: album.source,
          id: album.id,
          title: album.name,
          subtitle: album.artist,
          coverUrl: album.coverUrl,
        ),
      ),
    );
  }

  bool get _isEditingText =>
      FocusManager.instance.primaryFocus?.context?.widget is EditableText;

  void _runShortcut(VoidCallback action) {
    if (_isEditingText) return;
    action();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(playerProvider.notifier);
    return Scaffold(
      backgroundColor: SpotifyTokens.black,
      body: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.space): () =>
              _runShortcut(notifier.toggle),
          const SingleActivator(
            LogicalKeyboardKey.arrowLeft,
            control: true,
          ): () =>
              _runShortcut(notifier.prev),
          const SingleActivator(
            LogicalKeyboardKey.arrowRight,
            control: true,
          ): () =>
              _runShortcut(notifier.next),
          const SingleActivator(LogicalKeyboardKey.keyS): () =>
              _runShortcut(notifier.toggleShuffle),
          const SingleActivator(LogicalKeyboardKey.keyR): () =>
              _runShortcut(notifier.cycleRepeat),
          const SingleActivator(LogicalKeyboardKey.keyQ): () => _runShortcut(
            () => setState(() {
              _rightVisible = true;
              _rightPanel = _RightPanelKind.queue;
            }),
          ),
          const SingleActivator(LogicalKeyboardKey.keyF): () =>
              _runShortcut(() => _openFullscreen(context)),
          const SingleActivator(LogicalKeyboardKey.slash, shift: true): () =>
              _runShortcut(() => showSpotifyShortcutsDialog(context)),
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              _runShortcut(() => setState(() => _rightVisible = false)),
        },
        child: Focus(
          autofocus: true,
          child: Column(
            children: <Widget>[
              SizedBox(
                height: SpotifyTokens.topBarHeight,
                child: _TopBar(
                  onBack: () {
                    final navigator = _mainNavigatorKey.currentState;
                    if (navigator?.canPop() == true) navigator!.pop();
                  },
                  onSearch: (query) {
                    _mainNavigatorKey.currentState?.push(
                      MaterialPageRoute<void>(
                        builder: (_) => SpotifySearchPage(initialQuery: query),
                      ),
                    );
                  },
                  onHome: _goHome,
                  onSettings: () {
                    _mainNavigatorKey.currentState?.push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SpotifySettingsPage(),
                      ),
                    );
                  },
                  onShortcuts: () => showSpotifyShortcutsDialog(context),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final showRight =
                        _rightVisible && constraints.maxWidth >= 980;
                    final collapsed =
                        _leftCollapsed || constraints.maxWidth < 860;
                    final leftWidth = collapsed
                        ? SpotifyTokens.sidebarCollapsedWidth
                        : SpotifyTokens.sidebarWidth;
                    final rightWidth = (constraints.maxWidth * 0.24).clamp(
                      SpotifyTokens.rightPanelMinWidth,
                      SpotifyTokens.rightPanelMaxWidth,
                    );
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: SpotifyTokens.panelGap,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          SizedBox(
                            width: leftWidth,
                            child: _LibraryPanel(
                              collapsed: collapsed,
                              onToggleLibrary: () => setState(
                                () => _leftCollapsed = !_leftCollapsed,
                              ),
                              onPlaylist: _openPlaylist,
                              onAlbum: _openAlbum,
                            ),
                          ),
                          const SizedBox(width: SpotifyTokens.panelGap),
                          Expanded(
                            child: _MainPanel(navigatorKey: _mainNavigatorKey),
                          ),
                          if (showRight) ...<Widget>[
                            const SizedBox(width: SpotifyTokens.panelGap),
                            SizedBox(
                              width: rightWidth,
                              child: _RightPanel(
                                panel: _rightPanel,
                                onClose: () =>
                                    setState(() => _rightVisible = false),
                                onShowQueue: () => setState(
                                  () => _rightPanel = _RightPanelKind.queue,
                                ),
                                onShowNowPlaying: () => setState(
                                  () =>
                                      _rightPanel = _RightPanelKind.nowPlaying,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              SizedBox(
                height: SpotifyTokens.playerBarHeight,
                child: _PlayerBar(
                  onToggleRight: () {
                    if (_rightVisible &&
                        _rightPanel == _RightPanelKind.nowPlaying) {
                      setState(() => _rightVisible = false);
                    } else {
                      setState(() {
                        _rightVisible = true;
                        _rightPanel = _RightPanelKind.nowPlaying;
                      });
                    }
                  },
                  onOpenQueue: () => setState(() {
                    _rightVisible = true;
                    _rightPanel = _RightPanelKind.queue;
                  }),
                  onFullScreen: () => _openFullscreen(context),
                  onLyrics: () => _openFullscreen(context, lyrics: true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerStatefulWidget {
  const _TopBar({
    required this.onBack,
    required this.onSearch,
    required this.onHome,
    required this.onSettings,
    required this.onShortcuts,
  });

  final VoidCallback onBack;
  final ValueChanged<String> onSearch;
  final VoidCallback onHome;
  final VoidCallback onSettings;
  final VoidCallback onShortcuts;

  @override
  ConsumerState<_TopBar> createState() => _TopBarState();
}

class _TopBarState extends ConsumerState<_TopBar> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _submitSearch() {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    widget.onSearch(query);
  }

  @override
  Widget build(BuildContext context) {
    final window = ref.read(windowServiceProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpotifyTokens.panelGap),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 120,
            child: Row(
              children: <Widget>[
                _CircleButton(
                  icon: Icons.chevron_left,
                  tooltip: '后退',
                  onPressed: widget.onBack,
                ),
                const SizedBox(width: 8),
                _CircleButton(
                  icon: Icons.chevron_right,
                  tooltip: '前进',
                  onPressed: () {},
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 546),
                child: Row(
                  children: <Widget>[
                    _HomeButton(onPressed: widget.onHome),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (_) => window.startDragging(),
                        onDoubleTap: window.toggleMaximize,
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: const BoxDecoration(
                            color: SpotifyTokens.backgroundElevatedBase,
                            borderRadius: BorderRadius.all(
                              Radius.circular(500),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.search,
                                color: SpotifyTokens.textSubdued,
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  onSubmitted: (_) => _submitSearch(),
                                  style: const TextStyle(
                                    color: SpotifyTokens.textBase,
                                    fontSize: 16,
                                  ),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    hintText: '你想播放什么？',
                                    hintStyle: TextStyle(
                                      color: SpotifyTokens.textSubdued,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.explore_outlined,
                                color: SpotifyTokens.textSubdued,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          PopupMenuButton<String>(
            tooltip: '账号',
            onSelected: (value) {
              if (value == 'settings') widget.onSettings();
              if (value == 'shortcuts') widget.onShortcuts();
            },
            itemBuilder: (_) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'settings', child: Text('设置')),
              PopupMenuItem<String>(value: 'shortcuts', child: Text('键盘快捷键')),
            ],
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: SpotifyTokens.backgroundElevatedBase,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person, color: SpotifyTokens.textSubdued),
            ),
          ),
          const SizedBox(width: 4),
          _WindowControls(window: window),
        ],
      ),
    );
  }
}

class _HomeButton extends StatelessWidget {
  const _HomeButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpotifyTokens.backgroundElevatedBase,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: const SizedBox.square(
          dimension: 48,
          child: Icon(
            Icons.home_filled,
            color: SpotifyTokens.textBase,
            size: 24,
          ),
        ),
      ),
    );
  }
}

class _WindowControls extends StatelessWidget {
  const _WindowControls({required this.window});

  final WindowService window;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          tooltip: '最小化',
          icon: const Icon(Icons.remove),
          onPressed: window.minimize,
        ),
        IconButton(
          tooltip: '最大化',
          icon: const Icon(Icons.crop_square),
          onPressed: window.toggleMaximize,
        ),
        IconButton(
          tooltip: '关闭',
          icon: const Icon(Icons.close),
          onPressed: window.close,
        ),
      ],
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: SpotifyTokens.black,
        foregroundColor: SpotifyTokens.textBase,
        fixedSize: const Size(32, 32),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(icon, size: 16),
    );
  }
}

class _LibraryPanel extends ConsumerWidget {
  const _LibraryPanel({
    required this.collapsed,
    required this.onToggleLibrary,
    required this.onPlaylist,
    required this.onAlbum,
  });

  final bool collapsed;
  final VoidCallback onToggleLibrary;
  final ValueChanged<rust_online.UiOnlinePlaylist> onPlaylist;
  final ValueChanged<rust_online.UiOnlineAlbum> onAlbum;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    if (collapsed) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          color: SpotifyTokens.backgroundBase,
          borderRadius: SpotifyTokens.radiusLarger2All,
        ),
        child: Column(
          children: <Widget>[
            SizedBox(height: 16),
            Icon(
              Icons.library_music_outlined,
              color: SpotifyTokens.textSubdued,
            ),
            SizedBox(height: 16),
            Icon(Icons.favorite, color: SpotifyTokens.textSubdued),
          ],
        ),
      );
    }

    final mode = ref.watch(appModeProvider);
    if (mode == AppMode.local) return const _LocalLibraryPanel();
    if (mode == AppMode.subsonic) return const _SubsonicLibraryPanel();
    if (mode == AppMode.qq) {
      return const _ModeLibraryFrame(
        title: 'QQ 音乐',
        subtitle: '桌面端暂缓接入',
        rows: <Widget>[],
      );
    }

    final liked = ref.watch(onlineLikedPlaylistProvider).value;
    final created =
        ref
            .watch(onlineCreatedPlaylistsPageProvider((page: 1, limit: 100)))
            .value ??
        const <rust_online.UiOnlinePlaylist>[];
    final collected =
        ref
            .watch(onlineCollectedPlaylistsPageProvider((page: 1, limit: 100)))
            .value ??
        const <rust_online.UiOnlinePlaylist>[];
    final albums =
        ref
            .watch(onlineCollectedAlbumsPageProvider((page: 1, limit: 100)))
            .value ??
        const <rust_online.UiOnlineAlbum>[];

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: InkWell(
                    borderRadius: SpotifyTokens.radiusLargerAll,
                    onTap: onToggleLibrary,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.library_music_outlined,
                            color: SpotifyTokens.textSubdued,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Text('你的音乐库', style: theme.textTheme.titleMedium),
                        ],
                      ),
                    ),
                  ),
                ),
                Material(
                  color: SpotifyTokens.tintedBase,
                  borderRadius: BorderRadius.circular(500),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(500),
                    onTap: () {},
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.add, size: 18),
                          SizedBox(width: 6),
                          Text(
                            '创建',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                _Chip(label: '播放列表'),
                _Chip(label: '艺术家'),
                _Chip(label: '专辑'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(
              children: <Widget>[
                IconButton(
                  tooltip: '搜索音乐库',
                  icon: const Icon(Icons.search, size: 20),
                  onPressed: () {},
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.sort, size: 16),
                  label: const Text('最近播放'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              children: <Widget>[
                _LibraryRow(
                  title: '我喜欢的音乐',
                  subtitle: liked == null
                      ? '播放列表'
                      : '播放列表 · ${liked.trackCount} 首',
                  coverUrl: liked?.coverUrl,
                  liked: true,
                  onTap: liked == null ? null : () => onPlaylist(liked),
                ),
                if (created.isNotEmpty) ...<Widget>[
                  const _LibrarySectionLabel('创建的播放列表'),
                  for (final playlist in created)
                    _LibraryRow(
                      title: playlist.name,
                      subtitle: playlist.creator ?? '播放列表',
                      coverUrl: playlist.coverUrl,
                      onTap: () => onPlaylist(playlist),
                    ),
                ],
                if (collected.isNotEmpty) ...<Widget>[
                  const _LibrarySectionLabel('收藏的播放列表'),
                  for (final playlist in collected)
                    _LibraryRow(
                      title: playlist.name,
                      subtitle: playlist.creator ?? '播放列表',
                      coverUrl: playlist.coverUrl,
                      onTap: () => onPlaylist(playlist),
                    ),
                ],
                if (albums.isNotEmpty) ...<Widget>[
                  const _LibrarySectionLabel('收藏的专辑'),
                  for (final album in albums)
                    _LibraryRow(
                      title: album.name,
                      subtitle: album.artist ?? '专辑',
                      coverUrl: album.coverUrl,
                      onTap: () => onAlbum(album),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LibrarySectionLabel extends StatelessWidget {
  const _LibrarySectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 6),
      child: Text(
        label,
        style: const TextStyle(
          color: SpotifyTokens.textSubdued,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: SpotifyTokens.tintedBase,
        borderRadius: BorderRadius.circular(500),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: const TextStyle(
          color: SpotifyTokens.textBase,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _LibraryRow extends StatelessWidget {
  const _LibraryRow({
    required this.title,
    required this.subtitle,
    this.coverUrl,
    this.liked = false,
    this.icon,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String? coverUrl;
  final bool liked;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: SpotifyTokens.radiusLargerAll,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: <Widget>[
            if (coverUrl?.trim().isNotEmpty == true)
              SpotifyCover(
                url: coverUrl,
                size: 48,
                borderRadius: SpotifyTokens.radiusBaseAll,
              )
            else
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: SpotifyTokens.backgroundHighlight,
                  borderRadius: SpotifyTokens.radiusBaseAll,
                ),
                child: Icon(
                  icon ?? (liked ? Icons.favorite : Icons.queue_music),
                  color: liked
                      ? SpotifyTokens.green
                      : SpotifyTokens.textSubdued,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SpotifyTokens.textSubdued,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocalLibraryPanel extends ConsumerWidget {
  const _LocalLibraryPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(musicLibraryProvider).value;
    final tracks = library?.tracks.length ?? 0;
    final albums = library?.albums.length ?? 0;
    final artists = library?.artists.length ?? 0;
    return _ModeLibraryFrame(
      title: '本地音乐',
      subtitle: library?.directoryName ?? '尚未选择音乐目录',
      rows: <Widget>[
        _LibraryRow(
          title: '全部歌曲',
          subtitle: '$tracks 首',
          icon: Icons.music_note,
        ),
        _LibraryRow(
          title: '专辑',
          subtitle: '$albums 张',
          icon: Icons.album_outlined,
        ),
        _LibraryRow(
          title: '艺术家',
          subtitle: '$artists 位',
          icon: Icons.person_outline,
        ),
      ],
    );
  }
}

class _SubsonicLibraryPanel extends ConsumerWidget {
  const _SubsonicLibraryPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servers = ref.watch(subsonicServersProvider).value ?? const [];
    if (servers.isEmpty) {
      return const _ModeLibraryFrame(
        title: 'Subsonic',
        subtitle: '尚未配置服务器',
        rows: <Widget>[],
      );
    }
    final server = servers.first;
    final tracks =
        ref.watch(remoteAllTracksProvider(server.id)).value?.length ?? 0;
    final albums =
        ref.watch(remoteAllAlbumsProvider(server.id)).value?.length ?? 0;
    final artists =
        ref.watch(remoteArtistsProvider(server.id)).value?.length ?? 0;
    return _ModeLibraryFrame(
      title: server.name,
      subtitle: server.baseUrl,
      rows: <Widget>[
        _LibraryRow(
          title: '全部歌曲',
          subtitle: '$tracks 首',
          icon: Icons.music_note,
        ),
        _LibraryRow(
          title: '专辑',
          subtitle: '$albums 张',
          icon: Icons.album_outlined,
        ),
        _LibraryRow(
          title: '艺术家',
          subtitle: '$artists 位',
          icon: Icons.person_outline,
        ),
      ],
    );
  }
}

class _ModeLibraryFrame extends StatelessWidget {
  const _ModeLibraryFrame({
    required this.title,
    required this.subtitle,
    required this.rows,
  });

  final String title;
  final String subtitle;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.library_music_outlined,
                  color: SpotifyTokens.textSubdued,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: theme.textTheme.titleMedium),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              children: rows,
            ),
          ),
        ],
      ),
    );
  }
}

class _MainPanel extends StatelessWidget {
  const _MainPanel({required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: ClipRRect(
        borderRadius: SpotifyTokens.radiusLarger2All,
        child: Navigator(
          key: navigatorKey,
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => const SpotifyHomeView()),
        ),
      ),
    );
  }
}

enum _RightPanelKind { nowPlaying, queue }

class _RightPanel extends StatelessWidget {
  const _RightPanel({
    required this.panel,
    required this.onClose,
    required this.onShowQueue,
    required this.onShowNowPlaying,
  });

  final _RightPanelKind panel;
  final VoidCallback onClose;
  final VoidCallback onShowQueue;
  final VoidCallback onShowNowPlaying;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: switch (panel) {
        _RightPanelKind.nowPlaying => _NowPlayingPanel(
          onClose: onClose,
          onShowQueue: onShowQueue,
        ),
        _RightPanelKind.queue => _QueuePanel(
          onClose: onClose,
          onShowNowPlaying: onShowNowPlaying,
        ),
      },
    );
  }
}

class _NowPlayingPanel extends ConsumerWidget {
  const _NowPlayingPanel({required this.onClose, required this.onShowQueue});

  final VoidCallback onClose;
  final VoidCallback onShowQueue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final player = ref.watch(playerProvider);
    final track = player.current;
    final next = <rust.UiTrack>[];
    for (
      var i = player.currentIndex + 1;
      i < player.queue.length && next.length < 3;
      i++
    ) {
      next.add(player.queue[i]);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text('正在播放', style: theme.textTheme.titleLarge)),
            IconButton(
              tooltip: '更多',
              icon: const Icon(Icons.more_horiz),
              onPressed: () {},
            ),
            IconButton(
              tooltip: '关闭',
              icon: const Icon(Icons.close),
              onPressed: onClose,
            ),
          ],
        ),
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return SpotifyCover(
                track: track,
                size: constraints.maxWidth,
                borderRadius: SpotifyTokens.radiusLarger2All,
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Text(
          track?.title ?? '当前播放歌曲',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          track?.artist ?? '艺术家',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            IconButton(
              tooltip: '喜欢',
              icon: const Icon(Icons.favorite_border),
              onPressed: () {},
            ),
            IconButton(
              tooltip: '添加到播放列表',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () {},
            ),
            const Spacer(),
            TextButton(onPressed: onShowQueue, child: const Text('打开队列')),
          ],
        ),
        if (next.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text('接下来', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final item in next)
            _QueueTrackRow(
              track: item,
              onTap: () => ref
                  .read(playerProvider.notifier)
                  .play(player.queue.indexOf(item)),
            ),
        ],
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: SpotifyTokens.backgroundElevatedBase,
            borderRadius: SpotifyTokens.radiusLarger2All,
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '歌词',
                style: TextStyle(
                  color: SpotifyTokens.textBase,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 12),
              Text(
                '当前歌词会显示在这里',
                style: TextStyle(color: SpotifyTokens.textSubdued),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QueuePanel extends ConsumerWidget {
  const _QueuePanel({required this.onClose, required this.onShowNowPlaying});

  final VoidCallback onClose;
  final VoidCallback onShowNowPlaying;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final player = ref.watch(playerProvider);
    final queue = player.queue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Row(
            children: <Widget>[
              Expanded(child: Text('队列', style: theme.textTheme.titleLarge)),
              TextButton(
                onPressed: onShowNowPlaying,
                child: const Text('正在播放'),
              ),
              IconButton(
                tooltip: '关闭',
                icon: const Icon(Icons.close),
                onPressed: onClose,
              ),
            ],
          ),
        ),
        Expanded(
          child: queue.isEmpty
              ? const Center(
                  child: Text(
                    '队列是空的',
                    style: TextStyle(color: SpotifyTokens.textSubdued),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  itemCount: queue.length,
                  onReorder: ref.read(playerProvider.notifier).reorderQueue,
                  itemBuilder: (BuildContext context, int index) {
                    final track = queue[index];
                    return _QueueTrackRow(
                      key: ValueKey<String>('queue-$index-${track.id}'),
                      track: track,
                      trailing: ReorderableDragStartListener(
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.drag_handle,
                            color: SpotifyTokens.textSubdued,
                            size: 18,
                          ),
                        ),
                      ),
                      onTap: () =>
                          ref.read(playerProvider.notifier).play(index),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _QueueTrackRow extends StatelessWidget {
  const _QueueTrackRow({
    super.key,
    required this.track,
    required this.onTap,
    this.trailing,
  });

  final rust.UiTrack track;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: SpotifyTokens.radiusBaseAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            SpotifyCover(
              track: track,
              size: 40,
              borderRadius: SpotifyTokens.radiusBaseAll,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

class _PlayerBar extends ConsumerWidget {
  const _PlayerBar({
    required this.onToggleRight,
    required this.onOpenQueue,
    required this.onFullScreen,
    required this.onLyrics,
  });

  final VoidCallback onToggleRight;
  final VoidCallback onOpenQueue;
  final VoidCallback onFullScreen;
  final VoidCallback onLyrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
    final track = player.current;
    final notifier = ref.read(playerProvider.notifier);
    final theme = Theme.of(context);
    final durationMs = player.duration.inMilliseconds;
    final progress = durationMs <= 0
        ? 0.0
        : (player.position.inMilliseconds / durationMs).clamp(0.0, 1.0);

    return ColoredBox(
      color: SpotifyTokens.black,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Row(
                children: <Widget>[
                  if (track != null) ...<Widget>[
                    SpotifyCover(
                      track: track,
                      size: 56,
                      borderRadius: SpotifyTokens.radiusBaseAll,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '添加到喜欢的音乐',
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                      color: SpotifyTokens.textSubdued,
                      onPressed: () {},
                    ),
                    IconButton(
                      tooltip: '更多',
                      icon: const Icon(Icons.more_horiz, size: 20),
                      color: SpotifyTokens.textSubdued,
                      onPressed: () {},
                    ),
                  ] else
                    const SizedBox.shrink(),
                ],
              ),
            ),
            Flexible(
              flex: 2,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 722),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        _PlayerIconButton(
                          icon: Icons.shuffle,
                          tooltip: '随机播放',
                          active: player.shuffle,
                          onPressed: notifier.toggleShuffle,
                        ),
                        const SizedBox(width: 8),
                        _PlayerIconButton(
                          icon: Icons.skip_previous,
                          tooltip: '上一首',
                          onPressed: notifier.prev,
                        ),
                        const SizedBox(width: 8),
                        _PlayButton(
                          isPlaying: player.isPlaying,
                          onPressed: notifier.toggle,
                        ),
                        const SizedBox(width: 8),
                        _PlayerIconButton(
                          icon: Icons.skip_next,
                          tooltip: '下一首',
                          onPressed: notifier.next,
                        ),
                        const SizedBox(width: 8),
                        _PlayerIconButton(
                          icon: player.repeatMode == PlaybackRepeatMode.single
                              ? Icons.repeat_one
                              : Icons.repeat,
                          tooltip: '循环模式',
                          active: player.repeatMode != PlaybackRepeatMode.off,
                          onPressed: notifier.cycleRepeat,
                        ),
                      ],
                    ),
                    Row(
                      children: <Widget>[
                        SizedBox(
                          width: 50,
                          child: Text(
                            _formatTime(player.position),
                            textAlign: TextAlign.right,
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SliderTheme(
                            data: SliderThemeData(
                              trackHeight: 4,
                              activeTrackColor: SpotifyTokens.textBase,
                              inactiveTrackColor:
                                  SpotifyTokens.essentialSubdued,
                              thumbColor: SpotifyTokens.textBase,
                              overlayColor: SpotifyTokens.textBase.withValues(
                                alpha: .12,
                              ),
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 12,
                              ),
                            ),
                            child: Slider(
                              value: progress,
                              onChanged: durationMs <= 0
                                  ? null
                                  : (value) => notifier.seek(
                                      Duration(
                                        milliseconds: (value * durationMs)
                                            .round(),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 50,
                          child: Text(
                            _formatTime(player.duration),
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  _PlayerIconButton(
                    icon: Icons.now_widgets_outlined,
                    tooltip: '正在播放',
                    onPressed: onToggleRight,
                  ),
                  _PlayerIconButton(
                    icon: Icons.lyrics_outlined,
                    tooltip: '歌词',
                    onPressed: onLyrics,
                  ),
                  _PlayerIconButton(
                    icon: Icons.queue_music,
                    tooltip: '队列',
                    onPressed: onOpenQueue,
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.volume_up_outlined,
                    size: 20,
                    color: SpotifyTokens.textSubdued,
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 93,
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 4,
                        activeTrackColor: SpotifyTokens.textBase,
                        inactiveTrackColor: SpotifyTokens.essentialSubdued,
                        thumbColor: SpotifyTokens.textBase,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 6,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 12,
                        ),
                      ),
                      child: Slider(value: .8, onChanged: (_) {}),
                    ),
                  ),
                  _PlayerIconButton(
                    icon: Icons.fullscreen,
                    tooltip: '全屏',
                    onPressed: onFullScreen,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerIconButton extends StatelessWidget {
  const _PlayerIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 20),
      color: active ? SpotifyTokens.green : SpotifyTokens.textSubdued,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: EdgeInsets.zero,
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.isPlaying, required this.onPressed});

  final bool isPlaying;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpotifyTokens.textBase,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 32,
          child: Icon(
            isPlaying ? Icons.pause : Icons.play_arrow,
            color: SpotifyTokens.black,
            size: 20,
          ),
        ),
      ),
    );
  }
}

String _formatTime(Duration duration) {
  final seconds = duration.inSeconds;
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}
