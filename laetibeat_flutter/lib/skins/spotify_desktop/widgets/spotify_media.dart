import 'package:material_ui/material_ui.dart';

import '../spotify_tokens.dart';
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

class SpotifyShelf extends StatelessWidget {
  const SpotifyShelf({super.key, required this.title, required this.items});

  final String title;
  final List<SpotifyShelfItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final columns = (constraints.maxWidth / 190).floor().clamp(2, 8);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.72,
                ),
                itemCount: items.length,
                itemBuilder: (BuildContext context, int index) {
                  return SpotifyMediaCard(item: items[index]);
                },
              );
            },
          ),
        ],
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
