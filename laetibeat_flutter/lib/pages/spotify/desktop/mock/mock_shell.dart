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
                      browseActive:
                          _route == _MockRoute.search &&
                          _searchQuery.trim().isEmpty,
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
                                SpotifyTokens.panelGap *
                                4; // padding + 2 resizers + gap
                            final canShowRight =
                                constraints.maxWidth -
                                    overhead -
                                    leftBase -
                                    SpotifyTokens.mainMinWidth >=
                                SpotifyTokens.rightPanelMinWidth;
                            final showRight = _rightVisible && canShowRight;
                            final rightLimit =
                                (constraints.maxWidth -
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
                                ? (_rightWidth ?? (constraints.maxWidth * .24))
                                      .clamp(
                                        SpotifyTokens.rightPanelMinWidth,
                                        rightLimit,
                                      )
                                : 0.0;
                            final leftLimit =
                                (constraints.maxWidth -
                                        (showRight ? rightWidth : 0.0) -
                                        SpotifyTokens.mainMinWidth -
                                        overhead)
                                    .clamp(SpotifyTokens.sidebarWidth, 400.0);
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
    required this.browseActive,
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
  final bool browseActive;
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
          padding: const EdgeInsets.only(left: 80),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: SpotifyTokens.topBarNavWidth,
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
                    constraints: const BoxConstraints(
                      maxWidth: SpotifyTokens.topBarCenterMaxWidth,
                    ),
                    child: Row(
                      children: <Widget>[
                        _HomeButton(onTap: onHome, active: homeActive),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MockSearchBox(
                            controller: controller,
                            browseActive: browseActive,
                            onChanged: onQueryChanged,
                            onSubmitted: onSearch,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _MockAvatarMenu(onSettings: onSettings, onShortcuts: onShortcuts),
            ],
          ),
        ),
      ],
    );
  }
}

class _MockSearchBox extends StatefulWidget {
  const _MockSearchBox({
    required this.controller,
    required this.browseActive,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool browseActive;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  State<_MockSearchBox> createState() => _MockSearchBoxState();
}

class _MockSearchBoxState extends State<_MockSearchBox> {
  final FocusNode _focusNode = FocusNode();
  bool _hovered = false;
  bool _focused = false;
  bool _browseHovered = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (_focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _hovered || _focused;
    final background = active
        ? SpotifyTokens.backgroundElevatedHighlight
        : SpotifyTokens.backgroundElevatedBase;
    final borderColor = _focused
        ? SpotifyTokens.textBase
        : _hovered
        ? SpotifyTokens.borderSubtle
        : Colors.transparent;
    final iconColor = _focused
        ? SpotifyTokens.textBase
        : SpotifyTokens.textSubdued;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        height: SpotifyTokens.searchBoxHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(500),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(500),
          border: Border.all(color: borderColor, width: _focused ? 2 : 1),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.search, color: iconColor, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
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
            if (widget.controller.text.isNotEmpty) ...<Widget>[
              const SizedBox(width: 4),
              SizedBox(
                width: 32,
                height: 32,
                child: IconButton(
                  tooltip: '清除搜索',
                  icon: const Icon(Icons.close, size: 16),
                  color: SpotifyTokens.textSubdued,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    widget.controller.clear();
                    widget.onChanged('');
                    _focusNode.requestFocus();
                  },
                ),
              ),
            ],
            const SizedBox(width: 12),
            Container(
              width: 1,
              height: 24,
              color: SpotifyTokens.essentialSubdued,
            ),
            const SizedBox(width: 12),
            MouseRegion(
              onEnter: (_) => setState(() => _browseHovered = true),
              onExit: (_) => setState(() => _browseHovered = false),
              child: SizedBox(
                width: 32,
                height: 32,
                child: IconButton(
                  tooltip: '浏览',
                  icon: Icon(
                    widget.browseActive
                        ? Icons.explore
                        : Icons.explore_outlined,
                    size: 20,
                    color: widget.browseActive || _browseHovered
                        ? SpotifyTokens.textBase
                        : iconColor,
                  ),
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    widget.controller.clear();
                    widget.onSubmitted('');
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MockAvatarMenu extends StatefulWidget {
  const _MockAvatarMenu({required this.onSettings, required this.onShortcuts});

  final VoidCallback onSettings;
  final VoidCallback onShortcuts;

  @override
  State<_MockAvatarMenu> createState() => _MockAvatarMenuState();
}

class _MockAvatarMenuState extends State<_MockAvatarMenu> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: PopupMenuButton<String>(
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
          width: SpotifyTokens.avatarSize,
          height: SpotifyTokens.avatarSize,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _hovered
                ? SpotifyTokens.backgroundElevatedHighlight
                : SpotifyTokens.backgroundElevatedBase,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.person,
            size: 20,
            color: _hovered
                ? SpotifyTokens.textBase
                : SpotifyTokens.textSubdued,
          ),
        ),
      ),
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

class _HomeButton extends StatefulWidget {
  const _HomeButton({required this.onTap, required this.active});

  final VoidCallback onTap;
  final bool active;

  @override
  State<_HomeButton> createState() => _HomeButtonState();
}

class _HomeButtonState extends State<_HomeButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.04 : 1,
        duration: const Duration(milliseconds: 100),
        child: Material(
          color: _hovered
              ? SpotifyTokens.backgroundElevatedHighlight
              : SpotifyTokens.backgroundElevatedBase,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onTap,
            child: SizedBox.square(
              dimension: SpotifyTokens.homeButtonSize,
              child: Icon(
                widget.active ? Icons.home : Icons.home_outlined,
                color: _hovered || widget.active
                    ? SpotifyTokens.textBase
                    : SpotifyTokens.textSubdued,
                size: 24,
              ),
            ),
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
  bool _headerHovered = false;
  bool _searchHovered = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: <Widget>[
                  _MockLibraryIconButton(
                    tooltip: '展开音乐库',
                    icon: Icons.library_music_outlined,
                    onTap: widget.onToggle,
                  ),
                  const SizedBox(height: 8),
                  const _MockCreateButton(iconOnly: true),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
                children: <Widget>[
                  for (final item in mockLibrary.take(12))
                    Tooltip(
                      message: item.title,
                      child: InkWell(
                        borderRadius: SpotifyTokens.radiusLargerAll,
                        onTap: () => widget.onOpen(item),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: MockArtwork(
                            color: item.color,
                            icon: item.icon,
                            size: SpotifyTokens.libraryItemArtworkSize,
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
          SizedBox(
            height: SpotifyTokens.libraryHeaderHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: MouseRegion(
                      onEnter: (_) => setState(() => _headerHovered = true),
                      onExit: (_) => setState(() => _headerHovered = false),
                      child: InkWell(
                        borderRadius: SpotifyTokens.radiusLargerAll,
                        onTap: widget.onToggle,
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.library_music_outlined,
                              color: _headerHovered
                                  ? SpotifyTokens.textBase
                                  : SpotifyTokens.textSubdued,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '你的音乐库',
                              style: TextStyle(
                                color: _headerHovered
                                    ? SpotifyTokens.textBase
                                    : SpotifyTokens.textSubdued,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const _MockCreateButton(),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  if (_filter != 0) ...<Widget>[
                    _MockChip(
                      label: '清除筛选',
                      selected: false,
                      roundClear: true,
                      onTap: () => setState(() => _filter = 0),
                    ),
                    const SizedBox(width: 8),
                  ],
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
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: <Widget>[
                if (!_searchOpen)
                  MouseRegion(
                    onEnter: (_) => setState(() => _searchHovered = true),
                    onExit: (_) => setState(() => _searchHovered = false),
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        tooltip: '搜索音乐库',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: _searchHovered
                              ? SpotifyTokens.tintedBase
                              : Colors.transparent,
                        ),
                        icon: Icon(
                          Icons.search,
                          size: 24,
                          color: _searchHovered
                              ? SpotifyTokens.textBase
                              : SpotifyTokens.textSubdued,
                        ),
                        onPressed: () =>
                            setState(() => _searchOpen = !_searchOpen),
                      ),
                    ),
                  )
                else ...<Widget>[
                  Expanded(
                    child: Container(
                      height: SpotifyTokens.librarySearchHeight,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: SpotifyTokens.tintedHighlight,
                        borderRadius: SpotifyTokens.radiusBaseAll,
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.search,
                            size: 14,
                            color: SpotifyTokens.textSubdued,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              autofocus: true,
                              onChanged: (value) =>
                                  setState(() => _query = value),
                              style: const TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 14,
                              ),
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: '搜索音乐库',
                                hintStyle: TextStyle(
                                  color: SpotifyTokens.textSubdued,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          if (_query.isNotEmpty)
                            InkWell(
                              onTap: () => setState(() {
                                _searchController.clear();
                                _query = '';
                              }),
                              child: const Icon(
                                Icons.close,
                                size: 14,
                                color: SpotifyTokens.textSubdued,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (!_searchOpen) const Spacer(),
                _MockSortMenu(
                  sort: _sort,
                  view: _view,
                  onSelected: (value) {
                    const sorts = <String>['最近播放', '字母顺序', '创建者'];
                    const views = <String>['紧凑', '列表', '网格'];
                    if (sorts.contains(value)) {
                      setState(() => _sort = value);
                    } else if (views.contains(value)) {
                      setState(() => _view = value);
                    }
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: _view == '网格'
                ? LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final inner = constraints.maxWidth - 8;
                          final columns =
                              ((inner + 8) /
                                      (SpotifyTokens.libraryGridMinTileWidth +
                                          8))
                                  .floor()
                                  .clamp(1, 8);
                          final tileWidth =
                              (inner - 8 * (columns - 1)) / columns;
                          return GridView.builder(
                            padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  mainAxisExtent: tileWidth + 48,
                                ),
                            itemCount: visible.length,
                            itemBuilder: (BuildContext context, int index) {
                              final item = visible[index];
                              return _MockLibraryGridCard(
                                item: item,
                                onTap: () => widget.onOpen(item),
                              );
                            },
                          );
                        },
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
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

class _MockLibraryIconButton extends StatefulWidget {
  const _MockLibraryIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_MockLibraryIconButton> createState() => _MockLibraryIconButtonState();
}

class _MockLibraryIconButtonState extends State<_MockLibraryIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: SizedBox(
        width: 32,
        height: 32,
        child: IconButton(
          tooltip: widget.tooltip,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          style: IconButton.styleFrom(
            backgroundColor: _hovered
                ? SpotifyTokens.tintedBase
                : Colors.transparent,
          ),
          icon: Icon(
            widget.icon,
            size: 24,
            color: _hovered
                ? SpotifyTokens.textBase
                : SpotifyTokens.textSubdued,
          ),
          onPressed: widget.onTap,
        ),
      ),
    );
  }
}

class _MockCreateButton extends StatefulWidget {
  const _MockCreateButton({this.iconOnly = false});

  final bool iconOnly;

  @override
  State<_MockCreateButton> createState() => _MockCreateButtonState();
}

class _MockCreateButtonState extends State<_MockCreateButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: PopupMenuButton<String>(
        tooltip: '创建',
        padding: EdgeInsets.zero,
        color: SpotifyTokens.backgroundElevatedHighlight,
        onSelected: (value) =>
            showMockToast(value == 'playlist' ? '已创建播放列表' : '已创建文件夹'),
        itemBuilder: (_) => const <PopupMenuEntry<String>>[
          PopupMenuItem<String>(value: 'playlist', child: Text('创建播放列表')),
          PopupMenuItem<String>(value: 'folder', child: Text('创建文件夹')),
        ],
        child: Container(
          height: 32,
          width: widget.iconOnly ? 32 : null,
          padding: widget.iconOnly
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(12, 0, 16, 0),
          decoration: BoxDecoration(
            color: _hovered
                ? SpotifyTokens.tintedHighlight
                : SpotifyTokens.tintedBase,
            borderRadius: BorderRadius.circular(500),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(Icons.add, size: 16),
              if (!widget.iconOnly) ...<Widget>[
                const SizedBox(width: 6),
                const Text(
                  '创建',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MockSortMenu extends StatefulWidget {
  const _MockSortMenu({
    required this.sort,
    required this.view,
    required this.onSelected,
  });

  final String sort;
  final String view;
  final ValueChanged<String> onSelected;

  @override
  State<_MockSortMenu> createState() => _MockSortMenuState();
}

class _MockSortMenuState extends State<_MockSortMenu> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = _hovered ? SpotifyTokens.textBase : SpotifyTokens.textSubdued;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: PopupMenuButton<String>(
        tooltip: '排序和视图',
        padding: EdgeInsets.zero,
        color: SpotifyTokens.backgroundElevatedHighlight,
        onSelected: widget.onSelected,
        itemBuilder: (_) => const <PopupMenuEntry<String>>[
          PopupMenuItem<String>(value: '最近播放', child: Text('最近播放')),
          PopupMenuItem<String>(value: '字母顺序', child: Text('字母顺序')),
          PopupMenuItem<String>(value: '创建者', child: Text('创建者')),
          PopupMenuDivider(),
          PopupMenuItem<String>(value: '紧凑', child: Text('紧凑')),
          PopupMenuItem<String>(value: '列表', child: Text('列表')),
          PopupMenuItem<String>(value: '网格', child: Text('网格')),
        ],
        child: AnimatedScale(
          scale: _hovered ? 1.04 : 1,
          duration: const Duration(milliseconds: 100),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(widget.sort, style: TextStyle(color: color, fontSize: 14)),
                const SizedBox(width: 6),
                Icon(
                  widget.view == '网格'
                      ? Icons.grid_view
                      : widget.view == '紧凑'
                      ? Icons.view_list
                      : Icons.format_list_bulleted,
                  size: 16,
                  color: color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MockLibraryGridCard extends StatefulWidget {
  const _MockLibraryGridCard({required this.item, required this.onTap});

  final MockCollection item;
  final VoidCallback onTap;

  @override
  State<_MockLibraryGridCard> createState() => _MockLibraryGridCardState();
}

class _MockLibraryGridCardState extends State<_MockLibraryGridCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered ? SpotifyTokens.tintedBase : Colors.transparent,
        borderRadius: SpotifyTokens.radiusLargerAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AspectRatio(
                  aspectRatio: 1,
                  child: MockArtwork(
                    color: item.color,
                    icon: item.icon,
                    size: 100,
                    circular: item.kind == MockKind.artist,
                    shadow: const <BoxShadow>[SpotifyTokens.cardShadow],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 20,
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 14,
                    ),
                  ),
                ),
                Text(
                  item.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SpotifyTokens.textSubdued,
                    fontSize: 13,
                    height: 1.2,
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

class _MockChip extends StatelessWidget {
  const _MockChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.roundClear = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool roundClear;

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
          width: roundClear ? 32 : null,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: roundClear ? 0 : 12),
            child: Center(
              child: roundClear
                  ? const Icon(
                      Icons.close,
                      size: 12,
                      color: SpotifyTokens.textBase,
                    )
                  : Text(
                      label,
                      style: TextStyle(
                        color: selected
                            ? SpotifyTokens.black
                            : SpotifyTokens.textBase,
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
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
    final item = widget.item;
    final compact = widget.compact;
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
          child: compact
              ? ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: SpotifyTokens.libraryCompactMinHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        Flexible(
                          flex: 2,
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SpotifyTokens.textBase,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          '•',
                          style: TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SpotifyTokens.textSubdued,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: <Widget>[
                      MockArtwork(
                        color: item.color,
                        icon: item.icon,
                        size: SpotifyTokens.libraryItemArtworkSize,
                        circular: item.kind == MockKind.artist,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                color: SpotifyTokens.textBase,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                color: SpotifyTokens.textSubdued,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: SpotifyTokens.rightPanelHeaderHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    current.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '更多',
                  icon: const Icon(Icons.more_horiz, size: 20),
                  color: SpotifyTokens.textSubdued,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: () {},
                ),
                IconButton(
                  tooltip: '关闭',
                  icon: const Icon(Icons.close, size: 20),
                  color: SpotifyTokens.textSubdued,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: onClose,
                ),
              ],
            ),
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
                      shadow: const <BoxShadow>[SpotifyTokens.cardShadow],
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
                          style: const TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: SpotifyTokens.npTitleSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.24,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          current.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: '添加到播放列表',
                    icon: const Icon(Icons.add_circle_outline, size: 24),
                    color: SpotifyTokens.textSubdued,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: () {},
                  ),
                  IconButton(
                    tooltip: '喜欢',
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                      size: 24,
                      color: liked
                          ? SpotifyTokens.green
                          : SpotifyTokens.textSubdued,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: onToggleLike,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: SpotifyTokens.lyricsBackground,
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
                              color: SpotifyTokens.textBase,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {},
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const Text('全屏'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '当前歌词会显示在这里\n下一句歌词会显示在这里',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        letterSpacing: -.24,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: const BoxDecoration(
                  color: SpotifyTokens.backgroundElevatedBase,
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
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment(0, .1),
                                colors: <Color>[
                                  Color(0x99000000),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                          const Positioned(
                            left: 16,
                            top: 16,
                            child: Text(
                              '关于艺术家',
                              style: TextStyle(
                                color: SpotifyTokens.textBase,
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
                              color: SpotifyTokens.textBase,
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
                decoration: const BoxDecoration(
                  color: SpotifyTokens.backgroundElevatedBase,
                  borderRadius: SpotifyTokens.radiusLarger2All,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      child: Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              '接下来',
                              style: TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: onShowQueue,
                            style: TextButton.styleFrom(
                              foregroundColor: SpotifyTokens.textSubdued,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('打开队列'),
                          ),
                        ],
                      ),
                    ),
                    if (upNext.isEmpty)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          '队列里没有更多歌曲。',
                          style: TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 14,
                          ),
                        ),
                      )
                    else
                      for (var index = 0; index < upNext.length; index++)
                        _MockQueueRow(
                          track: upNext[index],
                          padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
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
    final nextCount = queue.length - index - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: SpotifyTokens.rightPanelHeaderHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    '队列',
                    style: TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  icon: const Icon(Icons.close, size: 20),
                  color: SpotifyTokens.textSubdued,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: onClose,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 4),
                  child: Text(
                    '正在播放',
                    style: TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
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
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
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

class _MockQueueRow extends StatefulWidget {
  const _MockQueueRow({
    super.key,
    required this.track,
    required this.onTap,
    this.active = false,
    this.trailing,
    this.padding = const EdgeInsets.all(8),
  });

  final MockTrack track;
  final VoidCallback onTap;
  final bool active;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  State<_MockQueueRow> createState() => _MockQueueRowState();
}

class _MockQueueRowState extends State<_MockQueueRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered ? SpotifyTokens.tintedBase : Colors.transparent,
        borderRadius: SpotifyTokens.radiusBaseAll,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: SpotifyTokens.radiusBaseAll,
          child: Padding(
            padding: widget.padding,
            child: Row(
              children: <Widget>[
                MockArtwork(
                  color: track.color,
                  icon: Icons.music_note,
                  size: SpotifyTokens.queueRowArtworkSize,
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
                        style: TextStyle(
                          color: widget.active
                              ? SpotifyTokens.green
                              : SpotifyTokens.textBase,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SpotifyTokens.textSubdued,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.trailing != null)
                  widget.trailing!
                else
                  SizedBox(
                    width: 24,
                    child: AnimatedOpacity(
                      opacity: _hovered ? 1 : 0,
                      duration: const Duration(milliseconds: 120),
                      child: const Icon(
                        Icons.more_horiz,
                        size: 16,
                        color: SpotifyTokens.textSubdued,
                      ),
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

  Widget _timeText(String value, {bool alignRight = false}) {
    return Text(
      value,
      textAlign: alignRight ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        color: SpotifyTokens.textSubdued,
        fontSize: 12,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds;
    final progress = maxMs <= 0
        ? 0.0
        : (position.inMilliseconds / maxMs).clamp(0.0, 1.0);
    final windowWidth = MediaQuery.sizeOf(context).width;
    final showVolume = windowWidth > SpotifyTokens.playerVolumeHideWidth;

    return ColoredBox(
      color: SpotifyTokens.black,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Spotify: minmax(180px, 1fr) min(40%, 722px) minmax(180px, 1fr)
          final contentWidth = constraints.maxWidth - 16;
          final centerWidth = math.min(contentWidth * .4, 722.0);
          final sideWidth = (contentWidth - centerWidth) / 2;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: sideWidth,
                  child: Row(
                    children: <Widget>[
                      MockArtwork(
                        color: track.color,
                        icon: Icons.music_note,
                        size: SpotifyTokens.playerArtworkSize,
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
                              style: const TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: SpotifyTokens.textSubdued,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: IconButton(
                          tooltip: '喜欢',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 32,
                          ),
                          icon: Icon(
                            liked ? Icons.favorite : Icons.favorite_border,
                            size: 20,
                            color: liked
                                ? SpotifyTokens.green
                                : SpotifyTokens.textSubdued,
                          ),
                          onPressed: onLike,
                        ),
                      ),
                      SizedBox(
                        width: 24,
                        height: 32,
                        child: IconButton(
                          tooltip: '更多',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 24,
                            height: 32,
                          ),
                          icon: const Icon(Icons.more_horiz, size: 20),
                          color: SpotifyTokens.textSubdued,
                          onPressed: () {},
                        ),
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
                          const SizedBox(width: 16),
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
                          const SizedBox(width: 16),
                          _PlayerIcon(icon: Icons.skip_next, onTap: onNext),
                          const SizedBox(width: 8),
                          _PlayerIcon(
                            icon: repeat ? Icons.repeat_one : Icons.repeat,
                            active: repeat,
                            onTap: onRepeat,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          SizedBox(
                            width: SpotifyTokens.playerTimeWidth,
                            child: _timeText(_time(position), alignRight: true),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MockSlider(
                              value: progress,
                              onChanged: onSeek,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: SpotifyTokens.playerTimeWidth,
                            child: _timeText(_time(duration)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: sideWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        _PlayerIcon(
                          icon: Icons.now_widgets_outlined,
                          active: panel == _MockPanel.nowPlaying,
                          onTap: onNowPlaying,
                        ),
                        const SizedBox(width: 12),
                        _PlayerIcon(
                          icon: Icons.lyrics_outlined,
                          onTap: onLyrics,
                        ),
                        const SizedBox(width: 12),
                        _PlayerIcon(
                          icon: Icons.queue_music,
                          active: panel == _MockPanel.queue,
                          onTap: onQueue,
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: IconButton(
                            tooltip: volume == 0 ? '取消静音' : '静音',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                            icon: Icon(
                              volume == 0
                                  ? Icons.volume_off_outlined
                                  : volume < .5
                                  ? Icons.volume_down_outlined
                                  : Icons.volume_up_outlined,
                              size: 20,
                              color: SpotifyTokens.textSubdued,
                            ),
                            onPressed: () => onVolume(volume == 0 ? .8 : 0),
                          ),
                        ),
                        if (showVolume) ...<Widget>[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: SpotifyTokens.playerVolumeSliderWidth,
                            child: _MockSlider(
                              value: volume,
                              onChanged: onVolume,
                            ),
                          ),
                        ],
                        const SizedBox(width: 12),
                        _PlayerIcon(
                          icon: Icons.fullscreen,
                          onTap: onFullscreen,
                        ),
                      ],
                    ),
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

class _MockSlider extends StatefulWidget {
  const _MockSlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_MockSlider> createState() => _MockSliderState();
}

class _MockSliderState extends State<_MockSlider> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final active = _hovered || _dragging;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 4,
          activeTrackColor: active
              ? SpotifyTokens.green
              : SpotifyTokens.textBase,
          inactiveTrackColor: SpotifyTokens.sliderTrack,
          thumbColor: SpotifyTokens.textBase,
          trackShape: const RectangularSliderTrackShape(),
          thumbShape: RoundSliderThumbShape(
            enabledThumbRadius: active ? 6 : 0,
            disabledThumbRadius: 0,
          ),
          overlayShape: RoundSliderOverlayShape(overlayRadius: active ? 12 : 0),
          overlayColor: Colors.transparent,
        ),
        child: Slider(
          value: widget.value.clamp(0.0, 1.0),
          onChangeStart: (_) => setState(() => _dragging = true),
          onChangeEnd: (_) => setState(() => _dragging = false),
          onChanged: widget.onChanged,
        ),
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

  Widget _timeText(String value, {bool alignRight = false}) {
    return Text(
      value,
      textAlign: alignRight ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        color: Color(0xB3FFFFFF),
        fontSize: 12,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds;
    final progress = maxMs <= 0
        ? 0.0
        : (position.inMilliseconds / maxMs).clamp(0.0, 1.0);
    return ColoredBox(
      color: showLyrics
          ? SpotifyTokens.lyricsBackground
          : SpotifyTokens.backgroundBase,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final height = constraints.maxHeight;
          final artSize = (height * .26).clamp(160.0, 320.0);
          final titleSize = (height * .06).clamp(32.0, 72.0);
          final artistSize = (height * .024).clamp(16.0, 24.0);
          return Stack(
            children: <Widget>[
              if (showLyrics)
                Positioned.fill(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      64,
                      height * .25,
                      64,
                      height * .45,
                    ),
                    children: const <Widget>[
                      Text(
                        '这里是歌词\n\n'
                        '随着播放进度高亮\n'
                        '第二行歌词\n'
                        '第三行歌词\n'
                        '第四行歌词\n'
                        '第五行歌词',
                        style: TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 32,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.32,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          track.color.withValues(alpha: .9),
                          SpotifyTokens.backgroundBase,
                        ],
                      ),
                    ),
                  ),
                ),
              if (!showLyrics)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Colors.transparent,
                          Colors.black.withValues(alpha: .72),
                        ],
                        stops: const <double>[.4, 1],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(48, 40, 48, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                '播放自',
                                style: TextStyle(
                                  color: Color(0xB3FFFFFF),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                track.album,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: SpotifyTokens.textBase,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (showLyrics)
                          IconButton(
                            tooltip: '显示封面',
                            icon: const Icon(
                              Icons.album,
                              color: SpotifyTokens.textBase,
                            ),
                            onPressed: onToggleLyrics,
                          ),
                      ],
                    ),
                    Expanded(
                      child: showLyrics
                          ? const SizedBox.shrink()
                          : Align(
                              alignment: Alignment.bottomLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 32),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: <Widget>[
                                    MockArtwork(
                                      color: track.color,
                                      icon: Icons.music_note,
                                      size: artSize,
                                      radius: SpotifyTokens.radiusLarger2All,
                                      shadow: const <BoxShadow>[
                                        BoxShadow(
                                          color: Color(0x80000000),
                                          blurRadius: 48,
                                          offset: Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 32),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              track.title,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: SpotifyTokens.textBase,
                                                fontSize: titleSize,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: -titleSize * .04,
                                                height: 1.05,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              track.artist,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: const Color(0xB3FFFFFF),
                                                fontSize: artistSize,
                                              ),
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
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            SizedBox(
                              width: SpotifyTokens.playerTimeWidth,
                              child: _timeText(
                                _time(position),
                                alignRight: true,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _MockSlider(
                                value: progress,
                                onChanged: onSeek,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: SpotifyTokens.playerTimeWidth,
                              child: _timeText(_time(duration)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Row(
                                children: <Widget>[
                                  SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: IconButton(
                                      tooltip: '添加到播放列表',
                                      padding: EdgeInsets.zero,
                                      constraints:
                                          const BoxConstraints.tightFor(
                                            width: 40,
                                            height: 40,
                                          ),
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                        size: 24,
                                      ),
                                      color: const Color(0xB3FFFFFF),
                                      onPressed: () {},
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _FullscreenIcon(
                                  icon: Icons.shuffle,
                                  active: false,
                                  onTap: () {},
                                ),
                                const SizedBox(width: 24),
                                _FullscreenIcon(
                                  icon: Icons.skip_previous,
                                  onTap: onPrevious,
                                ),
                                const SizedBox(width: 32),
                                Material(
                                  color: SpotifyTokens.textBase,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: onTogglePlay,
                                    child: SizedBox.square(
                                      dimension: 56,
                                      child: Icon(
                                        playing
                                            ? Icons.pause
                                            : Icons.play_arrow,
                                        color: SpotifyTokens.black,
                                        size: 32,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 32),
                                _FullscreenIcon(
                                  icon: Icons.skip_next,
                                  onTap: onNext,
                                ),
                                const SizedBox(width: 24),
                                _FullscreenIcon(
                                  icon: Icons.repeat,
                                  onTap: () {},
                                ),
                              ],
                            ),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: <Widget>[
                                  if (!showLyrics)
                                    SizedBox(
                                      width: 32,
                                      height: 40,
                                      child: IconButton(
                                        tooltip: '显示歌词',
                                        padding: EdgeInsets.zero,
                                        constraints:
                                            const BoxConstraints.tightFor(
                                              width: 32,
                                              height: 40,
                                            ),
                                        icon: const Icon(
                                          Icons.lyrics_outlined,
                                          size: 20,
                                        ),
                                        color: const Color(0xB3FFFFFF),
                                        onPressed: onToggleLyrics,
                                      ),
                                    ),
                                  const SizedBox(width: 16),
                                  SizedBox(
                                    width: 32,
                                    height: 40,
                                    child: IconButton(
                                      tooltip: '音量',
                                      padding: EdgeInsets.zero,
                                      constraints:
                                          const BoxConstraints.tightFor(
                                            width: 32,
                                            height: 40,
                                          ),
                                      icon: const Icon(
                                        Icons.volume_up_outlined,
                                        size: 24,
                                      ),
                                      color: const Color(0xB3FFFFFF),
                                      onPressed: () {},
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  SizedBox(
                                    width: 32,
                                    height: 40,
                                    child: IconButton(
                                      tooltip: '退出全屏',
                                      padding: EdgeInsets.zero,
                                      constraints:
                                          const BoxConstraints.tightFor(
                                            width: 32,
                                            height: 40,
                                          ),
                                      icon: const Icon(
                                        Icons.fullscreen_exit,
                                        size: 24,
                                      ),
                                      color: const Color(0xB3FFFFFF),
                                      onPressed: onClose,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FullscreenIcon extends StatelessWidget {
  const _FullscreenIcon({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        icon: Icon(icon, size: 24),
        color: active ? SpotifyTokens.green : const Color(0xB3FFFFFF),
        onPressed: onTap,
      ),
    );
  }
}
