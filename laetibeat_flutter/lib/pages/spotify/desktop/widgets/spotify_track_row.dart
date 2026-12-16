import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/player_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import 'spotify_cover.dart';

class SpotifyTrackRow extends ConsumerStatefulWidget {
  const SpotifyTrackRow({
    super.key,
    required this.index,
    required this.track,
    required this.onTap,
  });

  final int index;
  final rust.UiTrack track;
  final VoidCallback onTap;

  @override
  ConsumerState<SpotifyTrackRow> createState() => _SpotifyTrackRowState();
}

class _SpotifyTrackRowState extends ConsumerState<SpotifyTrackRow> {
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
        PopupMenuDivider(),
        PopupMenuItem<String>(value: 'copy', height: 40, child: Text('复制歌曲信息')),
      ],
    );
    if (!mounted || selected == null) return;
    switch (selected) {
      case 'play':
        widget.onTap();
      case 'next':
        ref.read(playerProvider.notifier).insertNext(<rust.UiTrack>[
          widget.track,
        ]);
      case 'copy':
        await Clipboard.setData(
          ClipboardData(text: '${widget.track.title} - ${widget.track.artist}'),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCurrent = ref.watch(
      playerProvider.select((state) => state.current?.id == widget.track.id),
    );
    return Listener(
      onPointerDown: (event) {
        if (event.buttons == kSecondaryMouseButton) {
          _showMenu(context, event.position);
        }
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: _hovered ? SpotifyTokens.tintedBase : Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            child: SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: <Widget>[
                    SizedBox(
                      width: 24,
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
                    SpotifyCover(
                      track: widget.track,
                      size: 40,
                      borderRadius: SpotifyTokens.radiusBaseAll,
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
                              color: isCurrent
                                  ? SpotifyTokens.green
                                  : SpotifyTokens.textBase,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: Text(
                        widget.track.album,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 56,
                      child: Text(
                        widget.track.duration,
                        textAlign: TextAlign.right,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 32,
                      child: AnimatedOpacity(
                        opacity: _hovered ? 1 : 0,
                        duration: const Duration(milliseconds: 120),
                        child: IconButton(
                          tooltip: '更多',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 32,
                          ),
                          icon: const Icon(Icons.more_horiz, size: 18),
                          color: SpotifyTokens.textSubdued,
                          onPressed: () =>
                              _showMenu(context, _buttonPosition(context)),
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

  Offset _buttonPosition(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return Offset.zero;
    return box.localToGlobal(Offset(box.size.width - 24, 28));
  }
}
