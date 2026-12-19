import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/src/rust/api/stats.dart' as rust_stats;

import '../player/playback_stats.dart';
import '../online/online_provider.dart';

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

/// 按时间段查询本机指定音源播放记录。
typedef LocalListenRange = ({String source, DateTime start, DateTime end});
final localListenFootprintProvider =
    FutureProvider.family<LocalListenFootprint, LocalListenRange>((
      ref,
      range,
    ) async {
      ref.watch(statsRevisionProvider);
      final data = await rust_stats.queryListenFootprint(
        source: range.source,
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

/// 本机最近播放歌曲（按 source 过滤并按曲目去重）。
typedef LocalRecentKey = ({String source, int limit});

final localRecentTracksProvider =
    FutureProvider.family<List<rust.UiTrack>, LocalRecentKey>((ref, key) async {
      ref.watch(statsRevisionProvider);
      final events = await rust_stats.queryRecentPlayEvents(
        limit: (key.limit * 5).clamp(200, 1000),
      );
      final seen = <String>{};
      final tracks = <rust.UiTrack>[];
      for (final event in events) {
        if (event.source != key.source) continue;
        if (key.source == 'netease' &&
            event.playbackOrigin == 'netease_preview') {
          continue;
        }
        final trackId = event.trackId.trim();
        if (trackId.isEmpty || !seen.add(trackId)) continue;
        Map<String, dynamic> metadata = const <String, dynamic>{};
        final rawMeta = event.metadataJson;
        if (rawMeta != null && rawMeta.trim().isNotEmpty) {
          try {
            final decoded = jsonDecode(rawMeta);
            if (decoded is Map) {
              metadata = Map<String, dynamic>.from(decoded);
            }
          } catch (_) {
            // 损坏的元数据快照按无元数据处理。
          }
        }
        String text(String field) => metadata[field]?.toString().trim() ?? '';
        final title = text('title').isEmpty ? trackId : text('title');
        final artist = text('artist');
        final album = text('album');
        final cover = text('coverId');
        final durationMs = event.trackDurationMs?.toInt() ?? 0;
        final seconds = (durationMs / 1000).round();
        final duration =
            '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
        final extra = <String, String>{
          'platformId': trackId,
          'songId': trackId,
          if (key.source == 'qq') 'songmid': trackId,
          'source': key.source,
        };
        tracks.add(
          rust.UiTrack(
            id: '${key.source}:$trackId',
            title: title,
            artist: artist,
            album: album,
            albumArtist: artist,
            albumId: text('albumId'),
            artistId: text('artistId'),
            duration: duration,
            durationSeconds: BigInt.from(seconds),
            path: '',
            source: key.source,
            sourceId: key.source,
            coverId: cover.isEmpty ? null : cover,
            sourceExtraJson: jsonEncode(extra),
          ),
        );
        if (tracks.length >= key.limit) break;
      }
      return tracks;
    });

/// 本机指定音源累计收听秒数（用于 QQ 账号卡片显示总听歌时长）。
final localListenTotalSecondsProvider = FutureProvider.family<int, String>((
  ref,
  source,
) async {
  ref.watch(statsRevisionProvider);
  final data = await rust_stats.queryListenFootprint(
    source: source,
    sourceId: '',
    startMs: 0,
    endMs: DateTime.now().millisecondsSinceEpoch + 60000,
    includePreview: false,
  );
  return data.listenedMs.toInt() ~/ 1000;
});
