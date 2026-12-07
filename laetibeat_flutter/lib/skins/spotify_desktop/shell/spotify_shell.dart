import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/window_service.dart';
import '../../../widgets/player/player_provider.dart';
import '../pages/spotify_home_view.dart';
import '../pages/spotify_search_page.dart';
import '../widgets/spotify_cover.dart';
import '../spotify_tokens.dart';

/// Spotify 桌面壳：TopBar + 左侧 Library + 主内容 + Now Playing + PlayerBar。
class SpotifyShell extends ConsumerStatefulWidget {
  const SpotifyShell({super.key});

  @override
  ConsumerState<SpotifyShell> createState() => _SpotifyShellState();
}

class _SpotifyShellState extends ConsumerState<SpotifyShell> {
  bool _leftCollapsed = false;
  bool _rightVisible = true;
  final GlobalKey<NavigatorState> _mainNavigatorKey =
      GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SpotifyTokens.black,
      body: Column(
        children: <Widget>[
          SizedBox(
            height: SpotifyTokens.topBarHeight,
            child: _TopBar(
              onToggleLibrary: () =>
                  setState(() => _leftCollapsed = !_leftCollapsed),
              onToggleNowPlaying: () =>
                  setState(() => _rightVisible = !_rightVisible),
              onBack: () {
                final navigator = _mainNavigatorKey.currentState;
                if (navigator?.canPop() == true) navigator!.pop();
              },
              onSearch: () {
                _mainNavigatorKey.currentState?.push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SpotifySearchPage(),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final showRight = _rightVisible && constraints.maxWidth >= 980;
                final collapsed = _leftCollapsed || constraints.maxWidth < 860;
                final leftWidth = collapsed
                    ? SpotifyTokens.sidebarCollapsedWidth
                    : SpotifyTokens.sidebarWidth;
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SpotifyTokens.panelGap,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(
                        width: leftWidth,
                        child: _LibraryPanel(collapsed: collapsed),
                      ),
                      const SizedBox(width: SpotifyTokens.panelGap),
                      Expanded(
                        child: _MainPanel(navigatorKey: _mainNavigatorKey),
                      ),
                      if (showRight) ...<Widget>[
                        const SizedBox(width: SpotifyTokens.panelGap),
                        const SizedBox(
                          width: SpotifyTokens.rightPanelWidth,
                          child: _NowPlayingPanel(),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(
            height: SpotifyTokens.playerBarHeight,
            child: _PlayerBar(),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({
    required this.onToggleLibrary,
    required this.onToggleNowPlaying,
    required this.onBack,
    required this.onSearch,
  });

  final VoidCallback onToggleLibrary;
  final VoidCallback onToggleNowPlaying;
  final VoidCallback onBack;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final window = ref.read(windowServiceProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpotifyTokens.panelGap),
      child: Row(
        children: <Widget>[
          _CircleButton(
            icon: Icons.view_sidebar_outlined,
            tooltip: '显示/隐藏音乐库',
            onPressed: onToggleLibrary,
          ),
          const SizedBox(width: 8),
          _CircleButton(
            icon: Icons.arrow_back_ios_new,
            tooltip: '后退',
            onPressed: onBack,
          ),
          const SizedBox(width: 8),
          _CircleButton(
            icon: Icons.arrow_forward_ios,
            tooltip: '前进',
            onPressed: () {},
          ),
          const SizedBox(width: 8),
          _CircleButton(
            icon: Icons.home_filled,
            tooltip: '首页',
            onPressed: () {},
          ),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart: (_) => window.startDragging(),
              onDoubleTap: window.toggleMaximize,
              onTap: onSearch,
              child: Align(
                alignment: Alignment.center,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 546),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: const BoxDecoration(
                      color: SpotifyTokens.backgroundElevatedBase,
                      borderRadius: BorderRadius.all(Radius.circular(500)),
                    ),
                    child: const Row(
                      children: <Widget>[
                        Icon(
                          Icons.search,
                          color: SpotifyTokens.textSubdued,
                          size: 22,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '想听什么？',
                            style: TextStyle(
                              color: SpotifyTokens.textSubdued,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            tooltip: 'Now Playing',
            icon: const Icon(Icons.queue_music),
            color: SpotifyTokens.textBase,
            onPressed: onToggleNowPlaying,
          ),
          const SizedBox(width: 4),
          const CircleAvatar(
            radius: 18,
            backgroundColor: SpotifyTokens.backgroundElevatedBase,
            child: Icon(Icons.person, color: SpotifyTokens.textSubdued),
          ),
          const SizedBox(width: 8),
          _WindowControls(window: window),
        ],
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

class _LibraryPanel extends StatelessWidget {
  const _LibraryPanel({required this.collapsed});

  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: collapsed
          ? Column(
              children: <Widget>[
                const SizedBox(height: 16),
                IconButton(
                  tooltip: '音乐库',
                  icon: const Icon(Icons.library_music_outlined),
                  color: SpotifyTokens.textSubdued,
                  onPressed: () {},
                ),
                IconButton(
                  tooltip: '创建',
                  icon: const Icon(Icons.add),
                  color: SpotifyTokens.textSubdued,
                  onPressed: () {},
                ),
              ],
            )
          : Column(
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
                      Text('你的音乐库', style: theme.textTheme.titleMedium),
                      const Spacer(),
                      IconButton(
                        tooltip: '创建',
                        icon: const Icon(Icons.add),
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Wrap(
                    spacing: 8,
                    children: const <Widget>[
                      _Chip(label: '播放列表'),
                      _Chip(label: '艺术家'),
                      _Chip(label: '专辑'),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                    children: const <Widget>[
                      _LibraryRow(
                        icon: Icons.favorite,
                        title: '我喜欢的音乐',
                        subtitle: '播放列表',
                        liked: true,
                      ),
                      _LibraryRow(
                        icon: Icons.queue_music,
                        title: '每日推荐',
                        subtitle: '播放列表 · 30 首',
                      ),
                      _LibraryRow(
                        icon: Icons.album_outlined,
                        title: '收藏的专辑',
                        subtitle: '专辑',
                      ),
                      _LibraryRow(
                        icon: Icons.person_outline,
                        title: '关注的艺术家',
                        subtitle: '艺术家',
                      ),
                    ],
                  ),
                ),
              ],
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
    required this.icon,
    required this.title,
    required this.subtitle,
    this.liked = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool liked;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: SpotifyTokens.radiusLargerAll,
      onTap: () {},
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: liked
                    ? SpotifyTokens.backgroundElevatedHighlight
                    : SpotifyTokens.backgroundHighlight,
                borderRadius: SpotifyTokens.radiusBaseAll,
              ),
              child: Icon(
                icon,
                color: liked ? SpotifyTokens.green : SpotifyTokens.textSubdued,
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

class _NowPlayingPanel extends ConsumerWidget {
  const _NowPlayingPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final player = ref.watch(playerProvider);
    final track = player.current;
    final queue = player.queue;
    final next = <dynamic>[];
    for (
      var i = player.currentIndex + 1;
      i < queue.length && next.length < 3;
      i++
    ) {
      next.add(queue[i]);
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: ListView(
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
            ],
          ),
          const SizedBox(height: 8),
          AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return SpotifyCover(
                  url: track?.coverId,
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
          if (next.isNotEmpty) ...<Widget>[
            const SizedBox(height: 20),
            Text('接下来', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final item in next)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: <Widget>[
                    SpotifyCover(
                      url: item.coverId,
                      size: 40,
                      borderRadius: SpotifyTokens.radiusBaseAll,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            item.artist,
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
          ],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: SpotifyTokens.backgroundElevatedBase,
              borderRadius: SpotifyTokens.radiusLarger2All,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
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
      ),
    );
  }
}

class _PlayerBar extends ConsumerWidget {
  const _PlayerBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playerProvider);
    final track = player.current;
    final notifier = ref.read(playerProvider.notifier);
    final theme = Theme.of(context);
    return ColoredBox(
      color: SpotifyTokens.black,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 240,
              child: Row(
                children: <Widget>[
                  SpotifyCover(
                    url: track?.coverId,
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
                          track?.title ?? '选择一首歌曲',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          track?.artist ?? '开始播放',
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
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      IconButton(
                        tooltip: '随机',
                        icon: const Icon(Icons.shuffle, size: 18),
                        color: player.shuffle
                            ? SpotifyTokens.green
                            : SpotifyTokens.textSubdued,
                        onPressed: notifier.toggleShuffle,
                      ),
                      IconButton(
                        tooltip: '上一首',
                        icon: const Icon(Icons.skip_previous),
                        onPressed: notifier.prev,
                      ),
                      IconButton(
                        tooltip: player.isPlaying ? '暂停' : '播放',
                        icon: Icon(
                          player.isPlaying
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_filled,
                        ),
                        iconSize: 36,
                        color: SpotifyTokens.textBase,
                        onPressed: notifier.toggle,
                      ),
                      IconButton(
                        tooltip: '下一首',
                        icon: const Icon(Icons.skip_next),
                        onPressed: notifier.next,
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 48),
                    child: LinearProgressIndicator(
                      value: player.duration.inMilliseconds == 0
                          ? 0
                          : (player.position.inMilliseconds /
                                    player.duration.inMilliseconds)
                                .clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: SpotifyTokens.backgroundHighlight,
                      color: SpotifyTokens.textBase,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 200,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  const Icon(
                    Icons.volume_up_outlined,
                    color: SpotifyTokens.textSubdued,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 96,
                    height: 4,
                    decoration: const BoxDecoration(
                      color: SpotifyTokens.textBase,
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
