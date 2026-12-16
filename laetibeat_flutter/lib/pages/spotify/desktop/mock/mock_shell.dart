import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/services/window_service.dart';
import '../widgets/spotify_shortcuts_dialog.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import 'mock_data.dart';
import 'mock_pages.dart';
import 'mock_widgets.dart';

enum _MockRoute { home, search, collection, settings }

enum _MockPanel { nowPlaying, queue }

class MockSpotifyShell extends ConsumerStatefulWidget {
  const MockSpotifyShell({super.key});

  @override
  ConsumerState<MockSpotifyShell> createState() => _MockSpotifyShellState();
}

class _MockSpotifyShellState extends ConsumerState<MockSpotifyShell> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _mainScrollController = ScrollController();
  Timer? _ticker;

  _MockRoute _route = _MockRoute.home;
  MockCollection? _collection;
  String _searchQuery = '';
  bool _leftCollapsed = false;
  bool _leftInitialized = false;
  double? _lastWindowWidth;
  bool _rightVisible = true;
  double _leftWidth = 280;
  double? _rightWidth;
  _MockPanel _panel = _MockPanel.nowPlaying;
  bool _fullscreen = false;
  bool _fullscreenLyrics = false;

  List<MockTrack> _queue = List<MockTrack>.of(mockTracks);
  int _index = 0;
  bool _playing = false;
  Duration _position = Duration.zero;
  bool _shuffle = false;
  bool _repeat = false;
  double _volume = .8;
  final Set<String> _liked = <String>{'t1', 't3', 't6'};

  MockTrack get _current => _queue[_index.clamp(0, _queue.length - 1)];

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_playing) return;
      final duration = _parseDuration(_current.duration);
      if (_position + const Duration(seconds: 1) >= duration) {
        _next();
      } else {
        setState(() => _position += const Duration(seconds: 1));
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width;
    if (!_leftInitialized) {
      _leftInitialized = true;
      _leftCollapsed = width <= 1100;
    } else if (_lastWindowWidth != null &&
        (_lastWindowWidth! > 1100) != (width > 1100)) {
      _leftCollapsed = !_leftCollapsed;
    }
    _lastWindowWidth = width;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _searchController.dispose();
    _mainScrollController.dispose();
    super.dispose();
  }

  Duration _parseDuration(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return const Duration(minutes: 3);
    return Duration(
      minutes: int.tryParse(parts[0]) ?? 3,
      seconds: int.tryParse(parts[1]) ?? 0,
    );
  }

  void _playCollection(MockCollection collection) {
    if (collection.tracks.isEmpty) return;
    setState(() {
      _queue = List<MockTrack>.of(collection.tracks);
      _index = 0;
      _position = Duration.zero;
      _playing = true;
    });
  }

  void _playAt(int index) {
    setState(() {
      _index = index.clamp(0, _queue.length - 1);
      _position = Duration.zero;
      _playing = true;
    });
  }

  void _togglePlay() => setState(() => _playing = !_playing);

  void _next() {
    if (_queue.isEmpty) return;
    setState(() {
      if (_shuffle) {
        _index = (_index + 3) % _queue.length;
      } else if (_repeat && _index == _queue.length - 1) {
        _index = 0;
      } else {
        _index = (_index + 1).clamp(0, _queue.length - 1);
      }
      _position = Duration.zero;
      _playing = true;
    });
  }

  void _previous() {
    if (_queue.isEmpty) return;
    setState(() {
      _index = (_index - 1).clamp(0, _queue.length - 1);
      _position = Duration.zero;
      _playing = true;
    });
  }

  void _toggleLike(MockTrack track) {
    setState(() {
      if (!_liked.add(track.id)) _liked.remove(track.id);
    });
  }

  bool _isLiked(MockTrack track) => _liked.contains(track.id);

  void _openSearch(String query) {
    setState(() {
      _route = _MockRoute.search;
      _searchQuery = query;
    });
  }

  void _goHome() {
    setState(() {
      _route = _MockRoute.home;
      _collection = null;
    });
  }

  void _openCollection(MockCollection collection) {
    setState(() {
      _route = _MockRoute.collection;
      _collection = collection;
    });
  }

  void _back() {
    if (_route != _MockRoute.home) {
      setState(() {
        _route = _MockRoute.home;
        _collection = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final window = ref.read(windowServiceProvider);
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.space): _togglePlay,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, control: true):
            _previous,
        const SingleActivator(LogicalKeyboardKey.arrowRight, control: true):
            _next,
        const SingleActivator(LogicalKeyboardKey.keyS): () =>
            setState(() => _shuffle = !_shuffle),
        const SingleActivator(LogicalKeyboardKey.keyR): () =>
            setState(() => _repeat = !_repeat),
        const SingleActivator(LogicalKeyboardKey.keyQ): () => setState(() {
          _rightVisible = true;
          _panel = _MockPanel.queue;
        }),
        const SingleActivator(LogicalKeyboardKey.keyF): () =>
            setState(() => _fullscreen = true),
        const SingleActivator(LogicalKeyboardKey.slash, shift: true): () =>
            showSpotifyShortcutsDialog(context),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_fullscreen) {
            setState(() => _fullscreen = false);
          } else if (_rightVisible) {
            setState(() => _rightVisible = false);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Stack(
          children: <Widget>[
            Scaffold(
              backgroundColor: SpotifyTokens.black,
              body: Column(
                children: <Widget>[
                  SizedBox(
                    height: 64,
                    child: _MockTopBar(
                      window: window,
                      controller: _searchController,
                      onBack: _back,
                      onHome: _goHome,
                      homeActive: _route == _MockRoute.home,
                      onQueryChanged: (value) => setState(() {
                        _searchQuery = value;
                        if (value.isNotEmpty) _route = _MockRoute.search;
                      }),
                      onSearch: _openSearch,
                      onSettings: () =>
                          setState(() => _route = _MockRoute.settings),
                      onShortcuts: () => showSpotifyShortcutsDialog(context),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder:
                          (BuildContext context, BoxConstraints constraints) {
                            final collapsed = _leftCollapsed;
                            final leftBase = collapsed
                                ? SpotifyTokens.sidebarCollapsedWidth
                                : _leftWidth.clamp(
                                    SpotifyTokens.sidebarWidth,
                                    400.0,
                                  );
                            // Side panels yield before the main view drops below
                            // SpotifyTokens.mainMinWidth.
                            const overhead =
                                SpotifyTokens.panelGap * 4; // padding + 2 resizers + gap
                            final canShowRight =
                                constraints.maxWidth -
                                    overhead -
                                    leftBase -
                                    SpotifyTokens.mainMinWidth >=
                                SpotifyTokens.rightPanelMinWidth;
                            final showRight =
                                _rightVisible && canShowRight;
                            final rightLimit = (constraints.maxWidth -
                                    leftBase -
                                    (showRight
                                        ? SpotifyTokens.mainMinWidth
                                        : 0) -
                                    overhead)
                                .clamp(
                                  SpotifyTokens.rightPanelMinWidth,
                                  SpotifyTokens.rightPanelMaxWidth,
                                );
                            final rightWidth = showRight
                                ? (_rightWidth ??
                                          (constraints.maxWidth * .24))
                                      .clamp(
                                        SpotifyTokens.rightPanelMinWidth,
                                        rightLimit,
                                      )
                                : 0.0;
                            final leftLimit = (constraints.maxWidth -
                                    (showRight ? rightWidth : 0.0) -
                                    SpotifyTokens.mainMinWidth -
                                    overhead)
                                .clamp(
                                  SpotifyTokens.sidebarWidth,
                                  400.0,
                                );
                            final leftWidth = collapsed
                                ? SpotifyTokens.sidebarCollapsedWidth
                                : leftBase.clamp(
                                    SpotifyTokens.sidebarWidth,
                                    leftLimit,
                                  );
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  SizedBox(
                                    width: leftWidth,
                                    child: _MockLibrary(
                                      key: const ValueKey<String>(
                                        'spotify-mock-library-panel',
                                      ),
                                      collapsed: collapsed,
                                      onToggle: () => setState(
                                        () => _leftCollapsed = !_leftCollapsed,
                                      ),
                                      onOpen: _openCollection,
                                    ),
                                  ),
                                  if (!collapsed)
                                    _MockResizer(
                                      key: const ValueKey<String>(
                                        'spotify-mock-resizer-left',
                                      ),
                                      onDrag: (delta) {
                                        final next = _leftWidth + delta;
                                        if (next < 200) {
                                          setState(() {
                                            _leftCollapsed = true;
                                            _leftWidth =
                                                SpotifyTokens.sidebarWidth;
                                          });
                                        } else {
                                          setState(
                                            () => _leftWidth = next.clamp(
                                              SpotifyTokens.sidebarWidth,
                                              400.0,
                                            ),
                                          );
                                        }
                                      },
                                    )
                                  else
                                    const SizedBox(width: 8),
                                  Expanded(
                                    child: _MockMainPanel(
                                      key: const ValueKey<String>(
                                        'spotify-mock-main-panel',
                                      ),
                                      child: _buildMainContent(),
                                    ),
                                  ),
                                  if (showRight) ...<Widget>[
                                    _MockResizer(
                                      key: const ValueKey<String>(
                                        'spotify-mock-resizer-right',
                                      ),
                                      onDrag: (delta) => setState(
                                        () => _rightWidth = (rightWidth - delta)
                                            .clamp(280.0, rightLimit),
                                      ),
                                    ),
                                    SizedBox(
                                      key: const ValueKey<String>(
                                        'spotify-mock-right-panel',
                                      ),
                                      width: rightWidth,
                                      child: _MockRightPanel(
                                        panel: _panel,
                                        current: _current,
                                        queue: _queue,
                                        index: _index,
                                        liked: _isLiked(_current),
                                        onClose: () => setState(
                                          () => _rightVisible = false,
                                        ),
                                        onShowQueue: () => setState(
                                          () => _panel = _MockPanel.queue,
                                        ),
                                        onShowNowPlaying: () => setState(
                                          () => _panel = _MockPanel.nowPlaying,
                                        ),
                                        onPlayAt: _playAt,
                                        onToggleLike: () =>
                                            _toggleLike(_current),
                                        onReorder: (oldIndex, newIndex) {
                                          setState(() {
                                            if (newIndex > oldIndex) newIndex--;
                                            final item = _queue.removeAt(
                                              oldIndex,
                                            );
                                            _queue.insert(newIndex, item);
                                            if (_index > oldIndex) _index--;
                                            if (_index < newIndex) _index++;
                                          });
                                        },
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
                    height: 72,
                    child: _MockPlayerBar(
                      track: _current,
                      playing: _playing,
                      position: _position,
                      duration: _parseDuration(_current.duration),
                      shuffle: _shuffle,
                      repeat: _repeat,
                      volume: _volume,
                      liked: _isLiked(_current),
                      panel: _panel,
                      onTogglePlay: _togglePlay,
                      onPrevious: _previous,
                      onNext: _next,
                      onSeek: (value) => setState(
                        () => _position = Duration(
                          milliseconds:
                              (value *
                                      _parseDuration(
                                        _current.duration,
                                      ).inMilliseconds)
                                  .round(),
                        ),
                      ),
                      onVolume: (value) => setState(() => _volume = value),
                      onShuffle: () => setState(() => _shuffle = !_shuffle),
                      onRepeat: () => setState(() => _repeat = !_repeat),
                      onLike: () => _toggleLike(_current),
                      onNowPlaying: () {
                        if (_rightVisible && _panel == _MockPanel.nowPlaying) {
                          setState(() => _rightVisible = false);
                        } else {
                          setState(() {
                            _rightVisible = true;
                            _panel = _MockPanel.nowPlaying;
                          });
                        }
                      },
                      onQueue: () => setState(() {
                        _rightVisible = true;
                        _panel = _MockPanel.queue;
                      }),
                      onLyrics: () => setState(() {
                        _fullscreen = true;
                        _fullscreenLyrics = true;
                      }),
                      onFullscreen: () => setState(() {
                        _fullscreen = true;
                        _fullscreenLyrics = false;
                      }),
                    ),
                  ),
                ],
              ),
            ),
            if (_fullscreen)
              Positioned.fill(
                child: Material(
                  color: SpotifyTokens.black,
                  child: _MockFullscreen(
                    track: _current,
                    playing: _playing,
                    position: _position,
                    duration: _parseDuration(_current.duration),
                    showLyrics: _fullscreenLyrics,
                    onToggleLyrics: () =>
                        setState(() => _fullscreenLyrics = !_fullscreenLyrics),
                    onClose: () => setState(() => _fullscreen = false),
                    onTogglePlay: _togglePlay,
                    onPrevious: _previous,
                    onNext: _next,
                    onSeek: (value) => setState(
                      () => _position = Duration(
                        milliseconds:
                            (value *
                                    _parseDuration(
                                      _current.duration,
                                    ).inMilliseconds)
                                .round(),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 96,
              child: Center(child: MockToastHost()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent() {
    return switch (_route) {
      _MockRoute.home => MockHomePage(
        onOpen: _openCollection,
        onPlay: _playCollection,
        currentTrackId: _current.id,
      ),
      _MockRoute.search => MockSearchPage(
        query: _searchQuery,
        onOpen: _openCollection,
        onPlay: _playCollection,
        currentTrackId: _current.id,
      ),
      _MockRoute.collection => MockCollectionPage(
        collection: _collection ?? mockCollections.first,
        currentTrackId: _current.id,
        onPlay: _playCollection,
      ),
      _MockRoute.settings => const MockSettingsPage(),
    };
  }
}

class _MockResizer extends StatefulWidget {
  const _MockResizer({super.key, required this.onDrag});

  final ValueChanged<double> onDrag;

  @override
  State<_MockResizer> createState() => _MockResizerState();
}

class _MockResizerState extends State<_MockResizer> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragUpdate: (details) => widget.onDrag(details.delta.dx),
        child: SizedBox(
          width: 8,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 1,
              height: _hovered ? 96 : 32,
              color: _hovered
                  ? SpotifyTokens.textBase
                  : SpotifyTokens.essentialSubdued.withValues(alpha: .4),
            ),
          ),
        ),
      ),
    );
  }
}

class _MockTopBar extends StatelessWidget {
  const _MockTopBar({
    required this.window,
    required this.controller,
    required this.onBack,
    required this.onHome,
    required this.homeActive,
    required this.onQueryChanged,
    required this.onSearch,
    required this.onSettings,
    required this.onShortcuts,
  });

  final WindowService window;
  final TextEditingController controller;
  final VoidCallback onBack;
  final VoidCallback onHome;
  final bool homeActive;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onSearch;
  final VoidCallback onSettings;
  final VoidCallback onShortcuts;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (_) => window.startDragging(),
            onDoubleTap: window.toggleMaximize,
          ),
        ),
        Positioned(
          left: 12,
          top: 0,
          bottom: 0,
          child: Row(
            children: <Widget>[
              _TrafficLight(
                color: const Color(0xFFFF5F57),
                onTap: window.close,
                icon: Icons.close,
              ),
              const SizedBox(width: 8),
              _TrafficLight(
                color: const Color(0xFFFFBD2E),
                onTap: window.minimize,
                icon: Icons.remove,
              ),
              const SizedBox(width: 8),
              _TrafficLight(
                color: const Color(0xFF28C840),
                onTap: window.toggleMaximize,
                icon: Icons.open_in_full,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 80, right: 8),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 120,
                child: Row(
                  children: <Widget>[
                    _CircleButton(
                      icon: Icons.chevron_left,
                      tooltip: '后退',
                      onTap: onBack,
                    ),
                    const SizedBox(width: 8),
                    _CircleButton(
                      icon: Icons.chevron_right,
                      tooltip: '前进',
                      onTap: () {},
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
                        _HomeButton(onTap: onHome, active: homeActive),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: SpotifyTokens.backgroundElevatedBase,
                              borderRadius: BorderRadius.circular(500),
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
                                    controller: controller,
                                    onChanged: onQueryChanged,
                                    onSubmitted: onSearch,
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
                                if (controller.text.isNotEmpty)
                                  IconButton(
                                    tooltip: '清除搜索',
                                    icon: const Icon(Icons.close, size: 16),
                                    color: SpotifyTokens.textSubdued,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 32,
                                      height: 32,
                                    ),
                                    padding: EdgeInsets.zero,
                                    onPressed: () {
                                      controller.clear();
                                      onQueryChanged('');
                                    },
                                  ),
                                Container(
                                  width: 1,
                                  height: 24,
                                  color: Colors.white12,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                                IconButton(
                                  tooltip: '浏览',
                                  icon: const Icon(
                                    Icons.explore_outlined,
                                    size: 20,
                                  ),
                                  color: SpotifyTokens.textSubdued,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 32,
                                    height: 32,
                                  ),
                                  padding: EdgeInsets.zero,
                                  onPressed: () {
                                    controller.clear();
                                    onSearch('');
                                  },
                                ),
                              ],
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
                  if (value == 'settings') onSettings();
                  if (value == 'shortcuts') onShortcuts();
                },
                itemBuilder: (_) => const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'settings', child: Text('设置')),
                  PopupMenuItem<String>(
                    value: 'shortcuts',
                    child: Text('键盘快捷键'),
                  ),
                ],
                child: Container(
                  width: 48,
                  height: 48,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: const BoxDecoration(
                    color: SpotifyTokens.backgroundElevatedBase,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person,
                    color: SpotifyTokens.textSubdued,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrafficLight extends StatefulWidget {
  const _TrafficLight({
    required this.color,
    required this.onTap,
    required this.icon,
  });

  final Color color;
  final VoidCallback onTap;
  final IconData icon;

  @override
  State<_TrafficLight> createState() => _TrafficLightState();
}

class _TrafficLightState extends State<_TrafficLight> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
          ),
          child: _hovered
              ? Icon(widget.icon, size: 8, color: Colors.black54)
              : null,
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: .7),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 32,
            child: Icon(icon, color: SpotifyTokens.textBase, size: 20),
          ),
        ),
      ),
    );
  }
}

class _HomeButton extends StatelessWidget {
  const _HomeButton({required this.onTap, required this.active});

  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpotifyTokens.backgroundElevatedBase,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox.square(
          dimension: 48,
          child: Icon(
            Icons.home_filled,
            color: SpotifyTokens.textSubdued,
            size: 24,
          ),
        ),
      ),
    );
  }
}

class _MockLibrary extends StatefulWidget {
  const _MockLibrary({
    super.key,
    required this.collapsed,
    required this.onToggle,
    required this.onOpen,
  });

  final bool collapsed;
  final VoidCallback onToggle;
  final ValueChanged<MockCollection> onOpen;

  @override
  State<_MockLibrary> createState() => _MockLibraryState();
}

class _MockLibraryState extends State<_MockLibrary> {
  int _filter = 0;
  bool _searchOpen = false;
  String _sort = '最近播放';
  String _view = '列表';
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var visible = mockLibrary
        .where((item) {
          return switch (_filter) {
            1 => item.kind == MockKind.playlist,
            2 => item.kind == MockKind.artist,
            3 => item.kind == MockKind.album,
            _ => true,
          };
        })
        .where((item) {
          final query = _query.trim().toLowerCase();
          if (query.isEmpty) return true;
          return item.title.toLowerCase().contains(query) ||
              item.subtitle.toLowerCase().contains(query);
        })
        .toList(growable: false);
    if (_sort == '字母顺序') {
      visible = List<MockCollection>.of(visible)
        ..sort((a, b) => a.title.compareTo(b.title));
    } else if (_sort == '创建者') {
      visible = List<MockCollection>.of(visible)
        ..sort((a, b) => a.subtitle.compareTo(b.subtitle));
    }

    if (widget.collapsed) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          color: SpotifyTokens.backgroundBase,
          borderRadius: SpotifyTokens.radiusLarger2All,
        ),
        child: Column(
          children: <Widget>[
            IconButton(
              tooltip: '展开音乐库',
              icon: const Icon(Icons.library_music_outlined),
              color: SpotifyTokens.textSubdued,
              onPressed: widget.onToggle,
            ),
            IconButton(
              tooltip: '创建',
              icon: const Icon(Icons.add),
              color: SpotifyTokens.textSubdued,
              onPressed: () {},
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: <Widget>[
                  for (final item in mockLibrary.take(12))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Tooltip(
                        message: item.title,
                        child: InkWell(
                          onTap: () => widget.onOpen(item),
                          child: MockArtwork(
                            color: item.color,
                            icon: item.icon,
                            size: 48,
                            circular: item.kind == MockKind.artist,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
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
                    onTap: widget.onToggle,
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.library_music_outlined,
                          color: SpotifyTokens.textSubdued,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '你的音乐库',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: SpotifyTokens.textSubdued,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: '创建',
                  color: SpotifyTokens.backgroundElevatedHighlight,
                  onSelected: (value) =>
                      showMockToast(value == 'playlist' ? '已创建播放列表' : '已创建文件夹'),
                  itemBuilder: (_) => const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'playlist',
                      child: Text('创建播放列表'),
                    ),
                    PopupMenuItem<String>(
                      value: 'folder',
                      child: Text('创建文件夹'),
                    ),
                  ],
                  child: Material(
                    color: SpotifyTokens.tintedBase,
                    borderRadius: BorderRadius.circular(500),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (var index = 1; index < 4; index++) ...<Widget>[
                    if (index > 1) const SizedBox(width: 8),
                    _MockChip(
                      label: const <String>['', '播放列表', '艺术家', '专辑'][index],
                      selected: _filter == index,
                      onTap: () => setState(
                        () => _filter = _filter == index ? 0 : index,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                IconButton(
                  tooltip: '搜索音乐库',
                  icon: const Icon(Icons.search, size: 20),
                  color: SpotifyTokens.textSubdued,
                  onPressed: () => setState(() => _searchOpen = !_searchOpen),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  tooltip: '排序和视图',
                  color: SpotifyTokens.backgroundElevatedHighlight,
                  onSelected: (value) {
                    const sorts = <String>['最近播放', '字母顺序', '创建者'];
                    const views = <String>['紧凑', '列表', '网格'];
                    if (sorts.contains(value)) {
                      setState(() => _sort = value);
                    } else if (views.contains(value)) {
                      setState(() => _view = value);
                    }
                  },
                  itemBuilder: (_) => const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: '最近播放', child: Text('最近播放')),
                    PopupMenuItem<String>(value: '字母顺序', child: Text('字母顺序')),
                    PopupMenuItem<String>(value: '创建者', child: Text('创建者')),
                    PopupMenuDivider(),
                    PopupMenuItem<String>(value: '紧凑', child: Text('紧凑')),
                    PopupMenuItem<String>(value: '列表', child: Text('列表')),
                    PopupMenuItem<String>(value: '网格', child: Text('网格')),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        Text(
                          _sort,
                          style: const TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          _view == '网格'
                              ? Icons.grid_view
                              : _view == '紧凑'
                              ? Icons.view_list
                              : Icons.format_list_bulleted,
                          size: 16,
                          color: SpotifyTokens.textSubdued,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_searchOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: SpotifyTokens.tintedBase,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.search, size: 14),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(() => _query = value),
                        style: const TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 13,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: '搜索音乐库',
                          hintStyle: TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: _view == '网格'
                ? GridView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: .68,
                        ),
                    itemCount: visible.length,
                    itemBuilder: (BuildContext context, int index) {
                      final item = visible[index];
                      return _MockLibraryGridCard(
                        item: item,
                        onTap: () => widget.onOpen(item),
                      );
                    },
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    itemCount: visible.length,
                    itemBuilder: (BuildContext context, int index) {
                      final item = visible[index];
                      return _MockLibraryRow(
                        item: item,
                        active: index == 0,
                        compact: _view == '紧凑',
                        onTap: () => widget.onOpen(item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _MockLibraryGridCard extends StatelessWidget {
  const _MockLibraryGridCard({required this.item, required this.onTap});

  final MockCollection item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: SpotifyTokens.radiusLargerAll,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return MockArtwork(
                      color: item.color,
                      icon: item.icon,
                      size: constraints.maxWidth,
                      circular: item.kind == MockKind.artist,
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
              Text(
                item.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MockChip extends StatelessWidget {
  const _MockChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? SpotifyTokens.textBase : SpotifyTokens.tintedBase,
      borderRadius: BorderRadius.circular(500),
      child: InkWell(
        borderRadius: BorderRadius.circular(500),
        onTap: onTap,
        child: SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: selected
                      ? SpotifyTokens.black
                      : SpotifyTokens.textBase,
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MockLibraryRow extends StatefulWidget {
  const _MockLibraryRow({
    required this.item,
    required this.active,
    required this.onTap,
    this.compact = false,
  });

  final MockCollection item;
  final bool active;
  final VoidCallback onTap;
  final bool compact;

  @override
  State<_MockLibraryRow> createState() => _MockLibraryRowState();
}

class _MockLibraryRowState extends State<_MockLibraryRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: widget.active
            ? SpotifyTokens.tintedHighlight
            : _hovered
            ? SpotifyTokens.tintedBase
            : Colors.transparent,
        borderRadius: SpotifyTokens.radiusLargerAll,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: SpotifyTokens.radiusLargerAll,
          child: Padding(
            padding: EdgeInsets.all(widget.compact ? 4 : 8),
            child: Row(
              children: <Widget>[
                MockArtwork(
                  color: item.color,
                  icon: item.icon,
                  size: widget.compact ? 40 : 48,
                  circular: item.kind == MockKind.artist,
                ),
                SizedBox(width: widget.compact ? 8 : 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 16,
                          color: SpotifyTokens.textBase,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MockMainPanel extends StatelessWidget {
  const _MockMainPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: ClipRRect(
        borderRadius: SpotifyTokens.radiusLarger2All,
        child: child,
      ),
    );
  }
}

class _MockRightPanel extends StatelessWidget {
  const _MockRightPanel({
    required this.panel,
    required this.current,
    required this.queue,
    required this.index,
    required this.liked,
    required this.onClose,
    required this.onShowQueue,
    required this.onShowNowPlaying,
    required this.onPlayAt,
    required this.onToggleLike,
    required this.onReorder,
  });

  final _MockPanel panel;
  final MockTrack current;
  final List<MockTrack> queue;
  final int index;
  final bool liked;
  final VoidCallback onClose;
  final VoidCallback onShowQueue;
  final VoidCallback onShowNowPlaying;
  final ValueChanged<int> onPlayAt;
  final VoidCallback onToggleLike;
  final ReorderCallback onReorder;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: switch (panel) {
        _MockPanel.nowPlaying => _MockNowPlaying(
          current: current,
          upNext: queue.skip(index + 1).take(3).toList(growable: false),
          liked: liked,
          onClose: onClose,
          onShowQueue: onShowQueue,
          onToggleLike: onToggleLike,
          onPlayAt: (offset) => onPlayAt(index + 1 + offset),
        ),
        _MockPanel.queue => _MockQueue(
          queue: queue,
          index: index,
          onClose: onClose,
          onShowNowPlaying: onShowNowPlaying,
          onPlayAt: onPlayAt,
          onReorder: onReorder,
        ),
      },
    );
  }
}

class _MockNowPlaying extends StatelessWidget {
  const _MockNowPlaying({
    required this.current,
    required this.upNext,
    required this.liked,
    required this.onClose,
    required this.onShowQueue,
    required this.onToggleLike,
    required this.onPlayAt,
  });

  final MockTrack current;
  final List<MockTrack> upNext;
  final bool liked;
  final VoidCallback onClose;
  final VoidCallback onShowQueue;
  final VoidCallback onToggleLike;
  final ValueChanged<int> onPlayAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  current.album,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: '更多',
                icon: const Icon(Icons.more_horiz),
                color: SpotifyTokens.textSubdued,
                onPressed: () {},
              ),
              IconButton(
                tooltip: '关闭',
                icon: const Icon(Icons.close),
                color: SpotifyTokens.textSubdued,
                onPressed: onClose,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: <Widget>[
              AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return MockArtwork(
                      color: current.color,
                      icon: Icons.music_note,
                      size: constraints.maxWidth,
                      radius: SpotifyTokens.radiusLarger2All,
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          current.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          current.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: SpotifyTokens.textSubdued,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '喜欢',
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                      color: liked
                          ? SpotifyTokens.green
                          : SpotifyTokens.textSubdued,
                    ),
                    onPressed: onToggleLike,
                  ),
                  IconButton(
                    tooltip: '添加到播放列表',
                    icon: const Icon(Icons.add_circle_outline),
                    color: SpotifyTokens.textSubdued,
                    onPressed: () {},
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: SpotifyTokens.backgroundHighlight,
                  borderRadius: SpotifyTokens.radiusLarger2All,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            '歌词',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(onPressed: () {}, child: const Text('全屏')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '当前歌词会显示在这里\n下一句歌词会显示在这里',
                      style: TextStyle(
                        color: SpotifyTokens.textSubdued,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: const BoxDecoration(
                  color: SpotifyTokens.backgroundHighlight,
                  borderRadius: SpotifyTokens.radiusLarger2All,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          MockArtwork(
                            color: current.color,
                            icon: Icons.person,
                            size: 300,
                            radius: BorderRadius.zero,
                          ),
                          Container(color: Colors.black38),
                          const Positioned(
                            left: 16,
                            top: 16,
                            child: Text(
                              '关于艺术家',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            current.artist,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            '这位艺术家的简介会显示在这里。Spotify 的 About the artist 卡片由照片、名字和简介组成。',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: SpotifyTokens.textSubdued,
                              fontSize: 14,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: SpotifyTokens.backgroundHighlight,
                  borderRadius: SpotifyTokens.radiusLarger2All,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            '接下来',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: onShowQueue,
                          child: const Text('打开队列'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (upNext.isEmpty)
                      const Text(
                        '队列里没有更多歌曲。',
                        style: TextStyle(
                          color: SpotifyTokens.textSubdued,
                          fontSize: 14,
                        ),
                      )
                    else
                      for (var index = 0; index < upNext.length; index++)
                        _MockQueueRow(
                          track: upNext[index],
                          onTap: () => onPlayAt(index),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MockQueue extends StatelessWidget {
  const _MockQueue({
    required this.queue,
    required this.index,
    required this.onClose,
    required this.onShowNowPlaying,
    required this.onPlayAt,
    required this.onReorder,
  });

  final List<MockTrack> queue;
  final int index;
  final VoidCallback onClose;
  final VoidCallback onShowNowPlaying;
  final ValueChanged<int> onPlayAt;
  final ReorderCallback onReorder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nextCount = queue.length - index - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: <Widget>[
              Expanded(child: Text('队列', style: theme.textTheme.titleMedium)),
              TextButton(
                onPressed: onShowNowPlaying,
                child: const Text('正在播放'),
              ),
              IconButton(
                tooltip: '关闭',
                icon: const Icon(Icons.close),
                color: SpotifyTokens.textSubdued,
                onPressed: onClose,
              ),
            ],
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 8, 8, 4),
                  child: Text(
                    '正在播放',
                    style: TextStyle(
                      color: SpotifyTokens.textSubdued,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _MockQueueRow(
                  track: queue[index],
                  active: true,
                  onTap: () => onPlayAt(index),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 16, 8, 4),
                  child: Text(
                    '接下来',
                    style: TextStyle(
                      color: SpotifyTokens.textSubdued,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            itemCount: nextCount < 0 ? 0 : nextCount,
            onReorder: (int oldIndex, int newIndex) =>
                onReorder(oldIndex + index + 1, newIndex + index + 1),
            itemBuilder: (BuildContext context, int i) {
              final track = queue[index + 1 + i];
              return _MockQueueRow(
                key: ValueKey<String>('$i-${track.id}'),
                track: track,
                onTap: () => onPlayAt(index + 1 + i),
                trailing: ReorderableDragStartListener(
                  index: i,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.drag_handle,
                      size: 18,
                      color: SpotifyTokens.textSubdued,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MockQueueRow extends StatelessWidget {
  const _MockQueueRow({
    super.key,
    required this.track,
    required this.onTap,
    this.active = false,
    this.trailing,
  });

  final MockTrack track;
  final VoidCallback onTap;
  final bool active;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: SpotifyTokens.radiusBaseAll,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: <Widget>[
            MockArtwork(
              color: track.color,
              icon: Icons.music_note,
              size: 48,
              radius: SpotifyTokens.radiusBaseAll,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: active
                          ? SpotifyTokens.green
                          : SpotifyTokens.textBase,
                    ),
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

class _MockPlayerBar extends StatelessWidget {
  const _MockPlayerBar({
    required this.track,
    required this.playing,
    required this.position,
    required this.duration,
    required this.shuffle,
    required this.repeat,
    required this.volume,
    required this.liked,
    required this.panel,
    required this.onTogglePlay,
    required this.onPrevious,
    required this.onNext,
    required this.onSeek,
    required this.onVolume,
    required this.onShuffle,
    required this.onRepeat,
    required this.onLike,
    required this.onNowPlaying,
    required this.onQueue,
    required this.onLyrics,
    required this.onFullscreen,
  });

  final MockTrack track;
  final bool playing;
  final Duration position;
  final Duration duration;
  final bool shuffle;
  final bool repeat;
  final double volume;
  final bool liked;
  final _MockPanel panel;
  final VoidCallback onTogglePlay;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<double> onSeek;
  final ValueChanged<double> onVolume;
  final VoidCallback onShuffle;
  final VoidCallback onRepeat;
  final VoidCallback onLike;
  final VoidCallback onNowPlaying;
  final VoidCallback onQueue;
  final VoidCallback onLyrics;
  final VoidCallback onFullscreen;

  String _time(Duration value) {
    final minutes = value.inMinutes;
    final seconds = value.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxMs = duration.inMilliseconds;
    final progress = maxMs <= 0
        ? 0.0
        : (position.inMilliseconds / maxMs).clamp(0.0, 1.0);
    final windowWidth = MediaQuery.sizeOf(context).width;
    final compact = windowWidth < 1100;
    final narrow = windowWidth < 900;

    return ColoredBox(
      color: SpotifyTokens.black,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Spotify: minmax(180px, 1fr) min(40%, 722px) minmax(180px, 1fr)
          final centerWidth = math.min(constraints.maxWidth * .4, 722.0);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Row(
                    children: <Widget>[
                      MockArtwork(
                        color: track.color,
                        icon: Icons.music_note,
                        size: 56,
                        radius: SpotifyTokens.radiusBaseAll,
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
                      if (!compact)
                        IconButton(
                          tooltip: '喜欢',
                          icon: Icon(
                            liked ? Icons.favorite : Icons.favorite_border,
                            size: 20,
                            color: liked
                                ? SpotifyTokens.green
                                : SpotifyTokens.textSubdued,
                          ),
                          onPressed: onLike,
                        ),
                      if (!compact)
                        IconButton(
                          tooltip: '更多',
                          icon: const Icon(Icons.more_horiz, size: 20),
                          color: SpotifyTokens.textSubdued,
                          onPressed: () {},
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: centerWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          _PlayerIcon(
                            icon: Icons.shuffle,
                            active: shuffle,
                            onTap: onShuffle,
                          ),
                          const SizedBox(width: 8),
                          _PlayerIcon(
                            icon: Icons.skip_previous,
                            onTap: onPrevious,
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: SpotifyTokens.textBase,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: onTogglePlay,
                              child: SizedBox.square(
                                dimension: 32,
                                child: Icon(
                                  playing ? Icons.pause : Icons.play_arrow,
                                  color: SpotifyTokens.black,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _PlayerIcon(icon: Icons.skip_next, onTap: onNext),
                          const SizedBox(width: 8),
                          _PlayerIcon(
                            icon: repeat ? Icons.repeat_one : Icons.repeat,
                            active: repeat,
                            onTap: onRepeat,
                          ),
                        ],
                      ),
                      Row(
                        children: <Widget>[
                          SizedBox(
                            width: 50,
                            child: Text(
                              _time(position),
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
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 12,
                                ),
                              ),
                              child: Slider(value: progress, onChanged: onSeek),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 50,
                            child: Text(
                              _time(duration),
                              style: theme.textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      _PlayerIcon(
                        icon: Icons.now_widgets_outlined,
                        active: panel == _MockPanel.nowPlaying,
                        onTap: onNowPlaying,
                      ),
                      if (!narrow)
                        _PlayerIcon(
                          icon: Icons.lyrics_outlined,
                          onTap: onLyrics,
                        ),
                      _PlayerIcon(
                        icon: Icons.queue_music,
                        active: panel == _MockPanel.queue,
                        onTap: onQueue,
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.volume_up_outlined,
                        size: 20,
                        color: SpotifyTokens.textSubdued,
                      ),
                      if (!compact) ...<Widget>[
                        const SizedBox(width: 4),
                        SizedBox(
                          width: 93,
                          child: SliderTheme(
                            data: SliderThemeData(
                              trackHeight: 4,
                              activeTrackColor: SpotifyTokens.textBase,
                              inactiveTrackColor:
                                  SpotifyTokens.essentialSubdued,
                              thumbColor: SpotifyTokens.textBase,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 12,
                              ),
                            ),
                            child: Slider(value: volume, onChanged: onVolume),
                          ),
                        ),
                      ],
                      if (!narrow)
                        _PlayerIcon(
                          icon: Icons.fullscreen,
                          onTap: onFullscreen,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PlayerIcon extends StatelessWidget {
  const _PlayerIcon({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 20),
      color: active ? SpotifyTokens.green : SpotifyTokens.textSubdued,
      onPressed: onTap,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: EdgeInsets.zero,
    );
  }
}

class _MockFullscreen extends StatelessWidget {
  const _MockFullscreen({
    required this.track,
    required this.playing,
    required this.position,
    required this.duration,
    required this.showLyrics,
    required this.onToggleLyrics,
    required this.onClose,
    required this.onTogglePlay,
    required this.onPrevious,
    required this.onNext,
    required this.onSeek,
  });

  final MockTrack track;
  final bool playing;
  final Duration position;
  final Duration duration;
  final bool showLyrics;
  final VoidCallback onToggleLyrics;
  final VoidCallback onClose;
  final VoidCallback onTogglePlay;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<double> onSeek;

  String _time(Duration value) {
    final minutes = value.inMinutes;
    final seconds = value.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds;
    final progress = maxMs <= 0
        ? 0.0
        : (position.inMilliseconds / maxMs).clamp(0.0, 1.0);
    return ColoredBox(
      color: SpotifyTokens.black,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: showLyrics
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(96, 96, 96, 220),
                    children: const <Widget>[
                      Text(
                        '这里是歌词\n\n'
                        '随着播放进度高亮\n'
                        '第二行歌词\n'
                        '第三行歌词\n'
                        '第四行歌词\n'
                        '第五行歌词',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 32,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: MockArtwork(
                      color: track.color,
                      icon: Icons.music_note,
                      size: 420,
                      radius: SpotifyTokens.radiusLarger2All,
                    ),
                  ),
          ),
          Positioned(
            left: 24,
            right: 24,
            top: 20,
            child: Row(
              children: <Widget>[
                IconButton(
                  tooltip: '退出全屏',
                  icon: const Icon(
                    Icons.keyboard_arrow_down,
                    color: SpotifyTokens.textBase,
                    size: 32,
                  ),
                  onPressed: onClose,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '正在播放',
                    style: TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: showLyrics ? '显示封面' : '显示歌词',
                  icon: Icon(
                    showLyrics ? Icons.album : Icons.lyrics_outlined,
                    color: SpotifyTokens.textBase,
                  ),
                  onPressed: onToggleLyrics,
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: Colors.black.withValues(alpha: .45),
              padding: const EdgeInsets.fromLTRB(32, 24, 32, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              track.title,
                              style: const TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              track.artist,
                              style: const TextStyle(
                                color: SpotifyTokens.textSubdued,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.favorite_border),
                        color: SpotifyTokens.textSubdued,
                        onPressed: () {},
                      ),
                      IconButton(
                        icon: const Icon(Icons.more_horiz),
                        color: SpotifyTokens.textSubdued,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      SizedBox(
                        width: 50,
                        child: Text(
                          _time(position),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Slider(value: progress, onChanged: onSeek),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 50,
                        child: Text(
                          _time(duration),
                          style: const TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      IconButton(
                        icon: const Icon(Icons.shuffle),
                        color: SpotifyTokens.textSubdued,
                        onPressed: () {},
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_previous, size: 30),
                        color: SpotifyTokens.textBase,
                        onPressed: onPrevious,
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: SpotifyTokens.textBase,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onTogglePlay,
                          child: SizedBox.square(
                            dimension: 48,
                            child: Icon(
                              playing ? Icons.pause : Icons.play_arrow,
                              color: SpotifyTokens.black,
                              size: 30,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.skip_next, size: 30),
                        color: SpotifyTokens.textBase,
                        onPressed: onNext,
                      ),
                      IconButton(
                        icon: const Icon(Icons.repeat),
                        color: SpotifyTokens.textSubdued,
                        onPressed: () {},
                      ),
                    ],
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
