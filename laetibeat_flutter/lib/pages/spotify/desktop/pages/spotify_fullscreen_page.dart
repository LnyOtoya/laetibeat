import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/lyric_provider.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/settings/lyrics_settings.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_cover.dart';

class SpotifyFullscreenPage extends ConsumerStatefulWidget {
  const SpotifyFullscreenPage({super.key, this.initialShowLyrics = false});

  final bool initialShowLyrics;

  @override
  ConsumerState<SpotifyFullscreenPage> createState() =>
      _SpotifyFullscreenPageState();
}

class _SpotifyFullscreenPageState extends ConsumerState<SpotifyFullscreenPage> {
  late bool _showLyrics;
  bool _controlsVisible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _showLyrics = widget.initialShowLyrics;
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _controlsVisible = false);
    });
  }

  void _showControls() {
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    _scheduleHide();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final player = ref.watch(playerProvider);
    final track = player.current;
    final notifier = ref.read(playerProvider.notifier);
    final durationMs = player.duration.inMilliseconds;
    final progress = durationMs <= 0
        ? 0.0
        : (player.position.inMilliseconds / durationMs).clamp(0.0, 1.0);
    final lyrics = ref.watch(lyricsProvider);
    final displayMode = ref.watch(lyricsDisplayModeProvider);

    return Scaffold(
      backgroundColor: SpotifyTokens.black,
      body: MouseRegion(
        onHover: (_) => _showControls(),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _showLyrics
                    ? _LyricsBackdrop(
                        key: const ValueKey<String>('lyrics'),
                        lyrics: lyrics,
                        mode: displayMode,
                        theme: theme,
                      )
                    : _ArtworkBackdrop(
                        key: const ValueKey<String>('artwork'),
                        track: track,
                      ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Row(
                    children: <Widget>[
                      IconButton(
                        tooltip: '退出全屏',
                        icon: const Icon(Icons.keyboard_arrow_down, size: 32),
                        color: SpotifyTokens.textBase,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('正在播放', style: theme.textTheme.titleMedium),
                      ),
                      IconButton(
                        tooltip: _showLyrics ? '显示封面' : '显示歌词',
                        icon: Icon(
                          _showLyrics ? Icons.album : Icons.lyrics_outlined,
                        ),
                        color: SpotifyTokens.textBase,
                        onPressed: () => setState(() {
                          _showLyrics = !_showLyrics;
                          _showControls();
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(32, 24, 32, 28),
                  decoration: BoxDecoration(
                    color: SpotifyTokens.black.withValues(alpha: .42),
                  ),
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
                                  track?.title ?? '未播放',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  track?.artist ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: '喜欢',
                            icon: const Icon(Icons.favorite_border),
                            color: SpotifyTokens.textSubdued,
                            onPressed: () {},
                          ),
                          IconButton(
                            tooltip: '更多',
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
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          IconButton(
                            tooltip: '随机',
                            icon: const Icon(Icons.shuffle),
                            color: player.shuffle
                                ? SpotifyTokens.green
                                : SpotifyTokens.textSubdued,
                            onPressed: notifier.toggleShuffle,
                          ),
                          IconButton(
                            tooltip: '上一首',
                            icon: const Icon(Icons.skip_previous, size: 30),
                            color: SpotifyTokens.textBase,
                            onPressed: notifier.prev,
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: SpotifyTokens.textBase,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: notifier.toggle,
                              child: SizedBox.square(
                                dimension: 48,
                                child: Icon(
                                  player.isPlaying
                                      ? Icons.pause
                                      : Icons.play_arrow,
                                  color: SpotifyTokens.black,
                                  size: 30,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: '下一首',
                            icon: const Icon(Icons.skip_next, size: 30),
                            color: SpotifyTokens.textBase,
                            onPressed: notifier.next,
                          ),
                          IconButton(
                            tooltip: '循环',
                            icon: Icon(
                              player.repeatMode == PlaybackRepeatMode.single
                                  ? Icons.repeat_one
                                  : Icons.repeat,
                            ),
                            color: player.repeatMode == PlaybackRepeatMode.off
                                ? SpotifyTokens.textSubdued
                                : SpotifyTokens.green,
                            onPressed: notifier.cycleRepeat,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArtworkBackdrop extends StatelessWidget {
  const _ArtworkBackdrop({super.key, required this.track});

  final rust.UiTrack? track;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 420),
        child: AspectRatio(
          aspectRatio: 1,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return SpotifyCover(
                  track: track,
                  size: math.min(constraints.maxWidth, constraints.maxHeight),
                  borderRadius: SpotifyTokens.radiusLarger2All,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LyricsBackdrop extends StatelessWidget {
  const _LyricsBackdrop({
    super.key,
    required this.lyrics,
    required this.mode,
    required this.theme,
  });

  final AsyncValue<Lyrics?> lyrics;
  final LyricsDisplayMode mode;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return lyrics.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: SpotifyTokens.green),
      ),
      error: (_, _) => const Center(
        child: Text(
          '歌词加载失败',
          style: TextStyle(color: SpotifyTokens.textSubdued),
        ),
      ),
      data: (value) {
        if (value == null) {
          return const Center(
            child: Text(
              '暂无歌词',
              style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 16),
            ),
          );
        }
        final presentation = lyricsPresentation(value, mode);
        final lines = presentation.rawText
            .split('\n')
            .map((line) => line.replaceAll(RegExp(r'\[[^\]]*\]'), '').trim())
            .where((line) => line.isNotEmpty)
            .toList(growable: false);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(96, 96, 96, 220),
          itemCount: lines.length,
          itemBuilder: (BuildContext context, int index) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                lines[index],
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: SpotifyTokens.textBase,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

String _formatTime(Duration duration) {
  final seconds = duration.inSeconds;
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}
