import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../features/online/online_provider.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import 'mock_data.dart';

class SpotifyLyricLine {
  const SpotifyLyricLine({
    required this.time,
    required this.text,
    this.translation,
    this.romanization,
  });

  final Duration time;
  final String text;
  final String? translation;
  final String? romanization;
}

final RegExp _lrcTimestamp = RegExp(
  r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]',
);

int? _timestampMs(RegExpMatch match) {
  final minutes = int.tryParse(match.group(1) ?? '');
  final seconds = int.tryParse(match.group(2) ?? '');
  if (minutes == null || seconds == null) return null;
  final fraction = match.group(3) ?? '';
  var millis = 0;
  if (fraction.length == 1) {
    millis = int.parse(fraction) * 100;
  } else if (fraction.length == 2) {
    millis = int.parse(fraction) * 10;
  } else if (fraction.length == 3) {
    millis = int.parse(fraction);
  }
  return minutes * 60 * 1000 + seconds * 1000 + millis;
}

Map<int, String> _parseLrcMap(String? text) {
  final result = <int, String>{};
  if (text == null || text.trim().isEmpty) return result;
  for (final rawLine in text.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final matches = _lrcTimestamp.allMatches(line).toList();
    if (matches.isEmpty) continue;
    final content = line.substring(matches.last.end).trim();
    if (content.isEmpty) continue;
    for (final match in matches) {
      final ms = _timestampMs(match);
      if (ms != null) result[ms] = content;
    }
  }
  return result;
}

List<SpotifyLyricLine> parseSpotifyLyrics(
  String lyric, {
  String? translation,
  String? romanization,
}) {
  final translationMap = _parseLrcMap(translation);
  final romanizationMap = _parseLrcMap(romanization);
  final lines = <SpotifyLyricLine>[];
  for (final rawLine in lyric.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final matches = _lrcTimestamp.allMatches(line).toList();
    if (matches.isEmpty) continue;
    final text = line.substring(matches.last.end).trim();
    if (text.isEmpty) continue;
    for (final match in matches) {
      final ms = _timestampMs(match);
      if (ms == null) continue;
      lines.add(
        SpotifyLyricLine(
          time: Duration(milliseconds: ms),
          text: text,
          translation: translationMap[ms],
          romanization: romanizationMap[ms],
        ),
      );
    }
  }
  lines.sort((a, b) => a.time.compareTo(b.time));
  return lines;
}

int spotifyActiveLyricIndex(List<SpotifyLyricLine> lines, Duration position) {
  var active = -1;
  for (var index = 0; index < lines.length; index++) {
    if (lines[index].time <= position) {
      active = index;
    } else {
      break;
    }
  }
  return active;
}

List<SpotifyLyricLine> _placeholderLyrics(Duration duration) {
  final total = duration.inMilliseconds <= 0 ? 180000 : duration.inMilliseconds;
  final step = total / 10;
  return <SpotifyLyricLine>[
    for (var index = 0; index < 10; index++)
      SpotifyLyricLine(
        time: Duration(milliseconds: (step * index).round()),
        text: '第${_chineseNumber(index + 1)}行歌词',
      ),
  ];
}

String _chineseNumber(int value) {
  const names = <String>['一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];
  if (value >= 1 && value <= names.length) return names[value - 1];
  return '$value';
}

class SpotifyLyricsView extends ConsumerStatefulWidget {
  const SpotifyLyricsView({
    super.key,
    required this.track,
    required this.position,
    this.duration = Duration.zero,
    this.onSeek,
    this.padding = const EdgeInsets.fromLTRB(48, 24, 48, 120),
    this.fontSize = 28,
    this.alignment = CrossAxisAlignment.start,
  });

  final MockTrack track;
  final Duration position;
  final Duration duration;
  final ValueChanged<Duration>? onSeek;
  final EdgeInsets padding;
  final double fontSize;
  final CrossAxisAlignment alignment;

  @override
  ConsumerState<SpotifyLyricsView> createState() => _SpotifyLyricsViewState();
}

class _SpotifyLyricsViewState extends ConsumerState<SpotifyLyricsView> {
  final ScrollController _controller = ScrollController();
  final Map<int, GlobalKey> _lineKeys = <int, GlobalKey>{};
  int _lastActive = -1;
  String _lastTrackKey = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _revealActive(int active) {
    if (active < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lineContext = _lineKeys[active]?.currentContext;
      if (lineContext == null) return;
      Scrollable.ensureVisible(
        lineContext,
        alignment: 0.4,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _seekTo(Duration time) {
    if (widget.onSeek != null) {
      widget.onSeek!(time);
      return;
    }
    if (widget.track.realTrack == null) return;
    ref.read(playerProvider.notifier).seek(time);
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final realTrack = track.realTrack;
    if (realTrack == null) {
      return _buildLines(
        _placeholderLyrics(widget.duration),
        placeholder: true,
      );
    }
    final provider = onlineLyricProvider((
      source: realTrack.source,
      id: onlinePlatformId(realTrack),
    ));
    final async = ref.watch(provider);
    return async.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(color: SpotifyTokens.green),
        ),
      ),
      error: (Object error, StackTrace? stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                '歌词加载失败',
                style: TextStyle(
                  color: SpotifyTokens.textBase,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => ref.invalidate(provider),
                style: TextButton.styleFrom(
                  foregroundColor: SpotifyTokens.textBase,
                ),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      ),
      data: (lyric) {
        final lines = parseSpotifyLyrics(
          lyric.lyric,
          translation: lyric.translation,
          romanization: lyric.romanization,
        );
        if (lines.isEmpty) {
          return const Center(
            child: Text(
              '纯音乐，请欣赏',
              style: TextStyle(
                color: SpotifyTokens.textBase,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }
        return _buildLines(lines);
      },
    );
  }

  Widget _buildLines(List<SpotifyLyricLine> lines, {bool placeholder = false}) {
    final active = spotifyActiveLyricIndex(lines, widget.position);
    final trackKey = '${widget.track.id}:${lines.length}';
    if (trackKey != _lastTrackKey) {
      _lastTrackKey = trackKey;
      _lineKeys.clear();
      _lastActive = -1;
    }
    if (active != _lastActive) {
      _lastActive = active;
      _revealActive(active);
    }
    return ListView.builder(
      controller: _controller,
      padding: widget.padding,
      itemCount: lines.length,
      itemBuilder: (BuildContext context, int index) {
        final line = lines[index];
        final isActive = index == active;
        final key = _lineKeys.putIfAbsent(index, GlobalKey.new);
        return Padding(
          key: key,
          padding: const EdgeInsets.only(bottom: 20),
          child: InkWell(
            borderRadius: SpotifyTokens.radiusBaseAll,
            onTap: placeholder || widget.track.realTrack == null
                ? null
                : () => _seekTo(line.time),
            child: Column(
              crossAxisAlignment: widget.alignment,
              children: <Widget>[
                Text(
                  line.text,
                  style: TextStyle(
                    color: isActive
                        ? SpotifyTokens.textBase
                        : const Color(0xB3FFFFFF),
                    fontSize: isActive
                        ? widget.fontSize
                        : widget.fontSize * .82,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                    height: 1.3,
                    letterSpacing: -.2,
                  ),
                ),
                if (line.translation != null &&
                    line.translation!.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    line.translation!,
                    style: TextStyle(
                      color: isActive
                          ? const Color(0xCCFFFFFF)
                          : const Color(0x80FFFFFF),
                      fontSize: widget.fontSize * .55,
                      height: 1.35,
                    ),
                  ),
                ],
                if (line.romanization != null &&
                    line.romanization!.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    line.romanization!,
                    style: TextStyle(
                      color: const Color(0x66FFFFFF),
                      fontSize: widget.fontSize * .45,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class SpotifyNowPlayingLyrics extends ConsumerWidget {
  const SpotifyNowPlayingLyrics({
    super.key,
    required this.track,
    required this.position,
    required this.onOpen,
  });

  final MockTrack track;
  final Duration position;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final realTrack = track.realTrack;
    if (realTrack == null) {
      return InkWell(
        onTap: onOpen,
        child: const Text(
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
      );
    }
    final async = ref.watch(
      onlineLyricProvider((
        source: realTrack.source,
        id: onlinePlatformId(realTrack),
      )),
    );
    return InkWell(
      onTap: onOpen,
      child: async.when(
        loading: () => const Text(
          '正在加载歌词…',
          style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 14),
        ),
        error: (Object error, StackTrace? stack) => const Text(
          '歌词加载失败',
          style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 14),
        ),
        data: (lyric) {
          final lines = parseSpotifyLyrics(
            lyric.lyric,
            translation: lyric.translation,
            romanization: lyric.romanization,
          );
          if (lines.isEmpty) {
            return const Text(
              '纯音乐，请欣赏',
              style: TextStyle(
                color: SpotifyTokens.textBase,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            );
          }
          final active = spotifyActiveLyricIndex(lines, position);
          final currentIndex = active < 0 ? 0 : active;
          final current = lines[currentIndex];
          final next = currentIndex + 1 < lines.length
              ? lines[currentIndex + 1]
              : null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                current.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SpotifyTokens.textBase,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
              if (current.translation != null &&
                  current.translation!.trim().isNotEmpty)
                Text(
                  current.translation!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xB3FFFFFF),
                    fontSize: 13,
                  ),
                ),
              if (next != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  next.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SpotifyTokens.textSubdued,
                    fontSize: 14,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
