import 'package:material_ui/material_ui.dart';

import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import 'spotify_cover.dart';

class SpotifyShelfItem {
  const SpotifyShelfItem({
    required this.title,
    required this.subtitle,
    this.coverUrl,
    this.coverBuilder,
    this.onTap,
    this.onPlay,
  });

  final String title;
  final String subtitle;
  final String? coverUrl;
  final Widget Function(double size)? coverBuilder;
  final VoidCallback? onTap;
  final VoidCallback? onPlay;
}

class SpotifyShelf extends StatefulWidget {
  const SpotifyShelf({super.key, required this.title, required this.items});

  final String title;
  final List<SpotifyShelfItem> items;

  @override
  State<SpotifyShelf> createState() => _SpotifyShelfState();
}

class _SpotifyShelfState extends State<SpotifyShelf> {
  final ScrollController _controller = ScrollController();
  bool _hovered = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _scrollBy(double direction) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final viewport = position.viewportDimension;
    final target = (position.pixels + viewport * 0.8 * direction).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(widget.title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          LayoutBuilder(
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
              const gap = 12.0;
              final cardWidth = (width - gap * (columns - 1)) / columns;
              final shelfHeight = cardWidth + 58;
              return SizedBox(
                height: shelfHeight,
                child: MouseRegion(
                  onEnter: (_) => setState(() => _hovered = true),
                  onExit: (_) => setState(() => _hovered = false),
                  child: Stack(
                    children: <Widget>[
                      ListView.separated(
                        controller: _controller,
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        itemCount: widget.items.length,
                        separatorBuilder: (_, _) => const SizedBox(width: gap),
                        itemBuilder: (BuildContext context, int index) {
                          return SizedBox(
                            width: cardWidth,
                            child: SpotifyMediaCard(item: widget.items[index]),
                          );
                        },
                      ),
                      Positioned(
                        left: -4,
                        top: (shelfHeight - 32) / 2,
                        child: _ShelfArrow(
                          visible: _hovered,
                          icon: Icons.chevron_left,
                          tooltip: '上一页',
                          onPressed: () => _scrollBy(-1),
                        ),
                      ),
                      Positioned(
                        right: -4,
                        top: (shelfHeight - 32) / 2,
                        child: _ShelfArrow(
                          visible: _hovered,
                          icon: Icons.chevron_right,
                          tooltip: '下一页',
                          onPressed: () => _scrollBy(1),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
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
    required this.tooltip,
    required this.onPressed,
  });

  final bool visible;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: Material(
        color: SpotifyTokens.backgroundElevatedHighlight,
        shape: const CircleBorder(),
        elevation: 8,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Tooltip(
            message: tooltip,
            child: SizedBox.square(
              dimension: 32,
              child: Icon(icon, color: SpotifyTokens.textBase, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

class SpotifyMediaCard extends StatefulWidget {
  const SpotifyMediaCard({super.key, required this.item});

  final SpotifyShelfItem item;

  @override
  State<SpotifyMediaCard> createState() => _SpotifyMediaCardState();
}

class _SpotifyMediaCardState extends State<SpotifyMediaCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered
            ? SpotifyTokens.backgroundHighlight
            : Colors.transparent,
        borderRadius: SpotifyTokens.radiusLargerAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: item.onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder:
                                (
                                  BuildContext context,
                                  BoxConstraints constraints,
                                ) {
                                  return item.coverBuilder?.call(
                                        constraints.maxWidth,
                                      ) ??
                                      SpotifyCover(
                                        url: item.coverUrl,
                                        size: constraints.maxWidth,
                                      );
                                },
                          ),
                        ),
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 160),
                            opacity: _hovered ? 1 : 0,
                            child: _GreenPlayButton(
                              onPressed: item.onPlay ?? item.onTap,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GreenPlayButton extends StatelessWidget {
  const _GreenPlayButton({this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpotifyTokens.green,
      shape: const CircleBorder(),
      elevation: 8,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: const SizedBox.square(
          dimension: 40,
          child: Icon(Icons.play_arrow, color: SpotifyTokens.black, size: 24),
        ),
      ),
    );
  }
}

class SpotifyQuickPick extends StatelessWidget {
  const SpotifyQuickPick({
    super.key,
    required this.title,
    this.coverUrl,
    this.coverBuilder,
    this.onTap,
  });

  final String title;
  final String? coverUrl;
  final Widget Function(double size)? coverBuilder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: SpotifyTokens.tintedBase,
      borderRadius: SpotifyTokens.radiusLargerAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: <Widget>[
            const SizedBox(width: 8),
            coverBuilder?.call(48) ??
                SpotifyCover(
                  url: coverUrl,
                  size: 48,
                  borderRadius: SpotifyTokens.radiusBaseAll,
                ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
