import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_cover.dart';
import 'mock_data.dart';

final ValueNotifier<String?> mockToastNotifier = ValueNotifier<String?>(null);

void showMockToast(String message) => mockToastNotifier.value = message;

String mockKindLabel(MockKind kind) => switch (kind) {
  MockKind.playlist => '播放列表',
  MockKind.album => '专辑',
  MockKind.artist => '艺术家',
  MockKind.liked => '喜欢的歌曲',
  MockKind.downloaded => '已下载',
};

Future<void> showMockCollectionMenu(
  BuildContext context,
  MockCollection collection, {
  Offset? position,
  VoidCallback? onPlay,
  VoidCallback? onOpen,
  VoidCallback? onEdit,
  VoidCallback? onRename,
  VoidCallback? onDelete,
  bool canOpen = true,
}) async {
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (overlay == null) return;
  final box = context.findRenderObject() as RenderBox?;
  final origin =
      position ??
      (box == null
          ? Offset.zero
          : box.localToGlobal(Offset(0, box.size.height), ancestor: overlay));
  final label = mockKindLabel(collection.kind);
  final songs =
      collection.kind == MockKind.playlist ||
      collection.kind == MockKind.album ||
      collection.kind == MockKind.downloaded;
  final selected = await showMenu<String>(
    context: context,
    color: SpotifyTokens.backgroundElevatedHighlight,
    position: RelativeRect.fromLTRB(
      origin.dx,
      origin.dy,
      overlay.size.width - origin.dx,
      overlay.size.height - origin.dy,
    ),
    items: <PopupMenuEntry<String>>[
      if (onPlay != null)
        const PopupMenuItem<String>(
          value: 'play',
          height: 40,
          child: Text('播放'),
        ),
      if (songs) ...<PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'next',
          height: 40,
          child: Text('下一首播放'),
        ),
        const PopupMenuItem<String>(
          value: 'queue',
          height: 40,
          child: Text('添加到队列'),
        ),
        const PopupMenuItem<String>(
          value: 'download',
          height: 40,
          child: Text('下载'),
        ),
      ],
      if (onOpen != null && canOpen) ...<PopupMenuEntry<String>>[
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'open',
          height: 40,
          child: Text('前往$label'),
        ),
      ],
      if (onEdit != null || onRename != null || onDelete != null)
        const PopupMenuDivider(),
      if (onEdit != null)
        const PopupMenuItem<String>(
          value: 'edit',
          height: 40,
          child: Text('编辑详情'),
        ),
      if (onRename != null)
        const PopupMenuItem<String>(
          value: 'rename',
          height: 40,
          child: Text('重命名'),
        ),
      if (onDelete != null)
        const PopupMenuItem<String>(
          value: 'delete',
          height: 40,
          child: Text('删除'),
        ),
      const PopupMenuDivider(),
      PopupMenuItem<String>(
        value: 'copy',
        height: 40,
        child: Text('复制$label链接'),
      ),
    ],
  );
  if (selected == null) return;
  switch (selected) {
    case 'play':
      onPlay?.call();
      showMockToast('正在播放');
    case 'next':
      onPlay?.call();
      showMockToast('已添加到下一首');
    case 'queue':
      onPlay?.call();
      showMockToast('已添加到队列');
    case 'download':
      showMockToast('已下载');
    case 'open':
      onOpen?.call();
    case 'edit':
      onEdit?.call();
    case 'rename':
      onRename?.call();
    case 'delete':
      onDelete?.call();
    case 'copy':
      await Clipboard.setData(
        ClipboardData(
          text:
              'https://open.spotify.com/${collection.kind.name}/${collection.id}',
        ),
      );
      showMockToast('链接已复制');
  }
}

class MockArtwork extends StatelessWidget {
  const MockArtwork({
    super.key,
    required this.color,
    required this.icon,
    required this.size,
    this.radius = SpotifyTokens.radiusLargerAll,
    this.circular = false,
    this.shadow,
    this.coverUrl,
  });

  final Color color;
  final IconData icon;
  final double size;
  final BorderRadiusGeometry radius;
  final bool circular;
  final List<BoxShadow>? shadow;
  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    final url = coverUrl?.trim() ?? '';
    if (url.isNotEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: circular ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circular ? null : radius,
          boxShadow: shadow,
        ),
        child: SpotifyCover(
          url: url,
          size: size,
          borderRadius: circular ? BorderRadius.circular(size) : radius,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : radius,
        boxShadow: shadow,
      ),
      child: Icon(
        icon,
        color: Colors.white.withValues(alpha: .72),
        size: size * .4,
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

  Future<void> _showMenu(BuildContext context, Offset globalPosition) {
    return showMockCollectionMenu(
      context,
      widget.collection,
      position: globalPosition,
      onPlay: widget.onPlay ?? widget.onTap,
      onOpen: widget.onTap,
    );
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
                                coverUrl: item.coverUrl,
                                shadow: circular
                                    ? null
                                    : const <BoxShadow>[
                                        SpotifyTokens.cardShadow,
                                      ],
                              ),
                              Positioned(
                                right: 8,
                                bottom: 8,
                                child: AnimatedOpacity(
                                  opacity: _hovered ? 1 : 0,
                                  duration: const Duration(milliseconds: 180),
                                  child: MockGreenPlay(
                                    size: 48,
                                    onPressed: widget.onPlay ?? widget.onTap,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 20,
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.subtitle,
                    maxLines: 1,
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
            size: size * .4,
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
                // Container query thresholds are measured against the main view
                // width, not the padded content width.
                final mainWidth =
                    width + SpotifyTokens.pageHorizontalPadding * 2;
                final columns = mainWidth >= 1560
                    ? 8
                    : mainWidth >= 1360
                    ? 7
                    : mainWidth >= 1160
                    ? 6
                    : mainWidth >= 960
                    ? 5
                    : mainWidth >= 760
                    ? 4
                    : mainWidth >= 560
                    ? 3
                    : 2;
                // The row is pulled out by the cards' 12px hover padding, so
                // each grid column spans the extra 24px split across them.
                final columnWidth =
                    (width + SpotifyTokens.shelfCardPadding * 2) / columns;
                final height = columnWidth + SpotifyTokens.shelfCardExtraHeight;
                return SizedBox(
                  height: height,
                  child: Stack(
                    children: <Widget>[
                      Transform.translate(
                        offset: const Offset(
                          -SpotifyTokens.shelfCardPadding,
                          0,
                        ),
                        child: SizedBox(
                          width: width + SpotifyTokens.shelfCardPadding * 2,
                          height: height,
                          child: ListView.builder(
                            controller: _controller,
                            scrollDirection: Axis.horizontal,
                            physics: const ClampingScrollPhysics(),
                            itemCount: widget.shelf.items.length,
                            itemBuilder: (BuildContext context, int index) {
                              final item = widget.shelf.items[index];
                              return SizedBox(
                                width: columnWidth,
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
        final mainWidth =
            constraints.maxWidth + SpotifyTokens.pageHorizontalPadding * 2;
        final columns = mainWidth >= 900 ? 4 : 2;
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
                        coverUrl: item.coverUrl,
                        shadow: const <BoxShadow>[SpotifyTokens.cardShadow],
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
                      const SizedBox(width: 12),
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
  const MockTrackHeader({
    super.key,
    this.showAlbum = true,
    this.color = SpotifyTokens.backgroundBase,
  });

  final bool showAlbum;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: SpotifyTokens.textSubdued);
    return Container(
      height: SpotifyTokens.trackHeaderHeight,
      decoration: BoxDecoration(
        color: color,
        border: const Border(
          bottom: BorderSide(color: SpotifyTokens.borderSubtle),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotifyTokens.trackRowHorizontalPadding,
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: SpotifyTokens.trackNumWidth,
              child: Text('#', textAlign: TextAlign.right, style: style),
            ),
            const SizedBox(width: SpotifyTokens.trackColumnGap),
            Expanded(flex: 4, child: Text('标题', style: style)),
            if (showAlbum) ...<Widget>[
              const SizedBox(width: SpotifyTokens.trackColumnGap),
              Expanded(flex: 2, child: Text('专辑', style: style)),
            ],
            const SizedBox(width: SpotifyTokens.trackColumnGap),
            const SizedBox(width: SpotifyTokens.trackLikeWidth),
            const SizedBox(width: SpotifyTokens.trackColumnGap),
            SizedBox(
              width: SpotifyTokens.trackDurationWidth,
              child: Text('时长', textAlign: TextAlign.right, style: style),
            ),
            const SizedBox(width: SpotifyTokens.trackColumnGap),
            const SizedBox(width: SpotifyTokens.trackMoreWidth),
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
    return Column(
      children: <Widget>[
        if (showHeader) ...<Widget>[
          MockTrackHeader(showAlbum: showAlbum),
          const SizedBox(height: SpotifyTokens.trackHeaderMarginBottom),
        ],
        for (var index = 0; index < tracks.length; index++)
          MockTrackRow(
            index: index,
            track: tracks[index],
            current: tracks[index].id == currentId,
            showAlbum: showAlbum,
            onTap: () => onPlay(index),
          ),
      ],
    );
  }
}

class MockTrackRow extends StatefulWidget {
  const MockTrackRow({
    super.key,
    required this.index,
    required this.track,
    required this.current,
    required this.showAlbum,
    required this.onTap,
    this.onRemoveFromPlaylist,
  });

  final int index;
  final MockTrack track;
  final bool current;
  final bool showAlbum;
  final VoidCallback onTap;
  final VoidCallback? onRemoveFromPlaylist;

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
      items: <PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'play',
          height: 40,
          child: Text('播放'),
        ),
        const PopupMenuItem<String>(
          value: 'next',
          height: 40,
          child: Text('下一首播放'),
        ),
        const PopupMenuItem<String>(
          value: 'queue',
          height: 40,
          child: Text('添加到队列'),
        ),
        if (widget.onRemoveFromPlaylist != null)
          const PopupMenuItem<String>(
            value: 'remove',
            height: 40,
            child: Text('从歌单移除'),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'copy',
          height: 40,
          child: Text('复制歌曲信息'),
        ),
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
    if (selected == 'remove') {
      widget.onRemoveFromPlaylist?.call();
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
    return box.localToGlobal(
      Offset(box.size.width - SpotifyTokens.trackMoreWidth - 8, 28),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subdued = theme.textTheme.bodyMedium?.copyWith(
      color: _hovered ? SpotifyTokens.textBase : SpotifyTokens.textSubdued,
    );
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
              height: SpotifyTokens.trackRowHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SpotifyTokens.trackRowHorizontalPadding,
                ),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: SpotifyTokens.trackNumWidth,
                      child: _hovered
                          ? const Icon(
                              Icons.play_arrow,
                              color: SpotifyTokens.textBase,
                              size: 14,
                            )
                          : Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  '${widget.index + 1}',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: SpotifyTokens.textSubdued,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: SpotifyTokens.trackColumnGap),
                    Expanded(
                      flex: 4,
                      child: Row(
                        children: <Widget>[
                          MockArtwork(
                            color: widget.track.color,
                            icon: Icons.music_note,
                            size: SpotifyTokens.trackArtworkSize,
                            coverUrl: widget.track.coverUrl,
                            radius: SpotifyTokens.radiusBaseAll,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  widget.track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyLarge?.copyWith(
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
                                  style: subdued?.copyWith(fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.showAlbum) ...<Widget>[
                      const SizedBox(width: SpotifyTokens.trackColumnGap),
                      Expanded(
                        flex: 2,
                        child: Text(
                          widget.track.album,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: subdued?.copyWith(fontSize: 14),
                        ),
                      ),
                    ],
                    const SizedBox(width: SpotifyTokens.trackColumnGap),
                    SizedBox(
                      width: SpotifyTokens.trackLikeWidth,
                      child: Visibility(
                        visible: _hovered,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: const Icon(
                          Icons.add_circle_outline,
                          size: 16,
                          color: SpotifyTokens.textSubdued,
                        ),
                      ),
                    ),
                    const SizedBox(width: SpotifyTokens.trackColumnGap),
                    SizedBox(
                      width: SpotifyTokens.trackDurationWidth,
                      child: Text(
                        widget.track.duration,
                        textAlign: TextAlign.right,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 14,
                          color: SpotifyTokens.textSubdued,
                        ),
                      ),
                    ),
                    const SizedBox(width: SpotifyTokens.trackColumnGap),
                    SizedBox(
                      width: SpotifyTokens.trackMoreWidth,
                      child: AnimatedOpacity(
                        opacity: _hovered ? 1 : 0,
                        duration: const Duration(milliseconds: 120),
                        child: IconButton(
                          tooltip: '更多',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: SpotifyTokens.trackMoreWidth,
                            height: SpotifyTokens.trackMoreWidth,
                          ),
                          icon: const Icon(Icons.more_horiz, size: 16),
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
