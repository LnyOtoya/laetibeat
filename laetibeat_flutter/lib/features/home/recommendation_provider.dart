import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/src/rust/api/stats.dart' as rust_stats;
import 'package:laetibeat/src/rust/api/subsonic.dart' as rust_subsonic;

import '../../app/app_mode.dart';

import '../player/playback_stats.dart';
import '../library/remote_browser_provider.dart';
import '../library/music_library_provider.dart';
import '../library/subsonic_provider.dart';

/// 首页"为你推荐"的三种模式
enum RecommendMode { neverPlayed, longTimeNoSee, mostPlayed }

const int _fourteenDaysMs = 14 * 24 * 60 * 60 * 1000;

/// 推荐卡片使用的统一专辑模型,本地与远端共用。
class RecommendedAlbum {
  const RecommendedAlbum({
    required this.title,
    required this.artist,
    required this.tracks,
    this.coverTrack,
    this.remoteSourceId,
    this.remoteCoverId,
  });

  final String title;
  final String artist;

  /// 可直接播放的曲目(远端曲目已转换为 UiTrack)
  final List<rust.UiTrack> tracks;

  /// 本地封面代表曲目
  final rust.UiTrack? coverTrack;

  /// 远端封面来源(与 coverTrack 二选一)
  final String? remoteSourceId;
  final String? remoteCoverId;

  bool get isRemote => remoteSourceId != null;
}

/// 用户手动刷新推荐的轮次。增加该值会让推荐重新计算并轮换候选。
class RecommendationRefreshNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void refresh() => state++;
}

final recommendationRefreshProvider =
    NotifierProvider<RecommendationRefreshNotifier, int>(
      RecommendationRefreshNotifier.new,
    );

/// 专辑级推荐:把本地与远端曲目统计聚合到专辑,再按模式排序。
/// 统计加载中/无历史时回退到最近添加,保证首页不空。
final albumRecommendationsProvider =
    FutureProvider.family<List<RecommendedAlbum>, RecommendMode>((
      ref,
      mode,
    ) async {
      final appMode = ref.watch(appModeProvider);
      final includeLocal = appMode != AppMode.subsonic;
      final includeRemote = appMode == AppMode.subsonic;
      final library = includeLocal
          ? ref.watch(musicLibraryProvider).value
          : null;
      final stats =
          ref.watch(allTrackStatsProvider).value ??
          const <String, rust_stats.UiTrackStat>{};
      final servers = includeRemote
          ? ref.watch(subsonicServersProvider).value ??
                const <SubsonicServerConfig>[]
          : const <SubsonicServerConfig>[];
      final config = servers.isEmpty ? null : servers.first;

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final refreshToken = ref.watch(recommendationRefreshProvider);
      final scored = <_AlbumScore>[];

      // 本地专辑
      if (includeLocal && library != null) {
        final byId = {for (final track in library.tracks) track.id: track};
        final localSourceId = library.directory ?? '';
        for (final album in library.albums) {
          final tracks = <rust.UiTrack>[
            for (final id in album.trackIds)
              if (byId[id] != null) byId[id]!,
          ];
          if (tracks.isEmpty) continue;

          var latestMtime = 0;
          for (final track in tracks) {
            final mtime = track.modifiedMs?.toInt() ?? 0;
            if (mtime > latestMtime) latestMtime = mtime;
          }

          final score = _scoreTracks(
            tracks: tracks,
            stats: stats,
            statKeyFor: (track) => trackStatKey(
              'local',
              localSourceId,
              track.relativePath ?? track.id,
            ),
          );
          scored.add(
            _AlbumScore(
              album: RecommendedAlbum(
                title: album.title,
                artist: album.artist,
                tracks: tracks,
                coverTrack: byId[album.coverTrackId],
              ),
              plays: score.plays,
              skips: score.skips,
              completion: score.completion,
              lastPlayedAt: score.lastPlayedAt,
              latestMtime: latestMtime,
            ),
          );
        }
      }

      // 远端专辑:读已同步的 SQLite 快照
      if (includeRemote && config != null) {
        try {
          final remoteAlbums = await ref.watch(
            remoteAllAlbumsProvider(config.id).future,
          );
          final remoteTracks = await ref.watch(
            remoteAllTracksProvider(config.id).future,
          );
          if (remoteAlbums.isNotEmpty && remoteTracks.isNotEmpty) {
            final tracksByAlbum = <String, List<rust.UiTrack>>{};
            for (final track in remoteTracks) {
              final albumId = track.albumId;
              if (albumId == null || albumId.isEmpty) continue;
              (tracksByAlbum[albumId] ??= <rust.UiTrack>[]).add(
                remoteTrackToUiTrack(track, config.id),
              );
            }

            for (final album in remoteAlbums) {
              final tracks = tracksByAlbum[album.id];
              if (tracks == null || tracks.isEmpty) continue;

              final score = _scoreTracks(
                tracks: tracks,
                stats: stats,
                statKeyFor: (track) =>
                    trackStatKey('opensubsonic', config.id, track.id),
              );
              scored.add(
                _AlbumScore(
                  album: RecommendedAlbum(
                    title: album.title,
                    artist: album.artist,
                    tracks: tracks,
                    remoteSourceId: config.id,
                    remoteCoverId: album.coverId ?? _firstCoverId(tracks),
                  ),
                  plays: score.plays,
                  skips: score.skips,
                  completion: score.completion,
                  lastPlayedAt: score.lastPlayedAt,
                  latestMtime: 0,
                ),
              );
            }
          }
        } catch (e) {
          debugPrint('加载远端推荐数据失败: $e');
        }
      }

      if (scored.isEmpty) return const <RecommendedAlbum>[];

      final candidates = _candidatesFor(mode, scored, nowMs, refreshToken);
      final rotated = _rotateCandidates(candidates, refreshToken, 22);
      return _pickWithArtistDiversity(
        rotated,
        22,
      ).map((entry) => entry.album).toList();
    });

List<_AlbumScore> _candidatesFor(
  RecommendMode mode,
  List<_AlbumScore> scored,
  int nowMs,
  int refreshToken,
) {
  List<_AlbumScore> candidates;
  switch (mode) {
    case RecommendMode.neverPlayed:
      candidates = scored.where((s) => s.plays == 0).toList()
        ..sort((a, b) => b.latestMtime.compareTo(a.latestMtime));
      // 同一天保持稳定,但在最近添加的前 12 张里做轮换
      if (candidates.length > 1) {
        final window = candidates.take(12).toList()
          ..shuffle(Random(_dailySeed() + 1 + refreshToken));
        candidates = [...window, ...candidates.skip(12)];
      }
      break;
    case RecommendMode.longTimeNoSee:
      candidates =
          scored
              .where(
                (s) =>
                    s.plays > 0 &&
                    s.lastPlayedAt > 0 &&
                    nowMs - s.lastPlayedAt >= _fourteenDaysMs,
              )
              .toList()
            ..sort(
              (a, b) =>
                  b.longTimeScore(nowMs).compareTo(a.longTimeScore(nowMs)),
            );
      break;
    case RecommendMode.mostPlayed:
      candidates = scored.where((s) => s.plays > 0).toList()
        ..sort((a, b) => b.frequentScore.compareTo(a.frequentScore));
      break;
  }

  // 冷启动或数据不足:回退到最近添加
  if (candidates.isEmpty) {
    candidates = [...scored]
      ..sort((a, b) => b.latestMtime.compareTo(a.latestMtime));
  }
  return candidates;
}

/// 刷新时在候选足够多的情况下轮换起点，让用户真正看到另一批专辑。
List<_AlbumScore> _rotateCandidates(
  List<_AlbumScore> candidates,
  int refreshToken,
  int limit,
) {
  if (refreshToken <= 0 || candidates.length <= 1) return candidates;
  final step = candidates.length > limit
      ? limit
      : (candidates.length / 2).ceil();
  final offset = (refreshToken * step) % candidates.length;
  return [...candidates.skip(offset), ...candidates.take(offset)];
}

/// 先保证艺术家多样性:第一轮每个艺术家最多 1 张,数量不足再放宽到 2 张。
List<_AlbumScore> _pickWithArtistDiversity(
  List<_AlbumScore> candidates,
  int count,
) {
  final picked = <_AlbumScore>[];
  final artistCounts = <String, int>{};

  for (final candidate in candidates) {
    if (picked.length >= count) break;
    final used = artistCounts[candidate.artist] ?? 0;
    if (used >= 1) continue;
    picked.add(candidate);
    artistCounts[candidate.artist] = used + 1;
  }

  if (picked.length < count) {
    for (final candidate in candidates) {
      if (picked.length >= count) break;
      if (picked.contains(candidate)) continue;
      final used = artistCounts[candidate.artist] ?? 0;
      if (used >= 2) continue;
      picked.add(candidate);
      artistCounts[candidate.artist] = used + 1;
    }
  }

  // 数量不够时不再限制同一艺术家，保证能填满首页更多卡位。
  if (picked.length < count) {
    for (final candidate in candidates) {
      if (picked.length >= count) break;
      if (picked.contains(candidate)) continue;
      picked.add(candidate);
    }
  }

  return picked;
}

_TrackScore _scoreTracks({
  required List<rust.UiTrack> tracks,
  required Map<String, rust_stats.UiTrackStat> stats,
  required String Function(rust.UiTrack track) statKeyFor,
}) {
  var plays = 0;
  var skips = 0;
  var completedWeighted = 0.0;
  var lastPlayedAt = 0;

  for (final track in tracks) {
    final stat = stats[statKeyFor(track)];
    if (stat == null) continue;

    final playCount = stat.playCount.toInt();
    plays += playCount;
    skips += stat.skipCount.toInt();
    completedWeighted += stat.completionRate * playCount;

    final last = stat.lastPlayedAt.toInt();
    if (last > lastPlayedAt) lastPlayedAt = last;
  }

  return _TrackScore(
    plays: plays,
    skips: skips,
    completion: plays > 0 ? completedWeighted / plays : 0.0,
    lastPlayedAt: lastPlayedAt,
  );
}

String? _firstCoverId(List<rust.UiTrack> tracks) {
  for (final track in tracks) {
    final coverId = track.coverId;
    if (coverId != null && coverId.isNotEmpty) return coverId;
  }
  return null;
}

int _dailySeed() {
  final now = DateTime.now();
  return now.year * 10000 + now.month * 100 + now.day;
}

class _TrackScore {
  const _TrackScore({
    required this.plays,
    required this.skips,
    required this.completion,
    required this.lastPlayedAt,
  });

  final int plays;
  final int skips;
  final double completion;
  final int lastPlayedAt;
}

class _AlbumScore {
  const _AlbumScore({
    required this.album,
    required this.plays,
    required this.skips,
    required this.completion,
    required this.lastPlayedAt,
    required this.latestMtime,
  });

  final RecommendedAlbum album;
  final int plays;
  final int skips;
  final double completion;
  final int lastPlayedAt;
  final int latestMtime;

  String get artist => album.artist;

  /// 常听:播放次数 × 完成度,跳过作为负反馈
  double get frequentScore => plays * (0.5 + 0.5 * completion) - 0.5 * skips;

  /// 很久没听:历史亲和度 × 距上次播放天数权重
  double longTimeScore(int nowMs) {
    final days =
        (nowMs - lastPlayedAt) / const Duration(days: 1).inMilliseconds;
    return plays * (0.5 + 0.5 * completion) * (1 + days / 30);
  }
}

/// 最近聆听的 Subsonic 艺术家,用于“为你发现”。
class DiscoveryArtist {
  const DiscoveryArtist({
    required this.sourceId,
    required this.artistId,
    required this.name,
    this.coverId,
  });

  final String sourceId;
  final String artistId;
  final String name;
  final String? coverId;
}

/// “为你发现”的艺术家与相似歌曲。
class DiscoveryResult {
  const DiscoveryResult({required this.artist, required this.tracks});

  final DiscoveryArtist artist;
  final List<rust.UiTrack> tracks;
}

/// 手动“换一个艺术家”的轮换计数。
class DiscoveryRotationNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void next() => state++;
}

final discoveryRotationProvider =
    NotifierProvider<DiscoveryRotationNotifier, int>(
      DiscoveryRotationNotifier.new,
    );

/// 从最近播放事件中挑选一个 Subsonic 艺术家。
///
/// 事件按时间倒序,按 sourceId + artistId 去重;每天自动轮换一个,
/// 手动点击标题栏按钮时在当前最近艺术家列表中再往后轮换。
final recentDiscoveryArtistProvider = FutureProvider<DiscoveryArtist?>((
  ref,
) async {
  ref.watch(statsRevisionProvider);
  ref.watch(discoveryDayProvider);
  final rotation = ref.watch(discoveryRotationProvider);
  final servers =
      ref.watch(subsonicServersProvider).value ??
      const <SubsonicServerConfig>[];
  if (servers.isEmpty) return null;
  final validSourceIds = {for (final server in servers) server.id};

  List<rust_stats.UiPlayEvent> events;
  try {
    events = await rust_stats.queryRecentPlayEvents(limit: 240);
  } catch (error) {
    debugPrint('读取最近播放事件失败: $error');
    return null;
  }

  final candidates = <DiscoveryArtist>[];
  final seen = <String>{};
  for (final event in events) {
    if (event.source != 'opensubsonic' ||
        !validSourceIds.contains(event.sourceId)) {
      continue;
    }
    final metadata = _decodeDiscoveryMetadata(event.metadataJson);
    final artistId = metadata?['artistId']?.toString().trim() ?? '';
    if (artistId.isEmpty) continue;
    if (!seen.add('${event.sourceId}\u0000$artistId')) continue;

    final artistName = metadata?['artist']?.toString().trim() ?? '';
    candidates.add(
      DiscoveryArtist(
        sourceId: event.sourceId,
        artistId: artistId,
        name: artistName.isEmpty ? '未知艺术家' : artistName,
      ),
    );
  }
  if (candidates.isEmpty) return null;

  final index = (_discoveryDayIndex() + rotation) % candidates.length;
  final selected = candidates[index];

  String? coverId;
  try {
    final artists = await ref.read(
      remoteArtistsProvider(selected.sourceId).future,
    );
    for (final artist in artists) {
      if (artist.id == selected.artistId) {
        coverId = artist.coverId;
        break;
      }
    }
  } catch (error) {
    debugPrint('读取艺术家封面失败: $error');
  }

  return DiscoveryArtist(
    sourceId: selected.sourceId,
    artistId: selected.artistId,
    name: selected.name,
    coverId: coverId,
  );
});

typedef DiscoverySongsKey = ({String sourceId, String artistId});

/// 跨天时自动触发重新读取当天缓存。
final discoveryDayProvider = StreamProvider<int>((ref) async* {
  while (true) {
    final now = DateTime.now();
    final next = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    await Future<void>.delayed(
      next.difference(now) + const Duration(seconds: 1),
    );
    yield _discoveryDayIndex();
  }
});

/// getSimilarSongs2 返回的原始远端歌曲。
final discoverySongsProvider = FutureProvider.autoDispose
    .family<List<rust_subsonic.UiRemoteTrack>, DiscoverySongsKey>((ref, key) {
      return rust_subsonic.subsonicGetSimilarSongs(
        sourceId: key.sourceId,
        artistId: key.artistId,
        count: 12,
      );
    });

/// 首页“为你发现”区域的数据。
///
/// 当天已有缓存时直接读取,不做网络请求;只有缓存不存在时才选择艺术家、
/// 调用 getSimilarSongs2 并写入缓存。
final discoveryProvider = FutureProvider<DiscoveryResult?>((ref) async {
  final day = ref.watch(discoveryDayProvider);
  final dayKey = day.value ?? _discoveryDayIndex();

  final cached = await _loadDiscoveryCache(dayKey);
  if (cached != null) return cached;

  final artist = await ref.watch(recentDiscoveryArtistProvider.future);
  if (artist == null) return null;

  try {
    final remoteTracks = await ref.watch(
      discoverySongsProvider((
        sourceId: artist.sourceId,
        artistId: artist.artistId,
      )).future,
    );
    final result = _toDiscoveryResult(artist, remoteTracks);
    await _saveDiscoveryCache(dayKey, artist, remoteTracks);
    return result;
  } catch (error) {
    debugPrint('加载相似歌曲失败: $error');
    return DiscoveryResult(artist: artist, tracks: const <rust.UiTrack>[]);
  }
});

Future<DiscoveryResult?> _loadDiscoveryCache(int dayKey) async {
  try {
    final cache = await rust_subsonic.getDiscoveryCache(dayKey: dayKey);
    if (cache == null || cache.tracks.isEmpty) return null;
    return DiscoveryResult(
      artist: DiscoveryArtist(
        sourceId: cache.sourceId,
        artistId: cache.artistId,
        name: cache.artistName,
        coverId: cache.coverId,
      ),
      tracks: <rust.UiTrack>[
        for (final track in cache.tracks)
          remoteTrackToUiTrack(track, cache.sourceId),
      ],
    );
  } catch (error) {
    debugPrint('读取为你发现缓存失败: $error');
    return null;
  }
}

DiscoveryResult _toDiscoveryResult(
  DiscoveryArtist artist,
  List<rust_subsonic.UiRemoteTrack> remoteTracks,
) {
  return DiscoveryResult(
    artist: artist,
    tracks: <rust.UiTrack>[
      for (final track in remoteTracks)
        remoteTrackToUiTrack(track, artist.sourceId),
    ],
  );
}

Future<void> _saveDiscoveryCache(
  int dayKey,
  DiscoveryArtist artist,
  List<rust_subsonic.UiRemoteTrack> tracks,
) async {
  if (tracks.isEmpty) return;
  try {
    await rust_subsonic.saveDiscoveryCache(
      cache: rust_subsonic.UiDiscoveryCache(
        dayKey: dayKey,
        sourceId: artist.sourceId,
        artistId: artist.artistId,
        artistName: artist.name,
        coverId: artist.coverId,
        tracks: tracks,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  } catch (error) {
    debugPrint('写入为你发现缓存失败: $error');
  }
}

/// “为你发现”缓存服务:播放后预取,手动换一个时强制刷新。
class DiscoveryCacheService {
  DiscoveryCacheService(this._ref);

  final Ref _ref;
  bool _prefetching = false;

  /// 播放事件后异步补齐当天缓存;已有缓存时不做任何网络请求。
  Future<void> ensureToday() async {
    if (_prefetching) return;
    _prefetching = true;
    try {
      final dayKey = _discoveryDayIndex();
      final cache = await rust_subsonic.getDiscoveryCache(dayKey: dayKey);
      if (cache != null && cache.tracks.isNotEmpty) return;

      final artist = await _ref.read(recentDiscoveryArtistProvider.future);
      if (artist == null) return;
      final tracks = await _ref.read(
        discoverySongsProvider((
          sourceId: artist.sourceId,
          artistId: artist.artistId,
        )).future,
      );
      await _saveDiscoveryCache(dayKey, artist, tracks);
      _ref.invalidate(discoveryProvider);
    } catch (error) {
      debugPrint('预取为你发现失败: $error');
    } finally {
      _prefetching = false;
    }
  }

  /// 用户手动点击“换一个”:强制重新请求并覆盖当天缓存。
  Future<void> refresh() async {
    _ref.read(discoveryRotationProvider.notifier).next();
    try {
      final dayKey = _discoveryDayIndex();
      final artist = await _ref.read(recentDiscoveryArtistProvider.future);
      if (artist == null) return;
      final tracks = await _ref.read(
        discoverySongsProvider((
          sourceId: artist.sourceId,
          artistId: artist.artistId,
        )).future,
      );
      await _saveDiscoveryCache(dayKey, artist, tracks);
      _ref.invalidate(discoveryProvider);
    } catch (error) {
      debugPrint('刷新为你发现失败: $error');
    }
  }
}

final discoveryCacheServiceProvider = Provider<DiscoveryCacheService>(
  (ref) => DiscoveryCacheService(ref),
);

Map<String, dynamic>? _decodeDiscoveryMetadata(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}

/// 当地日期序号;同一天稳定,跨天自动换一个。
int _discoveryDayIndex() {
  final now = DateTime.now();
  final day = DateTime.utc(now.year, now.month, now.day);
  return day.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
}
