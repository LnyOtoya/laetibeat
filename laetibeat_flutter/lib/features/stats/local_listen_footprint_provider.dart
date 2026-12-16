import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/stats.dart' as rust_stats;

import '../../../widgets/player/playback_stats.dart';
import '../../../widgets/settings/online_provider.dart';

/// 本地听歌足迹中的歌曲条目。
class LocalListenTrack {
  const LocalListenTrack({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.artistId,
    required this.coverUrl,
    required this.durationMs,
    required this.playCount,
    required this.listenedMs,
  });

  final String trackId;
  final String title;
  final String artist;
  final String album;
  final String albumId;
  final String artistId;
  final String coverUrl;
  final int durationMs;
  final int playCount;
  final int listenedMs;
}

/// 本机听歌足迹。
class LocalListenFootprint {
  const LocalListenFootprint({
    required this.snapshot,
    required this.playCount,
    required this.topTracks,
  });

  /// 复用官方足迹页面的展示模型。
  final OnlineListenSnapshot snapshot;
  final int playCount;
  final List<LocalListenTrack> topTracks;

  bool get isEmpty => snapshot.isEmpty && topTracks.isEmpty;
}

typedef LocalListenRange = ({DateTime start, DateTime end});

/// 按时间段查询本机网易云播放记录。
final localListenFootprintProvider =
    FutureProvider.family<LocalListenFootprint, LocalListenRange>((
      ref,
      range,
    ) async {
      ref.watch(statsRevisionProvider);
      final data = await rust_stats.queryListenFootprint(
        source: 'netease',
        sourceId: '',
        startMs: range.start.millisecondsSinceEpoch,
        endMs: range.end.millisecondsSinceEpoch,
        includePreview: false,
      );
      return LocalListenFootprint(
        snapshot: OnlineListenSnapshot(
          type: 'local',
          startTime: range.start.millisecondsSinceEpoch,
          endTime: range.end.millisecondsSinceEpoch,
          playDuration: data.listenedMs.toInt() ~/ 1000,
          listenDays: data.listenDays.toInt(),
          daily: <OnlineListenDaily>[
            for (final day in data.daily)
              OnlineListenDaily(
                period: day.date,
                duration: day.listenedMs.toInt() ~/ 1000,
                podcastDuration: 0,
                audiobookDuration: 0,
                reachLimit: false,
              ),
          ],
          songCount: data.trackCount.toInt(),
          redCount: 0,
          coverUrls: const <String>[],
          friends: const <OnlineListenFriend>[],
        ),
        playCount: data.playCount.toInt(),
        topTracks: <LocalListenTrack>[
          for (final track in data.topTracks)
            LocalListenTrack(
              trackId: track.trackId,
              title: track.title.trim().isEmpty ? track.trackId : track.title,
              artist: track.artist,
              album: track.album,
              albumId: track.albumId,
              artistId: track.artistId,
              coverUrl: track.coverUrl,
              durationMs: track.durationMs.toInt(),
              playCount: track.playCount.toInt(),
              listenedMs: track.listenedMs.toInt(),
            ),
        ],
      );
    });
