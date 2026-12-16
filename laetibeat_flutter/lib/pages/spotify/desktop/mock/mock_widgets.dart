import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import 'mock_data.dart';

final ValueNotifier<String?> mockToastNotifier = ValueNotifier<String?>(null);

void showMockToast(String message) => mockToastNotifier.value = message;

class MockArtwork extends StatelessWidget {
  const MockArtwork({
    super.key,
    required this.color,
    required this.icon,
    required this.size,
    this.radius = SpotifyTokens.radiusLargerAll,
    this.circular = false,
  });

  final Color color;
  final IconData icon;
  final double size;
  final BorderRadiusGeometry radius;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : radius,
      ),
      child: Icon(
        icon,
        color: Colors.white.withValues(alpha: .72),
        size: size * .34,
      ),
    );
  }
}

class MockCardTile extends StatefulWidget {
  const MockCardTile({
    super.key,
    required this.collection,
    required this.onTap,
    this.onPlay,
  });

  final MockCollection collection;
  final VoidCallback onTap;
  final VoidCallback? onPlay;

  @override
  State<MockCardTile> createState() => _MockCardTileState();
}

class _MockCardTileState extends State<MockCardTile> {
  bool _hovered = false;

  Future<void> _showMenu(BuildContext context, Offset globalPosition) async {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final selected = await showMenu<String>(
      context: context,
      color: SpotifyTokens.backgroundElevatedHighlight,
      position: RelativeRect.fromLTRB(
        globalPosition.dx,
        globalPosition.dy,
        overlay.size.width - globalPosition.dx,
        overlay.size.height - globalPosition.dy,
      ),
      items: const <PopupMenuEntry<String>>[
        PopupMenuItem<String>(value: 'play', height: 40, child: Text('播放')),
        PopupMenuItem<String>(value: 'next', height: 40, child: Text('下一首播放')),
        PopupMenuItem<String>(value: 'queue', height: 40, child: Text('添加到队列')),
        PopupMenuDivider(),
        PopupMenuItem<String>(value: 'copy', height: 40, child: Text('复制链接')),
      ],
    );
    if (!mounted || selected == null) return;
    switch (selected) {
      case 'play':
        (widget.onPlay ?? widget.onTap)();
        showMockToast('正在播放');
      case 'next':
        (widget.onPlay ?? widget.onTap)();
        showMockToast('已添加到下一首');
      case 'queue':
        (widget.onPlay ?? widget.onTap)();
        showMockToast('已添加到队列');
      case 'copy':
        await Clipboard.setData(ClipboardData(text: widget.collection.title));
        showMockToast('链接已复制');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.collection;
    final circular = item.kind == MockKind.artist;
    return GestureDetector(
      onSecondaryTapDown: (details) =>
          _showMenu(context, details.globalPosition),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: _hovered
              ? SpotifyTokens.backgroundHighlight
              : Colors.transparent,
          borderRadius: SpotifyTokens.radiusLargerAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final size = constraints.maxWidth;
                          return Stack(
                            children: <Widget>[
                              MockArtwork(
                                color: item.color,
                                icon: item.icon,
                                size: size,
                                circular: circular,
                              ),
                              Positioned(
                                right: 8,
                                bottom: 8,
                                child: AnimatedOpacity(
                                  opacity: _hovered ? 1 : 0,
                                  duration: const Duration(milliseconds: 180),
                                  child: MockGreenPlay(
                                    size: 40,
                                    onPressed: widget.onPlay ?? widget.onTap,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 14,
                      height: 1.4,
                      color: SpotifyTokens.textSubdued,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MockGreenPlay extends StatelessWidget {
  const MockGreenPlay({super.key, required this.size, required this.onPressed});

  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpotifyTokens.green,
      shape: const CircleBorder(),
      elevation: 8,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: size,
          child: Icon(
            Icons.play_arrow,
            color: SpotifyTokens.black,
            size: size * .6,
          ),
        ),
      ),
    );
  }
}

class MockShelfRow extends StatefulWidget {
  const MockShelfRow({
    super.key,
    required this.shelf,
    required this.onOpen,
    required this.onPlay,
    this.onShowAll,
  });

  final MockShelf shelf;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;
  final VoidCallback? onShowAll;

  @override
  State<MockShelfRow> createState() => _MockShelfRowState();
}

class _MockShelfRowState extends State<MockShelfRow> {
  final ScrollController _controller = ScrollController();
  bool _hovered = false;
  bool _atStart = true;
  bool _atEnd = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_measure);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _measure() {
    if (!mounted || !_controller.hasClients) return;
    final position = _controller.position;
    final start = position.pixels <= 1;
    final end =
        position.pixels + position.viewportDimension >=
        position.maxScrollExtent - 1;
    if (start != _atStart || end != _atEnd) {
      setState(() {
        _atStart = start;
        _atEnd = end;
      });
    }
  }

  void _page(double direction) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final target = (position.pixels + position.viewportDimension * direction)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(
                  widget.shelf.title,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.24,
                  ),
                ),
              ),
              if (widget.shelf.showAll)
                TextButton(
                  onPressed: widget.onShowAll,
                  child: const Text('显示全部'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final width = constraints.maxWidth;
                final columns = width >= 1560
                    ? 8
                    : width >= 1360
                    ? 7
                    : width >= 1160
                    ? 6
                    : width >= 960
                    ? 5
                    : width >= 760
                    ? 4
                    : width >= 560
                    ? 3
                    : 2;
                final cardWidth = width / columns;
                final height = cardWidth + 96;
                return SizedBox(
                  height: height,
                  child: Stack(
                    children: <Widget>[
                      Transform.translate(
                        offset: const Offset(-12, 0),
                        child: SizedBox(
                          width: width + 24,
                          height: height,
                          child: ListView.builder(
                            controller: _controller,
                            scrollDirection: Axis.horizontal,
                            physics: const ClampingScrollPhysics(),
                            itemCount: widget.shelf.items.length,
                            itemBuilder: (BuildContext context, int index) {
                              final item = widget.shelf.items[index];
                              return SizedBox(
                                width: cardWidth + 24,
                                child: MockCardTile(
                                  collection: item,
                                  onTap: () => widget.onOpen(item),
                                  onPlay: () => widget.onPlay(item),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      if (!_atStart)
                        Positioned(
                          left: -4,
                          top: height / 2 - 40,
                          child: _ShelfArrow(
                            visible: _hovered,
                            icon: Icons.chevron_left,
                            onPressed: () => _page(-1),
                          ),
                        ),
                      if (!_atEnd)
                        Positioned(
                          right: -4,
                          top: height / 2 - 40,
                          child: _ShelfArrow(
                            visible: _hovered,
                            icon: Icons.chevron_right,
                            onPressed: () => _page(1),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ShelfArrow extends StatelessWidget {
  const _ShelfArrow({
    required this.visible,
    required this.icon,
    required this.onPressed,
  });

  final bool visible;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: Material(
        color: SpotifyTokens.backgroundHighlight.withValues(alpha: .9),
        shape: const CircleBorder(),
        elevation: 8,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 32,
            child: Icon(icon, color: SpotifyTokens.textBase, size: 20),
          ),
        ),
      ),
    );
  }
}

class MockShortcutGrid extends StatefulWidget {
  const MockShortcutGrid({
    super.key,
    required this.items,
    required this.onOpen,
    required this.onPlay,
  });

  final List<MockCollection> items;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;

  @override
  State<MockShortcutGrid> createState() => _MockShortcutGridState();
}

class _MockShortcutGridState extends State<MockShortcutGrid> {
  String? _hovered;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final columns = constraints.maxWidth >= 900 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: 64,
          ),
          itemCount: widget.items.length,
          itemBuilder: (BuildContext context, int index) {
            final item = widget.items[index];
            final hovered = _hovered == item.id;
            return MouseRegion(
              onEnter: (_) => setState(() => _hovered = item.id),
              onExit: (_) => setState(() => _hovered = null),
              child: Material(
                color: hovered
                    ? SpotifyTokens.tintedHighlight
                    : SpotifyTokens.tintedBase,
                borderRadius: SpotifyTokens.radiusBaseAll,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => widget.onOpen(item),
                  child: Row(
                    children: <Widget>[
                      MockArtwork(
                        color: item.color,
                        icon: item.icon,
                        size: 64,
                        radius: BorderRadius.zero,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: hovered ? 1 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: MockGreenPlay(
                            size: 32,
                            onPressed: () => widget.onPlay(item),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class MockTrackHeader extends StatelessWidget {
  const MockTrackHeader({super.key, this.showAlbum = true});

  final bool showAlbum;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        border: Border(bottom: BorderSide(color: Colors.white12)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: <Widget>[
            const SizedBox(width: 16),
            const SizedBox(width: 16),
            const Expanded(flex: 4, child: Text('#')),
            if (showAlbum) const Expanded(flex: 2, child: Text('专辑')),
            const SizedBox(width: 16),
            const SizedBox(width: 48, child: Text('时长')),
            const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}

class MockTrackTable extends StatelessWidget {
  const MockTrackTable({
    super.key,
    required this.tracks,
    required this.onPlay,
    this.currentId,
    this.showHeader = true,
    this.showAlbum = true,
  });

  final List<MockTrack> tracks;
  final ValueChanged<int> onPlay;
  final String? currentId;
  final bool showHeader;
  final bool showAlbum;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: <Widget>[
        if (showHeader) MockTrackHeader(showAlbum: showAlbum),
        for (var index = 0; index < tracks.length; index++)
          MockTrackRow(
            index: index,
            track: tracks[index],
            current: tracks[index].id == currentId,
            showAlbum: showAlbum,
            onTap: () => onPlay(index),
          ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('${tracks.length} 首歌曲', style: theme.textTheme.bodySmall),
        ),
      ],
    );
  }
}

class MockTrackRow extends StatefulWidget {
  const MockTrackRow({
    required this.index,
    required this.track,
    required this.current,
    required this.showAlbum,
    required this.onTap,
  });

  final int index;
  final MockTrack track;
  final bool current;
  final bool showAlbum;
  final VoidCallback onTap;

  @override
  State<MockTrackRow> createState() => _MockTrackRowState();
}

class _MockTrackRowState extends State<MockTrackRow> {
  bool _hovered = false;

  Future<void> _showMenu(BuildContext context, Offset globalPosition) async {
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final selected = await showMenu<String>(
      context: context,
      color: SpotifyTokens.backgroundElevatedHighlight,
      position: RelativeRect.fromLTRB(
        globalPosition.dx,
        globalPosition.dy,
        overlay.size.width - globalPosition.dx,
        overlay.size.height - globalPosition.dy,
      ),
      items: const <PopupMenuEntry<String>>[
        PopupMenuItem<String>(value: 'play', height: 40, child: Text('播放')),
        PopupMenuItem<String>(value: 'next', height: 40, child: Text('下一首播放')),
        PopupMenuItem<String>(value: 'queue', height: 40, child: Text('添加到队列')),
        PopupMenuDivider(),
        PopupMenuItem<String>(value: 'copy', height: 40, child: Text('复制歌曲信息')),
      ],
    );
    if (!mounted || selected == null) return;
    if (selected == 'copy') {
      await Clipboard.setData(
        ClipboardData(text: '${widget.track.title} - ${widget.track.artist}'),
      );
      showMockToast('歌曲信息已复制');
      return;
    }
    widget.onTap();
    showMockToast(
      selected == 'next'
          ? '已添加到下一首'
          : selected == 'queue'
          ? '已添加到队列'
          : '正在播放',
    );
  }

  Offset _position(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return Offset.zero;
    return box.localToGlobal(Offset(box.size.width - 24, 28));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onSecondaryTapDown: (details) =>
          _showMenu(context, details.globalPosition),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: _hovered ? SpotifyTokens.tintedBase : Colors.transparent,
          borderRadius: SpotifyTokens.radiusBaseAll,
          child: InkWell(
            onTap: widget.onTap,
            child: SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 16,
                      child: _hovered
                          ? const Icon(
                              Icons.play_arrow,
                              color: SpotifyTokens.textBase,
                              size: 18,
                            )
                          : Text(
                              '${widget.index + 1}',
                              textAlign: TextAlign.right,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: SpotifyTokens.textSubdued,
                              ),
                            ),
                    ),
                    const SizedBox(width: 16),
                    MockArtwork(
                      color: widget.track.color,
                      icon: Icons.music_note,
                      size: 40,
                      radius: SpotifyTokens.radiusBaseAll,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 4,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 16,
                              color: widget.current
                                  ? SpotifyTokens.green
                                  : SpotifyTokens.textBase,
                            ),
                          ),
                          Text(
                            widget.track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.showAlbum)
                      Expanded(
                        flex: 2,
                        child: Text(
                          widget.track.album,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 14,
                          ),
                        ),
                      ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 48,
                      child: Text(
                        widget.track.duration,
                        textAlign: TextAlign.right,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 14,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: AnimatedOpacity(
                        opacity: _hovered ? 1 : 0,
                        duration: const Duration(milliseconds: 120),
                        child: IconButton(
                          tooltip: '更多',
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.more_horiz, size: 18),
                          color: SpotifyTokens.textSubdued,
                          onPressed: () =>
                              _showMenu(context, _position(context)),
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
    );
  }
}

class MockToastHost extends StatefulWidget {
  const MockToastHost({super.key});

  @override
  State<MockToastHost> createState() => _MockToastHostState();
}

class _MockToastHostState extends State<MockToastHost> {
  String? _message;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    mockToastNotifier.addListener(_onToast);
  }

  @override
  void dispose() {
    mockToastNotifier.removeListener(_onToast);
    _timer?.cancel();
    super.dispose();
  }

  void _onToast() {
    final message = mockToastNotifier.value;
    if (message == null || message.isEmpty) return;
    _timer?.cancel();
    setState(() => _message = message);
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _message = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, .12),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: _message == null
            ? const SizedBox.shrink()
            : Container(
                key: ValueKey<String>(_message!),
                constraints: const BoxConstraints(maxWidth: 384),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D72EA),
                  borderRadius: SpotifyTokens.radiusLarger2All,
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x4D000000),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  _message!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
      ),
    );
  }
}
