import 'dart:convert';
import 'dart:math' as math;

import 'package:laetibeat/src/rust/api/simple.dart' as rust;

/// 已通过记录阈值的播放会话
class PlaySessionEvent {
  const PlaySessionEvent({
    required this.source,
    required this.sourceId,
    required this.trackId,
    required this.startedAt,
    required this.listenedMs,
    required this.durationMs,
    required this.completed,
    required this.skipped,
    required this.neteaseScrobbleEligible,
    required this.queueSource,
    required this.metadataJson,
    required this.playbackOrigin,
  });

  final String source;
  final String sourceId;
  final String trackId;

  /// Unix 毫秒
  final int startedAt;
  final int listenedMs;
  final int durationMs;
  final bool completed;
  final bool skipped;
  final bool neteaseScrobbleEligible;
  final String? queueSource;
  final String? metadataJson;
  final String? playbackOrigin;
}

/// 把播放器的状态变化整理成"播放会话",达到阈值后产出一条事件。
///
/// 只负责会话生命周期和阈值判断,不直接访问 Riverpod/DB;
/// 具体写库由上层通过 [onEvent] 完成。
class PlaybackSessionTracker {
  PlaybackSessionTracker({
    required this.sourceId,
    required this.queueSource,
    required this.onEvent,
  });

  /// 会话开始时读取当前音乐库来源标识
  final String Function() sourceId;

  /// 会话开始时读取队列来源(如"搜索"/专辑名)
  final String Function() queueSource;

  final void Function(PlaySessionEvent event) onEvent;

  _Session? _session;

  /// 切歌/开始播放新曲目:结算上一段(记为跳过),再开启新会话
  void onTrackChanged(rust.UiTrack? track) {
    _finalize(completed: false);
    if (track == null) return;
    final isOpenSubsonic = track.source == 'opensubsonic';
    final isLx = track.source == 'lx';
    final isNetease = track.source == 'netease';
    final isQq = track.source == 'qq';
    _session = _Session(
      track: track,
      source: isLx
          ? 'lx'
          : isOpenSubsonic
          ? 'opensubsonic'
          : isNetease
          ? 'netease'
          : isQq
          ? 'qq'
          : 'local',
      sourceId: isOpenSubsonic || isLx || isNetease || isQq
          ? track.sourceId
          : sourceId(),
      trackId: isNetease || isQq
          ? _platformTrackId(track)
          : isOpenSubsonic || isLx
          ? track.id
          : (track.relativePath ?? track.id),
      queueSource: queueSource(),
      startedAt: DateTime.now().millisecondsSinceEpoch,
      durationMs: track.durationSeconds.toInt() * 1000,
      neteaseScrobbleEligible: false,
      playbackOrigin: null,
    );
  }

  void setNeteaseScrobbleEligible(bool eligible) {
    final session = _session;
    if (session == null || session.source != 'netease') return;
    session.neteaseScrobbleEligible = eligible;
  }

  void setPlaybackOrigin(String? origin) {
    final session = _session;
    if (session == null) return;
    session.playbackOrigin = origin;
  }

  String _platformTrackId(rust.UiTrack track) {
    final prefix = '${track.source}:';
    return track.id.startsWith(prefix)
        ? track.id.substring(prefix.length)
        : track.id;
  }

  void onPlaying(bool playing) {
    final session = _session;
    if (session == null) return;
    session.playing = playing;
    if (playing) session.sawPlay = true;
  }

  /// 正常播放推进才累计;seek/回退产生的跳变不计入收听时长
  void onPosition(Duration position) {
    final session = _session;
    if (session == null) return;
    final ms = position.inMilliseconds;
    if (session.playing && session.sawPlay) {
      final delta = ms - session.lastPositionMs;
      if (delta > 0 && delta < 3000) {
        session.listenedMs += delta;
      }
    }
    session.lastPositionMs = ms;
  }

  void onSeek(Duration position) {
    _session?.lastPositionMs = position.inMilliseconds;
  }

  /// 曲目自然播完
  void onCompleted() {
    _finalize(completed: true);
  }

  void _finalize({required bool completed}) {
    final session = _session;
    _session = null;
    if (session == null || !session.sawPlay) return;

    // 30 秒或半首(短歌),与主流 scrobble 阈值一致
    final threshold = session.durationMs > 0
        ? math.min(30000, (session.durationMs * 0.5).round())
        : 30000;
    if (session.listenedMs < threshold) return;

    final track = session.track;
    onEvent(
      PlaySessionEvent(
        source: session.source,
        sourceId: session.sourceId,
        trackId: session.trackId,
        startedAt: session.startedAt,
        listenedMs: session.listenedMs,
        durationMs: session.durationMs,
        completed: completed,
        skipped: !completed,
        neteaseScrobbleEligible: session.neteaseScrobbleEligible,
        queueSource: session.queueSource,
        playbackOrigin: session.playbackOrigin,
        metadataJson: jsonEncode(<String, Object?>{
          'title': track.title,
          'artist': track.artist,
          'album': track.album,
          'albumId': track.albumId,
          'artistId': track.artistId,
          'genre': track.genre,
          'coverId': track.coverId,
        }),
      ),
    );
  }
}

class _Session {
  _Session({
    required this.track,
    required this.source,
    required this.sourceId,
    required this.trackId,
    required this.queueSource,
    required this.startedAt,
    required this.durationMs,
    required this.neteaseScrobbleEligible,
    required this.playbackOrigin,
  });

  final rust.UiTrack track;
  final String source;
  final String sourceId;
  final String trackId;
  final String queueSource;
  final int startedAt;
  final int durationMs;
  bool neteaseScrobbleEligible;
  String? playbackOrigin;

  int listenedMs = 0;
  int lastPositionMs = 0;
  bool playing = false;
  bool sawPlay = false;
}
