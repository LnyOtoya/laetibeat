import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;

import '../../app/app_mode.dart';
import 'online_settings.dart';

const int onlineSearchPageSize = 10;

/// 在线模式写操作统一入口。UI 通过 Notifier/Provider 调用，
/// 业务函数本身只依赖 Riverpod 的 Ref，不依赖 WidgetRef。
class OnlineActions {
  const OnlineActions(this._ref);

  final Ref _ref;

  Future<void> clearCache() => onlineClearCache(_ref);

  Future<void> setArtistFollow({
    required String artistId,
    required bool followed,
  }) {
    return onlineSetArtistFollow(_ref, artistId: artistId, followed: followed);
  }

  Future<void> setUserFollow({required String userId, required bool followed}) {
    return onlineSetUserFollow(_ref, userId: userId, followed: followed);
  }

  Future<void> sharePrivateResource({
    required String userId,
    required String type,
    required String id,
    String message = '',
  }) {
    return onlineSharePrivateResource(
      _ref,
      userId: userId,
      type: type,
      id: id,
      message: message,
    );
  }

  Future<void> sendPrivateMessage({
    required String userId,
    required String message,
  }) {
    return onlineSendPrivateMessage(_ref, userId: userId, message: message);
  }

  Future<void> setOnlinePlaylistTrack({
    required String source,
    required String playlistId,
    required String trackId,
    required bool add,
  }) {
    return onlineSetPlaylistTrack(
      _ref,
      source: source,
      playlistId: playlistId,
      trackId: trackId,
      add: add,
    );
  }

  Future<void> setNeteasePlaylistTrack({
    required String playlistId,
    required String trackId,
    required bool add,
  }) {
    return setOnlinePlaylistTrack(
      source: 'netease',
      playlistId: playlistId,
      trackId: trackId,
      add: add,
    );
  }

  Future<String> createOnlinePlaylist({
    required String source,
    required String name,
    List<String> trackIds = const <String>[],
  }) async {
    final id = await onlineCreatePlaylist(
      _ref,
      source: source,
      name: name,
      trackIds: trackIds,
    );
    _ref.invalidate(onlineCreatedPlaylistsPageProvider);
    return id;
  }

  Future<String> createNeteasePlaylist({
    required String name,
    List<String> trackIds = const <String>[],
  }) => createOnlinePlaylist(source: 'netease', name: name, trackIds: trackIds);

  Future<void> renameNeteasePlaylist({
    required String playlistId,
    required String name,
  }) async {
    await onlineRenameNeteasePlaylist(_ref, playlistId: playlistId, name: name);
  }

  Future<void> updateNeteasePlaylist({
    required String playlistId,
    required String name,
    required String description,
  }) async {
    await onlineUpdateNeteasePlaylist(
      _ref,
      playlistId: playlistId,
      name: name,
      description: description,
    );
  }

  Future<void> deleteNeteasePlaylist({required String playlistId}) async {
    await onlineDeleteNeteasePlaylist(_ref, playlistId: playlistId);
  }
}

final onlineActionsProvider = Provider<OnlineActions>(
  (ref) => OnlineActions(ref),
);

/// Manual refresh only: clear the host's persisted response cache so the
/// following provider invalidations hit upstream instead of returning cache.
Future<void> onlineClearCache(Ref ref) async {
  final baseUrl = ref.read(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) return;
  final token = await ref.read(onlineTokenProvider.future);
  if (token == null || token.isEmpty) return;
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('$baseUrl/laetibeat/cache/clear'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    await request.close();
  } catch (_) {
    // 清理失败不阻塞手动刷新流程；最坏情况是继续展示旧快照。
  } finally {
    client.close(force: true);
  }
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

class OnlineMembership {
  const OnlineMembership({
    required this.key,
    required this.label,
    required this.level,
    required this.active,
    required this.expiresAt,
  });

  final String key;
  final String label;
  final int level;
  final bool active;
  final int expiresAt;

  factory OnlineMembership.fromJson(Map<String, dynamic> json) {
    return OnlineMembership(
      key: json['key'] as String? ?? '',
      label: json['label'] as String? ?? '',
      level: _asInt(json['level']),
      active: json['active'] as bool? ?? false,
      expiresAt: _asInt(json['expires_at']),
    );
  }
}

class OnlineWikiPerson {
  const OnlineWikiPerson({
    required this.id,
    required this.name,
    required this.avatarUrl,
  });

  final String id;
  final String name;
  final String? avatarUrl;

  factory OnlineWikiPerson.fromJson(Map<String, dynamic> json) {
    return OnlineWikiPerson(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      avatarUrl: json['avatar'] as String?,
    );
  }
}

class OnlineWikiAlbum {
  const OnlineWikiAlbum({required this.id, required this.name});

  final String id;
  final String name;

  factory OnlineWikiAlbum.fromJson(Map<String, dynamic> json) {
    return OnlineWikiAlbum(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
    );
  }
}

class OnlineWikiMeta {
  const OnlineWikiMeta({
    required this.id,
    required this.text,
    required this.jumpUrl,
  });

  final String id;
  final String text;
  final String? jumpUrl;

  factory OnlineWikiMeta.fromJson(Map<String, dynamic> json) {
    return OnlineWikiMeta(
      id: json['id']?.toString() ?? '',
      text: json['text'] as String? ?? '',
      jumpUrl: json['jump_url'] as String?,
    );
  }
}

class OnlineWikiEntertainment {
  const OnlineWikiEntertainment({
    required this.id,
    required this.title,
    required this.type,
    required this.resourceType,
    required this.imageUrl,
    required this.jumpUrl,
  });

  final String id;
  final String title;
  final String type;
  final String resourceType;
  final String? imageUrl;
  final String? jumpUrl;
}

class OnlineWikiMv {
  const OnlineWikiMv({
    required this.id,
    required this.title,
    required this.artists,
    required this.playCount,
    required this.coverUrl,
    required this.publishTime,
    required this.duration,
  });

  final String id;
  final String title;
  final String artists;
  final int playCount;
  final String? coverUrl;
  final String publishTime;
  final int duration;
}

class OnlineWikiInstrument {
  const OnlineWikiInstrument({
    required this.code,
    required this.name,
    required this.iconUrl,
  });

  final int code;
  final String name;
  final String? iconUrl;
}

class OnlineWikiSheet {
  const OnlineWikiSheet({
    required this.id,
    required this.name,
    required this.instruments,
    required this.coverUrl,
    required this.totalPageSize,
    required this.difficulty,
    required this.musicKey,
    required this.playVersion,
    required this.chordName,
    required this.bpm,
  });

  final int id;
  final String name;
  final List<OnlineWikiInstrument> instruments;
  final String? coverUrl;
  final int totalPageSize;
  final String difficulty;
  final String musicKey;
  final String playVersion;
  final String chordName;
  final int bpm;
}

class OnlineSongWiki {
  const OnlineSongWiki({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.summary,
    required this.bpm,
    required this.language,
    required this.publishTime,
    required this.releaseDate,
    required this.releaseVersion,
    required this.instrument,
    required this.duration,
    required this.album,
    required this.artists,
    required this.lyricists,
    required this.composers,
    required this.arrangers,
    required this.genres,
    required this.tags,
    required this.tagItems,
    required this.entertainments,
    required this.mvs,
    required this.sheets,
    required this.mvIds,
    required this.hasLyrics,
  });

  final String id;
  final String title;
  final String subtitle;
  final String summary;
  final String bpm;
  final String language;
  final int publishTime;
  final String releaseDate;
  final String releaseVersion;
  final String instrument;
  final int duration;
  final OnlineWikiAlbum album;
  final List<OnlineWikiPerson> artists;
  final List<OnlineWikiPerson> lyricists;
  final List<OnlineWikiPerson> composers;
  final List<OnlineWikiPerson> arrangers;
  final List<OnlineWikiMeta> genres;
  final List<String> tags;
  final List<OnlineWikiMeta> tagItems;
  final List<OnlineWikiEntertainment> entertainments;
  final List<OnlineWikiMv> mvs;
  final List<OnlineWikiSheet> sheets;
  final List<String> mvIds;
  final bool hasLyrics;

  factory OnlineSongWiki.fromJson(Map<String, dynamic> json) {
    List<OnlineWikiPerson> people(dynamic value) => value is List
        ? value
              .whereType<Map>()
              .map(
                (item) =>
                    OnlineWikiPerson.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList(growable: false)
        : const <OnlineWikiPerson>[];
    List<OnlineWikiMeta> metas(dynamic value) => value is List
        ? value
              .whereType<Map>()
              .map(
                (item) =>
                    OnlineWikiMeta.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList(growable: false)
        : const <OnlineWikiMeta>[];
    final album = json['album'];
    final tagItems = metas(json['tags']);
    final mvs = json['mvs'] is List
        ? (json['mvs'] as List)
              .whereType<Map>()
              .map((item) {
                final map = Map<String, dynamic>.from(item);
                return OnlineWikiMv(
                  id: map['id']?.toString() ?? '',
                  title: map['title'] as String? ?? '',
                  artists: map['artists'] as String? ?? '',
                  playCount: _asInt(map['play_count']),
                  coverUrl: map['cover'] as String?,
                  publishTime: map['publish_time'] as String? ?? '',
                  duration: _asInt(map['duration']),
                );
              })
              .toList(growable: false)
        : const <OnlineWikiMv>[];
    final sheets = json['sheets'] is List
        ? (json['sheets'] as List)
              .whereType<Map>()
              .map((item) {
                final map = Map<String, dynamic>.from(item);
                final instruments = map['instruments'];
                return OnlineWikiSheet(
                  id: _asInt(map['id']),
                  name: map['name'] as String? ?? '',
                  instruments: instruments is List
                      ? instruments
                            .whereType<Map>()
                            .map((value) {
                              final instrument = Map<String, dynamic>.from(
                                value,
                              );
                              return OnlineWikiInstrument(
                                code: _asInt(instrument['code']),
                                name: instrument['name'] as String? ?? '',
                                iconUrl: instrument['icon'] as String?,
                              );
                            })
                            .toList(growable: false)
                      : const <OnlineWikiInstrument>[],
                  coverUrl: map['cover'] as String?,
                  totalPageSize: _asInt(map['total_page_size']),
                  difficulty: map['difficulty'] as String? ?? '',
                  musicKey: map['music_key'] as String? ?? '',
                  playVersion: map['play_version'] as String? ?? '',
                  chordName: map['chord_name'] as String? ?? '',
                  bpm: _asInt(map['bpm']),
                );
              })
              .toList(growable: false)
        : const <OnlineWikiSheet>[];
    final entertainments = json['entertainments'] is List
        ? (json['entertainments'] as List)
              .whereType<Map>()
              .map((item) {
                final map = Map<String, dynamic>.from(item);
                return OnlineWikiEntertainment(
                  id: map['id']?.toString() ?? '',
                  title: map['title'] as String? ?? '',
                  type: map['type'] as String? ?? '',
                  resourceType: map['resource_type'] as String? ?? '',
                  imageUrl: map['image'] as String?,
                  jumpUrl: map['jump_url'] as String?,
                );
              })
              .toList(growable: false)
        : const <OnlineWikiEntertainment>[];
    return OnlineSongWiki(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      bpm: json['bpm']?.toString() ?? '',
      language: json['language'] as String? ?? '',
      publishTime: _asInt(json['publish_time']),
      releaseDate: json['release_date'] as String? ?? '',
      releaseVersion: json['release_version'] as String? ?? '',
      instrument: json['instrument'] as String? ?? '',
      duration: _asInt(json['duration']),
      album: album is Map
          ? OnlineWikiAlbum.fromJson(Map<String, dynamic>.from(album))
          : const OnlineWikiAlbum(id: '', name: ''),
      artists: people(json['artists']),
      lyricists: people(json['lyricists']),
      composers: people(json['composers']),
      arrangers: people(json['arrangers']),
      genres: metas(json['genres']),
      tags: tagItems.map((item) => item.text).toList(growable: false),
      tagItems: tagItems,
      entertainments: entertainments,
      mvs: mvs,
      sheets: sheets,
      mvIds: mvs.map((item) => item.id).toList(growable: false),
      hasLyrics: json['has_lyrics'] as bool? ?? false,
    );
  }
}

class OnlineListenDaily {
  const OnlineListenDaily({
    required this.period,
    required this.duration,
    required this.podcastDuration,
    required this.audiobookDuration,
    required this.reachLimit,
  });

  final String period;
  final int duration;
  final int podcastDuration;
  final int audiobookDuration;
  final bool reachLimit;

  factory OnlineListenDaily.fromJson(Map<String, dynamic> json) {
    return OnlineListenDaily(
      period: json['period'] as String? ?? '',
      duration: _asInt(json['duration']),
      podcastDuration: _asInt(json['podcast_duration']),
      audiobookDuration: _asInt(json['audiobook_duration']),
      reachLimit: json['reach_limit'] as bool? ?? false,
    );
  }
}

class OnlineListenFriend {
  const OnlineListenFriend({
    required this.userId,
    required this.username,
    required this.avatarUrl,
    required this.songName,
    required this.songCoverUrl,
    required this.artistName,
  });

  final String userId;
  final String username;
  final String? avatarUrl;
  final String songName;
  final String? songCoverUrl;
  final String artistName;

  factory OnlineListenFriend.fromJson(Map<String, dynamic> json) {
    return OnlineListenFriend(
      userId: json['user_id']?.toString() ?? '',
      username: json['username'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String?,
      songName: json['song_name'] as String? ?? '',
      songCoverUrl: json['song_cover'] as String?,
      artistName: json['artist_name'] as String? ?? '',
    );
  }
}

class OnlineListenSnapshot {
  const OnlineListenSnapshot({
    required this.type,
    required this.startTime,
    required this.endTime,
    required this.playDuration,
    required this.listenDays,
    required this.daily,
    required this.songCount,
    required this.redCount,
    required this.coverUrls,
    required this.friends,
  });

  final String type;
  final int startTime;
  final int endTime;
  final int playDuration;
  final int listenDays;
  final List<OnlineListenDaily> daily;
  final int songCount;
  final int redCount;
  final List<String> coverUrls;
  final List<OnlineListenFriend> friends;

  bool get isEmpty =>
      playDuration == 0 &&
      daily.every((item) => item.duration == 0) &&
      songCount == 0;

  factory OnlineListenSnapshot.fromJson(Map<String, dynamic> json) {
    final daily = json['daily'];
    final covers = json['cover_urls'];
    final friends = json['friends'];
    return OnlineListenSnapshot(
      type: json['type'] as String? ?? '',
      startTime: _asInt(json['start_time']),
      endTime: _asInt(json['end_time']),
      playDuration: _asInt(json['play_duration']),
      listenDays: _asInt(json['listen_days']),
      daily: daily is List
          ? daily
                .whereType<Map>()
                .map(
                  (value) => OnlineListenDaily.fromJson(
                    Map<String, dynamic>.from(value),
                  ),
                )
                .toList(growable: false)
          : const <OnlineListenDaily>[],
      songCount: _asInt(json['song_count']),
      redCount: _asInt(json['red_count']),
      coverUrls: covers is List
          ? covers.map((value) => value.toString()).toList(growable: false)
          : const <String>[],
      friends: friends is List
          ? friends
                .whereType<Map>()
                .map(
                  (value) => OnlineListenFriend.fromJson(
                    Map<String, dynamic>.from(value),
                  ),
                )
                .toList(growable: false)
          : const <OnlineListenFriend>[],
    );
  }
}

class OnlineListenYearItem {
  const OnlineListenYearItem({
    required this.year,
    required this.playNum,
    required this.playDuration,
  });

  final int year;
  final int playNum;
  final int playDuration;

  factory OnlineListenYearItem.fromJson(Map<String, dynamic> json) {
    return OnlineListenYearItem(
      year: _asInt(json['year']),
      playNum: _asInt(json['play_num']),
      playDuration: _asInt(json['play_duration']),
    );
  }
}

class OnlineListenYearReport {
  const OnlineListenYearReport({
    required this.displayYear,
    required this.years,
  });

  final int displayYear;
  final List<OnlineListenYearItem> years;
}

class OnlineListenTodaySong {
  const OnlineListenTodaySong({
    required this.id,
    required this.name,
    required this.coverUrl,
    required this.artist,
    required this.redStar,
  });

  final String id;
  final String name;
  final String? coverUrl;
  final String artist;
  final bool redStar;

  factory OnlineListenTodaySong.fromJson(Map<String, dynamic> json) {
    final artists = json['artists'];
    final artist = artists is List && artists.isNotEmpty
        ? (artists.first is Map
              ? (artists.first as Map)['name']?.toString() ?? ''
              : '')
        : '';
    return OnlineListenTodaySong(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      coverUrl: json['cover'] as String?,
      artist: artist,
      redStar: json['red_star'] as bool? ?? false,
    );
  }
}

class OnlineUserLevel {
  const OnlineUserLevel({
    required this.level,
    required this.progress,
    required this.nowPlayCount,
    required this.nextPlayCount,
    required this.nowLoginCount,
    required this.nextLoginCount,
    required this.info,
  });

  final int level;
  final double progress;
  final int nowPlayCount;
  final int nextPlayCount;
  final int nowLoginCount;
  final int nextLoginCount;
  final String info;

  List<String> get benefits => info
      .split(r'$')
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList(growable: false);

  factory OnlineUserLevel.fromJson(Map<String, dynamic> json) {
    return OnlineUserLevel(
      level: _asInt(json['level']),
      progress: (json['progress'] as num?)?.toDouble() ?? 0,
      nowPlayCount: _asInt(json['nowPlayCount']),
      nextPlayCount: _asInt(json['nextPlayCount']),
      nowLoginCount: _asInt(json['nowLoginCount']),
      nextLoginCount: _asInt(json['nextLoginCount']),
      info: json['info'] as String? ?? '',
    );
  }
}

class OnlineMusicGeneReportEntry {
  const OnlineMusicGeneReportEntry({required this.month, required this.num});

  final int month;
  final int num;

  factory OnlineMusicGeneReportEntry.fromJson(Map<String, dynamic> json) {
    return OnlineMusicGeneReportEntry(
      month: _asInt(json['month']),
      num: _asInt(json['num']),
    );
  }
}

class OnlineMusicGeneItem {
  const OnlineMusicGeneItem({
    required this.title,
    required this.value,
    required this.pic,
    required this.subtitle,
  });

  final String title;
  final String value;
  final String pic;
  final String subtitle;

  factory OnlineMusicGeneItem.fromJson(Map<String, dynamic> json) {
    return OnlineMusicGeneItem(
      title: json['title'] as String? ?? '',
      value: json['value']?.toString() ?? '',
      pic: json['pic'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
    );
  }
}

class OnlineMusicGeneCard {
  const OnlineMusicGeneCard({
    required this.showType,
    required this.kind,
    required this.title,
    required this.keyword,
    required this.slogan,
    required this.pic,
    required this.value,
    required this.items,
  });

  final int showType;
  final String kind;
  final String title;
  final String keyword;
  final String slogan;
  final String pic;
  final String value;
  final List<OnlineMusicGeneItem> items;

  factory OnlineMusicGeneCard.fromJson(Map<String, dynamic> json) {
    final items = json['items'];
    return OnlineMusicGeneCard(
      showType: _asInt(json['show_type']),
      kind: json['kind'] as String? ?? '',
      title: json['title'] as String? ?? '',
      keyword: json['keyword'] as String? ?? '',
      slogan: json['slogan'] as String? ?? '',
      pic: json['pic'] as String? ?? '',
      value: json['value'] as String? ?? '',
      items: items is List
          ? items
                .whereType<Map>()
                .map(
                  (item) => OnlineMusicGeneItem.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
          : const <OnlineMusicGeneItem>[],
    );
  }
}

class OnlineMusicGeneInterpretation {
  const OnlineMusicGeneInterpretation({
    required this.title,
    required this.content,
  });

  final String title;
  final String content;

  factory OnlineMusicGeneInterpretation.fromJson(Map<String, dynamic> json) {
    return OnlineMusicGeneInterpretation(
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
    );
  }
}

class OnlineMusicGene {
  const OnlineMusicGene({
    required this.nickname,
    required this.avatarUrl,
    required this.signature,
    required this.currentMonth,
    required this.monthlyReport,
    required this.mainDescription,
    required this.tags,
    required this.interpretations,
    required this.cards,
  });

  final String nickname;
  final String avatarUrl;
  final String signature;
  final int currentMonth;
  final List<OnlineMusicGeneReportEntry> monthlyReport;
  final String mainDescription;
  final List<String> tags;
  final List<OnlineMusicGeneInterpretation> interpretations;
  final List<OnlineMusicGeneCard> cards;

  factory OnlineMusicGene.fromJson(Map<String, dynamic> json) {
    List<T> mapList<T>(Object? value, T Function(Map<String, dynamic>) build) {
      return value is List
          ? value
                .whereType<Map>()
                .map((item) => build(Map<String, dynamic>.from(item)))
                .toList(growable: false)
          : <T>[];
    }

    return OnlineMusicGene(
      nickname: json['nickname'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String? ?? '',
      signature: json['signature'] as String? ?? '',
      currentMonth: _asInt(json['current_month']),
      monthlyReport: mapList(
        json['monthly_report'],
        OnlineMusicGeneReportEntry.fromJson,
      ),
      mainDescription: json['main_description'] as String? ?? '',
      tags: json['tags'] is List
          ? (json['tags'] as List)
                .map((item) => item.toString())
                .where((item) => item.isNotEmpty)
                .toList(growable: false)
          : const <String>[],
      interpretations: mapList(
        json['interpretation_cards'],
        OnlineMusicGeneInterpretation.fromJson,
      ),
      cards: mapList(json['cards'], OnlineMusicGeneCard.fromJson),
    );
  }
}

class OnlineProfileBadge {
  const OnlineProfileBadge({
    required this.title,
    required this.iconUrl,
    this.level = 0,
  });

  final String title;
  final String iconUrl;
  final int level;

  factory OnlineProfileBadge.fromJson(Map<String, dynamic> json) {
    return OnlineProfileBadge(
      title: (json['title'] ?? json['name'] ?? '').toString(),
      iconUrl: (json['icon_url'] ?? json['iconUrl'] ?? '').toString(),
      level: _asInt(json['level']),
    );
  }
}

class OnlineUserProfile {
  const OnlineUserProfile({
    required this.uid,
    required this.nickname,
    required this.avatarUrl,
    required this.signature,
    required this.level,
    required this.follows,
    required this.followeds,
    required this.listenSeconds,
    required this.listenSongs,
    required this.createDays,
    required this.vipType,
    required this.memberships,
    this.accountType = '',
    this.gender = '',
    this.constellation = '',
    this.location = '',
    this.certifications = const <OnlineProfileBadge>[],
    this.medals = const <OnlineProfileBadge>[],
    this.medalTotal = 0,
    this.decorations = const <String>[],
  });

  final int uid;
  final String nickname;
  final String avatarUrl;
  final String signature;
  final int level;
  final int follows;
  final int followeds;
  final int listenSeconds;
  final int listenSongs;
  final int createDays;
  final int vipType;
  final List<OnlineMembership> memberships;
  final String accountType;
  final String gender;
  final String constellation;
  final String location;
  final List<OnlineProfileBadge> certifications;
  final List<OnlineProfileBadge> medals;
  final int medalTotal;
  final List<String> decorations;

  int get listenHours => listenSeconds ~/ 3600;
  List<OnlineMembership> get activeMemberships =>
      memberships.where((value) => value.active).toList(growable: false);

  factory OnlineUserProfile.fromJson(Map<String, dynamic> json) {
    final memberships = json['memberships'];
    List<OnlineProfileBadge> badgeList(Object? value) {
      return value is List
          ? value
                .whereType<Map>()
                .map(
                  (item) => OnlineProfileBadge.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
          : const <OnlineProfileBadge>[];
    }

    return OnlineUserProfile(
      uid: _asInt(json['uid']),
      nickname: json['nickname'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String? ?? '',
      signature: json['signature'] as String? ?? '',
      level: _asInt(json['level']),
      follows: _asInt(json['follows']),
      followeds: _asInt(json['followeds']),
      listenSeconds: _asInt(json['listen_seconds']),
      listenSongs: _asInt(json['listen_songs']),
      createDays: _asInt(json['create_days']),
      vipType: _asInt(json['vip_type']),
      memberships: memberships is List
          ? memberships
                .whereType<Map>()
                .map(
                  (value) => OnlineMembership.fromJson(
                    Map<String, dynamic>.from(value),
                  ),
                )
                .toList(growable: false)
          : const <OnlineMembership>[],
      accountType: json['account_type'] as String? ?? '',
      gender: json['gender'] as String? ?? '',
      constellation: json['constellation'] as String? ?? '',
      location: json['location'] as String? ?? '',
      certifications: badgeList(json['certifications']),
      medals: badgeList(json['medals']),
      medalTotal: _asInt(json['medal_total']),
      decorations: json['decorations'] is List
          ? (json['decorations'] as List)
                .map((item) => item.toString())
                .where((item) => item.isNotEmpty)
                .toList(growable: false)
          : const <String>[],
    );
  }
}

class OnlineArtist {
  const OnlineArtist({
    required this.id,
    required this.name,
    required this.coverUrl,
    required this.aliases,
    required this.albumCount,
    required this.trackCount,
  });

  final String id;
  final String name;
  final String? coverUrl;
  final List<String> aliases;
  final int albumCount;
  final int trackCount;

  factory OnlineArtist.fromJson(Map<String, dynamic> json) {
    final aliases = json['alias'];
    return OnlineArtist(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      coverUrl: json['cover'] as String?,
      aliases: aliases is List
          ? aliases.map((value) => value.toString()).toList(growable: false)
          : const <String>[],
      albumCount: _asInt(json['album_count']),
      trackCount: _asInt(json['track_count']),
    );
  }
}

class OnlineFollowUser {
  const OnlineFollowUser({
    required this.id,
    required this.nickname,
    required this.avatarUrl,
    required this.signature,
    required this.follows,
    required this.followeds,
    required this.userType,
    required this.playlistCount,
  });

  final String id;
  final String nickname;
  final String? avatarUrl;
  final String signature;
  final int follows;
  final int followeds;
  final int userType;
  final int playlistCount;

  factory OnlineFollowUser.fromJson(Map<String, dynamic> json) {
    return OnlineFollowUser(
      id: json['id']?.toString() ?? '',
      nickname: json['nickname'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String?,
      signature: json['signature'] as String? ?? '',
      follows: _asInt(json['follows']),
      followeds: _asInt(json['followeds']),
      userType: _asInt(json['user_type']),
      playlistCount: _asInt(json['playlist_count']),
    );
  }
}

class OnlineArtistPage {
  const OnlineArtistPage({
    required this.artists,
    required this.hasMore,
    required this.total,
  });

  final List<OnlineArtist> artists;
  final bool hasMore;
  final int total;
}

class OnlineFollowUserPage {
  const OnlineFollowUserPage({
    required this.users,
    required this.hasMore,
    this.total,
  });

  final List<OnlineFollowUser> users;
  final bool hasMore;
  final int? total;
}

class OnlineArtistIdentity {
  const OnlineArtistIdentity({required this.name, required this.count});

  final String name;
  final int count;

  factory OnlineArtistIdentity.fromJson(Map<String, dynamic> json) {
    return OnlineArtistIdentity(
      name: json['name'] as String? ?? '',
      count: _asInt(json['count']),
    );
  }
}

class OnlineUserDetail {
  const OnlineUserDetail({
    required this.id,
    required this.nickname,
    required this.avatarUrl,
    required this.signature,
    required this.description,
    required this.identifyDesc,
    required this.userType,
    required this.authStatus,
    required this.follows,
    required this.followeds,
    required this.playlistCount,
    required this.allSubscribedCount,
    required this.level,
    required this.listenSongs,
    required this.followed,
    required this.followTime,
    this.friends = 0,
    this.gender = '',
    this.constellation = '',
  });

  final String id;
  final String nickname;
  final String? avatarUrl;
  final String signature;
  final String description;
  final String identifyDesc;
  final int userType;
  final int authStatus;
  final int follows;
  final int followeds;
  final int playlistCount;
  final int allSubscribedCount;
  final int level;
  final int listenSongs;
  final bool followed;
  final int followTime;
  final int friends;
  final String gender;
  final String constellation;

  bool get isArtistAccount => userType != 0 || authStatus != 0;

  factory OnlineUserDetail.fromJson(Map<String, dynamic> json) {
    return OnlineUserDetail(
      id: json['id']?.toString() ?? '',
      nickname: json['nickname'] as String? ?? '',
      avatarUrl: json['avatar_url'] as String?,
      signature: json['signature'] as String? ?? '',
      description: json['description'] as String? ?? '',
      identifyDesc: json['identify_desc'] as String? ?? '',
      userType: _asInt(json['user_type']),
      authStatus: _asInt(json['auth_status']),
      follows: _asInt(json['follows']),
      followeds: _asInt(json['followeds']),
      playlistCount: _asInt(json['playlist_count']),
      allSubscribedCount: _asInt(json['all_subscribed_count']),
      level: _asInt(json['level']),
      listenSongs: _asInt(json['listen_songs']),
      followed: json['followed'] as bool? ?? false,
      followTime: _asInt(json['follow_time']),
      friends: _asInt(json['friends']),
      gender: json['gender'] as String? ?? '',
      constellation: json['constellation'] as String? ?? '',
    );
  }
}

class OnlineUserPlaylistEntry {
  const OnlineUserPlaylistEntry({
    required this.id,
    required this.name,
    required this.coverUrl,
    required this.trackCount,
    required this.playCount,
    required this.creator,
    required this.creatorId,
    required this.specialType,
    required this.subscribed,
  });

  final String id;
  final String name;
  final String? coverUrl;
  final int trackCount;
  final int playCount;
  final String creator;
  final String creatorId;
  final int specialType;
  final bool? subscribed;

  bool isCreatedBy(String uid) => creatorId == uid && specialType != 5;
  bool isCollectedBy(String uid) => creatorId != uid;

  factory OnlineUserPlaylistEntry.fromJson(Map<String, dynamic> json) {
    return OnlineUserPlaylistEntry(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      coverUrl: json['cover'] as String?,
      trackCount: _asInt(json['track_count']),
      playCount: _asInt(json['play_count']),
      creator: json['creator'] as String? ?? '',
      creatorId: json['creator_id']?.toString() ?? '',
      specialType: _asInt(json['special_type']),
      subscribed: json['subscribed'] as bool?,
    );
  }
}

class OnlineUserPlaylistPage {
  const OnlineUserPlaylistPage({
    required this.playlists,
    required this.hasMore,
  });

  final List<OnlineUserPlaylistEntry> playlists;
  final bool hasMore;
}

class OnlinePrivateMessage {
  const OnlinePrivateMessage({
    required this.id,
    required this.fromUserId,
    required this.fromNickname,
    required this.fromAvatar,
    required this.toUserId,
    required this.content,
    required this.kind,
    required this.text,
    required this.shareTitle,
    required this.shareName,
    required this.shareSubtitle,
    required this.shareCoverUrl,
    required this.targetId,
    required this.track,
    required this.time,
    required this.type,
  });

  final String id;
  final String fromUserId;
  final String fromNickname;
  final String? fromAvatar;
  final String toUserId;
  final String content;
  final String kind;
  final String text;
  final String shareTitle;
  final String shareName;
  final String shareSubtitle;
  final String? shareCoverUrl;
  final String targetId;
  final rust.UiTrack? track;
  final int time;
  final int type;

  factory OnlinePrivateMessage.fromJson(Map<String, dynamic> json) {
    final trackJson = json['track'];
    return OnlinePrivateMessage(
      id: json['id']?.toString() ?? '',
      fromUserId: json['from_user_id']?.toString() ?? '',
      fromNickname: json['from_nickname'] as String? ?? '',
      fromAvatar: json['from_avatar'] as String?,
      toUserId: json['to_user_id']?.toString() ?? '',
      content: json['content'] as String? ?? '',
      kind: json['kind'] as String? ?? 'text',
      text: json['text'] as String? ?? '',
      shareTitle: json['share_title'] as String? ?? '',
      shareName: json['share_name'] as String? ?? '',
      shareSubtitle: json['share_subtitle'] as String? ?? '',
      shareCoverUrl: json['share_cover'] as String?,
      targetId: json['target_id']?.toString() ?? '',
      track: trackJson is Map
          ? onlineTrackFromJson(Map<String, dynamic>.from(trackJson))
          : null,
      time: _asInt(json['time']),
      type: _asInt(json['type']),
    );
  }
}

class OnlineArtistDetail {
  const OnlineArtistDetail({
    required this.id,
    required this.name,
    required this.coverUrl,
    required this.avatarUrl,
    required this.aliases,
    required this.transNames,
    required this.identities,
    required this.identifyTags,
    required this.identifyDesc,
    required this.secondaryIdentities,
    required this.briefDesc,
    required this.albumCount,
    required this.trackCount,
    required this.mvCount,
    this.foreignName = '',
    this.genres = const <String>[],
    this.area = '',
    this.birthday = '',
    this.debut = '',
    this.instrument = '',
    this.photos = const <String>[],
  });

  final String id;
  final String name;
  final String? coverUrl;
  final String? avatarUrl;
  final List<String> aliases;
  final List<String> transNames;
  final List<String> identities;
  final List<String> identifyTags;
  final String identifyDesc;
  final List<OnlineArtistIdentity> secondaryIdentities;
  final String briefDesc;
  final int albumCount;
  final int trackCount;
  final int mvCount;
  final String foreignName;
  final List<String> genres;
  final String area;
  final String birthday;
  final String debut;
  final String instrument;
  final List<String> photos;

  factory OnlineArtistDetail.fromJson(Map<String, dynamic> json) {
    List<String> stringList(Object? value) {
      return value is List
          ? value.map((item) => item.toString()).toList(growable: false)
          : const <String>[];
    }

    final secondary = json['secondary_identities'];
    return OnlineArtistDetail(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      coverUrl: json['cover'] as String?,
      avatarUrl: json['avatar'] as String?,
      aliases: stringList(json['alias']),
      transNames: stringList(json['trans_names']),
      identities: stringList(json['identities']),
      identifyTags: stringList(json['identify_tag']),
      identifyDesc: json['identify_desc'] as String? ?? '',
      secondaryIdentities: secondary is List
          ? secondary
                .whereType<Map>()
                .map(
                  (value) => OnlineArtistIdentity.fromJson(
                    Map<String, dynamic>.from(value),
                  ),
                )
                .toList(growable: false)
          : const <OnlineArtistIdentity>[],
      briefDesc: json['brief_desc'] as String? ?? '',
      albumCount: _asInt(json['album_count']),
      trackCount: _asInt(json['track_count']),
      mvCount: _asInt(json['mv_count']),
      foreignName: json['foreign_name'] as String? ?? '',
      genres: stringList(json['genres']),
      area: json['area'] as String? ?? '',
      birthday: json['birthday'] as String? ?? '',
      debut: json['debut'] as String? ?? '',
      instrument: json['instrument'] as String? ?? '',
      photos: stringList(json['photos']),
    );
  }
}

class OnlineArtistFollowInfo {
  const OnlineArtistFollowInfo({
    required this.followed,
    required this.fansCount,
    required this.followCount,
    required this.followDays,
    required this.followDay,
  });

  final bool followed;
  final int fansCount;
  final int followCount;
  final int followDays;
  final String followDay;

  factory OnlineArtistFollowInfo.fromJson(Map<String, dynamic> json) {
    return OnlineArtistFollowInfo(
      followed: json['followed'] as bool? ?? false,
      fansCount: _asInt(json['fans_count']),
      followCount: _asInt(json['follow_count']),
      followDays: _asInt(json['follow_days']),
      followDay: json['follow_day'] as String? ?? '',
    );
  }
}

class OnlineArtistAlbum {
  const OnlineArtistAlbum({
    required this.id,
    required this.name,
    required this.coverUrl,
    required this.type,
    required this.subType,
    required this.size,
    required this.publishTime,
    required this.company,
  });

  final String id;
  final String name;
  final String? coverUrl;
  final String type;
  final String subType;
  final int size;
  final int publishTime;
  final String company;

  factory OnlineArtistAlbum.fromJson(Map<String, dynamic> json) {
    return OnlineArtistAlbum(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      coverUrl: json['cover'] as String?,
      type: json['type'] as String? ?? '',
      subType: json['sub_type'] as String? ?? '',
      size: _asInt(json['size']),
      publishTime: _asInt(json['publish_time']),
      company: json['company'] as String? ?? '',
    );
  }
}

class OnlineArtistAlbumPage {
  const OnlineArtistAlbumPage({required this.albums, required this.hasMore});

  final List<OnlineArtistAlbum> albums;
  final bool hasMore;
}

class OnlineArtistWikiSection {
  const OnlineArtistWikiSection({required this.title, required this.text});

  final String title;
  final String text;

  factory OnlineArtistWikiSection.fromJson(Map<String, dynamic> json) {
    return OnlineArtistWikiSection(
      title: json['title'] as String? ?? '',
      text: json['text'] as String? ?? '',
    );
  }
}

class OnlineArtistWiki {
  const OnlineArtistWiki({required this.briefDesc, required this.sections});

  final String briefDesc;
  final List<OnlineArtistWikiSection> sections;
}

class OnlineArtistSongPage {
  const OnlineArtistSongPage({
    required this.tracks,
    required this.total,
    required this.hasMore,
  });

  final List<rust.UiTrack> tracks;
  final int total;
  final bool hasMore;
}

rust.UiTrack onlineTrackFromJson(Map<String, dynamic> json) {
  final duration = _asInt(json['duration']);
  final source = json['source'] as String? ?? 'netease';
  final extra = json['extra'];
  return rust.UiTrack(
    id: json['id']?.toString() ?? '',
    title: json['name'] as String? ?? '',
    artist: json['artist'] as String? ?? '',
    album: json['album'] as String? ?? '',
    albumArtist: json['artist'] as String? ?? '',
    albumId: json['album_id']?.toString() ?? '',
    artistId: json['artist_id']?.toString() ?? '',
    duration: _durationLabel(duration),
    durationSeconds: BigInt.from(duration),
    path: '',
    source: source,
    sourceId: source,
    coverId: json['cover'] as String?,
    sourceExtraJson: extra is Map
        ? jsonEncode(Map<String, dynamic>.from(extra))
        : null,
    bitrate: _asInt(json['bitrate']),
  );
}

String _durationLabel(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}

class OnlineAlbumArtist {
  const OnlineAlbumArtist({
    required this.id,
    required this.name,
    required this.avatarUrl,
  });

  final String id;
  final String name;
  final String? avatarUrl;

  factory OnlineAlbumArtist.fromJson(Map<String, dynamic> json) {
    return OnlineAlbumArtist(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      avatarUrl: json['avatar'] as String?,
    );
  }
}

class OnlinePlaylistMeta {
  const OnlinePlaylistMeta({
    required this.id,
    required this.name,
    required this.coverUrl,
    required this.trackCount,
    required this.playCount,
    required this.creatorName,
    required this.creatorId,
    required this.creatorAvatarUrl,
    required this.description,
  });

  final String id;
  final String name;
  final String? coverUrl;
  final int trackCount;
  final int playCount;
  final String creatorName;
  final String creatorId;
  final String? creatorAvatarUrl;
  final String description;

  factory OnlinePlaylistMeta.fromJson(Map<String, dynamic> json) {
    return OnlinePlaylistMeta(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      coverUrl: json['cover'] as String?,
      trackCount: _asInt(json['track_count']),
      playCount: _asInt(json['play_count']),
      creatorName: json['creator'] as String? ?? '',
      creatorId: json['creator_id']?.toString() ?? '',
      creatorAvatarUrl: json['creator_avatar'] as String?,
      description: json['description'] as String? ?? '',
    );
  }
}

class OnlineAlbumMeta {
  const OnlineAlbumMeta({
    required this.id,
    required this.name,
    required this.coverUrl,
    required this.artist,
    required this.artists,
    required this.artistId,
    required this.artistAvatarUrl,
    required this.publishTime,
    required this.description,
    required this.company,
  });

  final String id;
  final String name;
  final String? coverUrl;
  final String artist;
  final List<OnlineAlbumArtist> artists;
  final String artistId;
  final String? artistAvatarUrl;
  final int publishTime;
  final String description;
  final String company;

  factory OnlineAlbumMeta.fromJson(Map<String, dynamic> json) {
    final rawArtists = json['artists'];
    var artists = rawArtists is List
        ? rawArtists
              .whereType<Map>()
              .map(
                (value) => OnlineAlbumArtist.fromJson(
                  Map<String, dynamic>.from(value),
                ),
              )
              .where((item) => item.name.trim().isNotEmpty)
              .toList(growable: false)
        : const <OnlineAlbumArtist>[];
    if (artists.isEmpty) {
      final name = json['artist'] as String? ?? '';
      if (name.trim().isNotEmpty) {
        artists = <OnlineAlbumArtist>[
          OnlineAlbumArtist(
            id: json['artist_id']?.toString() ?? '',
            name: name,
            avatarUrl: json['artist_avatar'] as String?,
          ),
        ];
      }
    }
    return OnlineAlbumMeta(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      coverUrl: json['cover'] as String?,
      artist: json['artist'] as String? ?? '',
      artists: artists,
      artistId: json['artist_id']?.toString() ?? '',
      artistAvatarUrl: json['artist_avatar'] as String?,
      publishTime: _asInt(json['publish_time']),
      description: json['description'] as String? ?? '',
      company: json['company'] as String? ?? '',
    );
  }
}

final onlineUserProfileProvider = FutureProvider<OnlineUserProfile>((
  ref,
) async {
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) {
    throw StateError('当前模式 sidecar 未启动');
  }
  final token = await ref.watch(onlineTokenProvider.future);
  if (token == null || token.isEmpty) {
    throw StateError('请先登录在线账号');
  }
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse('$baseUrl/api/v1/user/profile'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['data'] is! Map) {
      throw StateError('用户信息返回格式异常');
    }
    return OnlineUserProfile.fromJson(
      Map<String, dynamic>.from(decoded['data'] as Map),
    );
  } finally {
    client.close(force: true);
  }
});

final onlineListenTotalProvider = FutureProvider<int>((ref) async {
  final data = await _onlineGetData(ref, '/api/v1/user/listen/total');
  return _asInt(data['total_duration']);
});

final onlineListenYearProvider = FutureProvider<OnlineListenYearReport>((
  ref,
) async {
  final data = await _onlineGetData(ref, '/api/v1/user/listen/year');
  final years = data['years'];
  return OnlineListenYearReport(
    displayYear: _asInt(data['display_year']),
    years: years is List
        ? years
              .whereType<Map>()
              .map(
                (value) => OnlineListenYearItem.fromJson(
                  Map<String, dynamic>.from(value),
                ),
              )
              .toList(growable: false)
        : const <OnlineListenYearItem>[],
  );
});

class OnlineStyleTag {
  const OnlineStyleTag({required this.id, required this.name});

  final String id;
  final String name;

  factory OnlineStyleTag.fromJson(Map<String, dynamic> json) {
    return OnlineStyleTag(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
    );
  }
}

class OnlineAlbumNewPage {
  const OnlineAlbumNewPage({required this.albums, required this.total});

  final List<rust_online.UiOnlineAlbum> albums;
  final int total;

  bool get hasMore => albums.isNotEmpty && albums.length < total;
}

typedef OnlineAlbumNewKey = ({String area, int limit, int offset});

class OnlineSheetPage {
  const OnlineSheetPage({required this.page, required this.url});

  final int page;
  final String url;
}

final onlineStyleListProvider = FutureProvider<List<OnlineStyleTag>>((
  ref,
) async {
  final data = await _onlineGetData(ref, '/api/v1/style/list');
  final tags = data['tags'];
  if (tags is! List) return const <OnlineStyleTag>[];
  return tags
      .whereType<Map>()
      .map((item) => OnlineStyleTag.fromJson(Map<String, dynamic>.from(item)))
      .where((tag) => tag.name.trim().isNotEmpty)
      .toList(growable: false);
});

final onlineStyleDetailProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, tagId) async {
      return _onlineGetData(ref, '/api/v1/style/detail', {'tagId': tagId});
    });

typedef OnlineStyleSongsKey = ({String tagId, int cursor, int size});

final onlineStyleSongsProvider =
    FutureProvider.family<List<rust.UiTrack>, OnlineStyleSongsKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/style/songs', {
        'tagId': key.tagId,
        'cursor': '${key.cursor}',
        'size': '${key.size}',
        'sort': '0',
      });
      final songs = data['songs'];
      return songs is List
          ? songs
                .whereType<Map>()
                .map(
                  (item) =>
                      onlineTrackFromJson(Map<String, dynamic>.from(item)),
                )
                .toList(growable: false)
          : const <rust.UiTrack>[];
    });

final onlineSheetListProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, songId) async {
      return _onlineGetData(ref, '/api/v1/sheet/list', {'id': songId});
    });

final onlineSheetPreviewProvider =
    FutureProvider.family<List<OnlineSheetPage>, String>((ref, sheetId) async {
      final data = await _onlineGetData(ref, '/api/v1/sheet/preview', {
        'id': sheetId,
      });
      final pages = data['pages'];
      return pages is List
          ? pages
                .whereType<Map>()
                .map(
                  (item) => OnlineSheetPage(
                    page: _asInt(item['page']),
                    url: item['url'] as String? ?? '',
                  ),
                )
                .toList(growable: false)
          : const <OnlineSheetPage>[];
    });

final onlineSongWikiProvider = FutureProvider.family<OnlineSongWiki, String>((
  ref,
  songId,
) async {
  final data = await _onlineGetData(ref, '/api/v1/song/wiki/info', {
    'id': songId,
    'v': '3',
  });
  return OnlineSongWiki.fromJson(data);
});

final onlineAnnualReportProvider =
    FutureProvider.family<Map<String, dynamic>, int>((ref, year) async {
      final data = await _onlineGetData(ref, '/api/v1/user/annual/report', {
        'year': '$year',
      });
      final report = data['report'];
      return report is Map
          ? Map<String, dynamic>.from(report)
          : const <String, dynamic>{};
    });

final onlineListenTodaySongsProvider =
    FutureProvider<List<OnlineListenTodaySong>>((ref) async {
      final data = await _onlineGetData(ref, '/api/v1/user/listen/today/songs');
      final songs = data['songs'];
      return songs is List
          ? songs
                .whereType<Map>()
                .map(
                  (value) => OnlineListenTodaySong.fromJson(
                    Map<String, dynamic>.from(value),
                  ),
                )
                .toList(growable: false)
          : const <OnlineListenTodaySong>[];
    });

final onlineUserLevelProvider = FutureProvider<OnlineUserLevel>((ref) async {
  final data = await _onlineGetData(ref, '/api/v1/user/level');
  return OnlineUserLevel.fromJson(data);
});

final onlineMusicGeneProvider = FutureProvider<OnlineMusicGene>((ref) async {
  final data = await _onlineGetData(ref, '/api/v1/user/music-gene');
  return OnlineMusicGene.fromJson(data);
});

Future<Map<String, dynamic>> _onlineGetData(
  Ref ref,
  String path, [
  Map<String, String> query = const <String, String>{},
]) async {
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) {
    throw StateError('当前模式 sidecar 未启动');
  }
  final token = await ref.watch(onlineTokenProvider.future);
  if (token == null || token.isEmpty) {
    throw StateError('请先登录在线账号');
  }
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse(
        '$baseUrl$path',
      ).replace(queryParameters: query.isEmpty ? null : query),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['data'] is! Map) {
      throw StateError('接口返回格式异常');
    }
    return Map<String, dynamic>.from(decoded['data'] as Map);
  } finally {
    client.close(force: true);
  }
}

/// Adds/removes one track from a NetEase playlist through the host sidecar.
///
/// This intentionally stays on the existing host API instead of adding another
/// FRB surface for a single mutation.
Future<void> _onlinePostFollowMutation(
  Ref ref,
  String path,
  Map<String, String> query, {
  String failureLabel = '关注操作失败',
}) async {
  final baseUrl = ref.read(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) {
    throw StateError('当前模式 sidecar 未启动');
  }
  final token = await ref.read(onlineTokenProvider.future);
  if (token == null || token.isEmpty) {
    throw StateError('请先登录在线账号');
  }
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('$baseUrl$path').replace(queryParameters: query),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['code'] != 200) {
      throw StateError(decoded is Map ? '${decoded['msg']}' : failureLabel);
    }
  } finally {
    client.close(force: true);
  }
}

Future<void> onlineSetArtistFollow(
  Ref ref, {
  required String artistId,
  required bool followed,
}) async {
  await _onlinePostFollowMutation(ref, '/api/v1/artist/follow', {
    'id': artistId,
    'followed': followed.toString(),
  });
  ref.invalidate(onlineFollowedArtistsPageProvider);
  ref.invalidate(onlineArtistFollowInfoProvider);
}

Future<void> onlineSetUserFollow(
  Ref ref, {
  required String userId,
  required bool followed,
}) async {
  await _onlinePostFollowMutation(ref, '/api/v1/user/follow', {
    'id': userId,
    'followed': followed.toString(),
  });
  ref.invalidate(onlineFollowedUsersPageProvider);
  ref.invalidate(onlineUserDetailProvider(userId));
}

Future<void> onlineSharePrivateResource(
  Ref ref, {
  required String userId,
  required String type,
  required String id,
  String message = '',
}) async {
  await _onlinePostFollowMutation(ref, '/api/v1/msg/private/share', {
    'user_id': userId,
    'type': type,
    'id': id,
    'msg': message,
  });
  ref.invalidate(onlinePrivateHistoryProvider(userId));
}

Future<void> onlineSendPrivateMessage(
  Ref ref, {
  required String userId,
  required String message,
}) async {
  await _onlinePostFollowMutation(ref, '/api/v1/msg/private/send', {
    'uid': userId,
    'msg': message,
  });
  ref.invalidate(onlinePrivateHistoryProvider(userId));
}

Future<void> onlineSetPlaylistTrack(
  Ref ref, {
  required String source,
  required String playlistId,
  required String trackId,
  required bool add,
}) async {
  final baseUrl = ref.read(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) {
    throw StateError('当前模式 sidecar 未启动');
  }
  final token = await ref.read(onlineTokenProvider.future);
  if (token == null || token.isEmpty) {
    throw StateError('请先登录在线账号');
  }
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('$baseUrl/api/v1/playlist/tracks').replace(
        queryParameters: <String, String>{
          'source': source,
          'playlist_id': playlistId,
          'track_id': trackId,
          'add': add.toString(),
        },
      ),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['code'] != 200) {
      throw StateError(decoded is Map ? '${decoded['msg']}' : '歌单操作失败');
    }
    await onlineClearCache(ref);
    ref.invalidate(onlinePlaylistTracksPageProvider);
    ref.invalidate(onlinePlaylistMetaProvider);
  } finally {
    client.close(force: true);
  }
}

Future<String> onlineCreatePlaylist(
  Ref ref, {
  required String source,
  required String name,
  required List<String> trackIds,
}) async {
  final baseUrl = ref.read(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) {
    throw StateError('当前模式 sidecar 未启动');
  }
  final token = await ref.read(onlineTokenProvider.future);
  if (token == null || token.isEmpty) {
    throw StateError('请先登录在线账号');
  }
  final client = HttpClient();
  try {
    final query = <String, String>{'source': source, 'name': name};
    if (trackIds.isNotEmpty) query['track_ids'] = trackIds.join(',');
    final request = await client.postUrl(
      Uri.parse(
        '$baseUrl/api/v1/playlist/create',
      ).replace(queryParameters: query),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map || decoded['code'] != 200) {
      throw StateError(decoded is Map ? '${decoded['msg']}' : '创建歌单失败');
    }
    final data = decoded['data'];
    final id = data is Map ? data['id']?.toString() ?? '' : '';
    if (id.isEmpty) throw StateError('创建歌单未返回歌单 ID');
    return id;
  } finally {
    client.close(force: true);
  }
}

Future<void> onlineRenameNeteasePlaylist(
  Ref ref, {
  required String playlistId,
  required String name,
}) async {
  await _onlinePostFollowMutation(
    ref,
    '/api/v1/playlist/update',
    <String, String>{'id': playlistId, 'name': name},
    failureLabel: '修改歌单失败',
  );
  await onlineClearCache(ref);
  ref.invalidate(onlineCreatedPlaylistsPageProvider);
  ref.invalidate(onlinePlaylistMetaProvider);
}

Future<void> onlineUpdateNeteasePlaylist(
  Ref ref, {
  required String playlistId,
  required String name,
  required String description,
}) async {
  await _onlinePostFollowMutation(
    ref,
    '/api/v1/playlist/update',
    <String, String>{'id': playlistId, 'name': name, 'desc': description},
    failureLabel: '修改歌单失败',
  );
  await onlineClearCache(ref);
  ref.invalidate(onlineCreatedPlaylistsPageProvider);
  ref.invalidate(onlinePlaylistMetaProvider);
}

Future<void> onlineDeleteNeteasePlaylist(
  Ref ref, {
  required String playlistId,
}) async {
  await _onlinePostFollowMutation(
    ref,
    '/api/v1/playlist/delete',
    <String, String>{'id': playlistId},
    failureLabel: '删除歌单失败',
  );
  await onlineClearCache(ref);
  ref.invalidate(onlineCreatedPlaylistsPageProvider);
  ref.invalidate(onlineCollectedPlaylistsPageProvider);
  ref.invalidate(onlinePlaylistTracksPageProvider);
}

rust_online.UiOnlinePlaylist _playlistFromJson(Map<String, dynamic> json) {
  return rust_online.UiOnlinePlaylist(
    source: json['source'] as String? ?? 'netease',
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    coverUrl: json['cover'] as String?,
    trackCount: _asInt(json['track_count']),
    playCount: BigInt.from(_asInt(json['play_count'])),
    creator: json['creator'] as String?,
    description: json['description'] as String?,
    link: json['link'] as String?,
  );
}

rust_online.UiOnlineAlbum _albumFromJson(Map<String, dynamic> json) {
  return rust_online.UiOnlineAlbum(
    source: json['source'] as String? ?? 'netease',
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    coverUrl: json['cover'] as String?,
    trackCount: _asInt(json['track_count']),
    artist: json['creator'] as String?,
  );
}

List<rust_online.UiOnlinePlaylist> _playlistsFromData(
  Map<String, dynamic> data,
) {
  final playlists = data['playlists'];
  if (playlists is! List) return const <rust_online.UiOnlinePlaylist>[];
  return playlists
      .whereType<Map>()
      .map((value) => _playlistFromJson(Map<String, dynamic>.from(value)))
      .toList(growable: false);
}

typedef OnlinePageKey = ({int page, int limit});

final onlineCreatedPlaylistsPageProvider =
    FutureProvider.family<List<rust_online.UiOnlinePlaylist>, OnlinePageKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/playlist/user', {
        'kind': 'created',
        'page': '${key.page}',
        'limit': '${key.limit}',
      });
      return _playlistsFromData(data);
    });

final onlineCollectedPlaylistsPageProvider =
    FutureProvider.family<List<rust_online.UiOnlinePlaylist>, OnlinePageKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/playlist/user', {
        'kind': 'collected',
        'page': '${key.page}',
        'limit': '${key.limit}',
      });
      return _playlistsFromData(data);
    });

final onlineArtistDetailProvider =
    FutureProvider.family<OnlineArtistDetail, String>((ref, id) async {
      final data = await _onlineGetData(ref, '/api/v1/artist/detail', {
        'id': id,
      });
      final artist = data['artist'];
      final merged = artist is Map
          ? Map<String, dynamic>.from(artist)
          : <String, dynamic>{};
      merged['identify_desc'] = data['identify_desc'];
      merged['secondary_identities'] = data['secondary_identities'];
      return OnlineArtistDetail.fromJson(merged);
    });

final onlineUserFollowersPageProvider =
    FutureProvider.family<OnlineFollowUserPage, OnlineUserFollowKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/user/followers', {
        'uid': key.uid,
        'limit': '${key.limit}',
        'offset': '${(key.page - 1) * key.limit}',
      });
      final users = data['users'];
      return OnlineFollowUserPage(
        users: users is List
            ? users
                  .whereType<Map>()
                  .map(
                    (value) => OnlineFollowUser.fromJson(
                      Map<String, dynamic>.from(value),
                    ),
                  )
                  .toList(growable: false)
            : const <OnlineFollowUser>[],
        hasMore: data['has_more'] as bool? ?? false,
      );
    });

final onlineArtistFollowInfoProvider =
    FutureProvider.family<OnlineArtistFollowInfo, String>((ref, id) async {
      final data = await _onlineGetData(ref, '/api/v1/artist/follow/count', {
        'id': id,
      });
      return OnlineArtistFollowInfo.fromJson(data);
    });

final onlineArtistTopSongsProvider =
    FutureProvider.family<List<rust.UiTrack>, String>((ref, id) async {
      final data = await _onlineGetData(ref, '/api/v1/artist/top/songs', {
        'id': id,
      });
      final tracks = data['tracks'];
      return tracks is List
          ? tracks
                .whereType<Map>()
                .map(
                  (value) =>
                      onlineTrackFromJson(Map<String, dynamic>.from(value)),
                )
                .toList(growable: false)
          : const <rust.UiTrack>[];
    });

typedef OnlineArtistSongsKey = ({String id, int page, int limit, String order});

final onlineArtistSongsPageProvider =
    FutureProvider.family<OnlineArtistSongPage, OnlineArtistSongsKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/artist/songs', {
        'id': key.id,
        'limit': '${key.limit}',
        'offset': '${(key.page - 1) * key.limit}',
        'order': key.order,
      });
      final tracks = data['tracks'];
      return OnlineArtistSongPage(
        tracks: tracks is List
            ? tracks
                  .whereType<Map>()
                  .map(
                    (value) =>
                        onlineTrackFromJson(Map<String, dynamic>.from(value)),
                  )
                  .toList(growable: false)
            : const <rust.UiTrack>[],
        total: _asInt(data['total']),
        hasMore: data['has_more'] as bool? ?? false,
      );
    });

typedef OnlineArtistAlbumsKey = ({String id, int page, int limit});

final onlineArtistAlbumsPageProvider =
    FutureProvider.family<OnlineArtistAlbumPage, OnlineArtistAlbumsKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/artist/albums', {
        'id': key.id,
        'limit': '${key.limit}',
        'offset': '${(key.page - 1) * key.limit}',
      });
      final albums = data['albums'];
      return OnlineArtistAlbumPage(
        albums: albums is List
            ? albums
                  .whereType<Map>()
                  .map(
                    (value) => OnlineArtistAlbum.fromJson(
                      Map<String, dynamic>.from(value),
                    ),
                  )
                  .toList(growable: false)
            : const <OnlineArtistAlbum>[],
        hasMore: data['has_more'] as bool? ?? false,
      );
    });

final onlineArtistWikiProvider =
    FutureProvider.family<OnlineArtistWiki, String>((ref, id) async {
      final data = await _onlineGetData(ref, '/api/v1/artist/desc', {'id': id});
      final sections = data['introduction'];
      return OnlineArtistWiki(
        briefDesc: data['brief_desc'] as String? ?? '',
        sections: sections is List
            ? sections
                  .whereType<Map>()
                  .map(
                    (value) => OnlineArtistWikiSection.fromJson(
                      Map<String, dynamic>.from(value),
                    ),
                  )
                  .toList(growable: false)
            : const <OnlineArtistWikiSection>[],
      );
    });

final onlineArtistSimilarProvider =
    FutureProvider.family<List<OnlineArtist>, String>((ref, id) async {
      final data = await _onlineGetData(ref, '/api/v1/artist/similar', {
        'id': id,
      });
      final artists = data['artists'];
      return artists is List
          ? artists
                .whereType<Map>()
                .map(
                  (value) =>
                      OnlineArtist.fromJson(Map<String, dynamic>.from(value)),
                )
                .toList(growable: false)
          : const <OnlineArtist>[];
    });

final onlineUserDetailProvider =
    FutureProvider.family<OnlineUserDetail, String>((ref, uid) async {
      final data = await _onlineGetData(ref, '/api/v1/user/detail', {
        'uid': uid,
      });
      final user = data['user'];
      return OnlineUserDetail.fromJson(
        user is Map ? Map<String, dynamic>.from(user) : const {},
      );
    });

final onlineUserArtistProvider = FutureProvider.family<OnlineArtist?, String>((
  ref,
  uid,
) async {
  final data = await _onlineGetData(ref, '/api/v1/user/artist', {'uid': uid});
  final artist = data['artist'];
  return artist is Map
      ? OnlineArtist.fromJson(Map<String, dynamic>.from(artist))
      : null;
});

typedef OnlineProfilePlaylistsKey = ({String uid, int page, int limit});

final onlineUserPlaylistsPageProvider =
    FutureProvider.family<OnlineUserPlaylistPage, OnlineProfilePlaylistsKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/user/playlists', {
        'uid': key.uid,
        'limit': '${key.limit}',
        'offset': '${(key.page - 1) * key.limit}',
      });
      final playlists = data['playlists'];
      return OnlineUserPlaylistPage(
        playlists: playlists is List
            ? playlists
                  .whereType<Map>()
                  .map(
                    (value) => OnlineUserPlaylistEntry.fromJson(
                      Map<String, dynamic>.from(value),
                    ),
                  )
                  .toList(growable: false)
            : const <OnlineUserPlaylistEntry>[],
        hasMore: data['has_more'] as bool? ?? false,
      );
    });

final onlinePrivateHistoryProvider =
    FutureProvider.family<List<OnlinePrivateMessage>, String>((ref, uid) async {
      final data = await _onlineGetData(ref, '/api/v1/msg/private/history', {
        'uid': uid,
        'limit': '50',
      });
      final messages = data['messages'];
      return messages is List
          ? messages
                .whereType<Map>()
                .map(
                  (value) => OnlinePrivateMessage.fromJson(
                    Map<String, dynamic>.from(value),
                  ),
                )
                .toList(growable: false)
          : const <OnlinePrivateMessage>[];
    });

final onlineFollowedArtistsPageProvider =
    FutureProvider.family<OnlineArtistPage, OnlinePageKey>((ref, key) async {
      final data = await _onlineGetData(ref, '/api/v1/artist/sublist', {
        'limit': '${key.limit}',
        'offset': '${(key.page - 1) * key.limit}',
      });
      final artists = data['artists'];
      return OnlineArtistPage(
        artists: artists is List
            ? artists
                  .whereType<Map>()
                  .map(
                    (value) =>
                        OnlineArtist.fromJson(Map<String, dynamic>.from(value)),
                  )
                  .toList(growable: false)
            : const <OnlineArtist>[],
        hasMore: data['has_more'] as bool? ?? false,
        total: _asInt(data['total']),
      );
    });

typedef OnlineUserFollowKey = ({String uid, int page, int limit});

final onlineFollowedUsersPageProvider =
    FutureProvider.family<OnlineFollowUserPage, OnlineUserFollowKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/user/follows', {
        'uid': key.uid,
        'limit': '${key.limit}',
        'offset': '${(key.page - 1) * key.limit}',
      });
      final users = data['users'];
      return OnlineFollowUserPage(
        users: users is List
            ? users
                  .whereType<Map>()
                  .map(
                    (value) => OnlineFollowUser.fromJson(
                      Map<String, dynamic>.from(value),
                    ),
                  )
                  .toList(growable: false)
            : const <OnlineFollowUser>[],
        hasMore: data['has_more'] as bool? ?? false,
        total: data['total'] == null ? null : _asInt(data['total']),
      );
    });

final onlineLikedPlaylistProvider =
    FutureProvider<rust_online.UiOnlinePlaylist?>((ref) async {
      final data = await _onlineGetData(ref, '/api/v1/playlist/user', const {
        'kind': 'liked',
        'page': '1',
        'limit': '1',
      });
      final playlists = _playlistsFromData(data);
      return playlists.isEmpty ? null : playlists.first;
    });

final onlineCollectedAlbumsPageProvider =
    FutureProvider.family<List<rust_online.UiOnlineAlbum>, OnlinePageKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/album/sublist', {
        'page': '${key.page}',
        'limit': '${key.limit}',
      });
      final albums = data['albums'];
      if (albums is! List) return const <rust_online.UiOnlineAlbum>[];
      return albums
          .whereType<Map>()
          .map((value) => _albumFromJson(Map<String, dynamic>.from(value)))
          .toList(growable: false);
    });

final onlinePlaylistMetaProvider =
    FutureProvider.family<OnlinePlaylistMeta, String>((ref, id) async {
      final data = await _onlineGetData(ref, '/api/v1/playlist/meta', {
        'id': id,
      });
      return OnlinePlaylistMeta.fromJson(data);
    });

final onlineAlbumMetaProvider = FutureProvider.family<OnlineAlbumMeta, String>((
  ref,
  id,
) async {
  final data = await _onlineGetData(ref, '/api/v1/album/meta', {'id': id});
  return OnlineAlbumMeta.fromJson(data);
});

typedef OnlineSearchKey = ({
  String source,
  String query,
  int limit,
  int offset,
});

typedef OnlineListKey = ({String source, String id});

typedef OnlineUserPlaylistKey = ({String source, int page, int limit});

typedef OnlineHotSongsKey = ({String source, int limit});

typedef OnlineHomeFeedKey = ({String source});

final onlineHomeFeedProvider =
    FutureProvider.family<rust_online.UiOnlineHomeFeed, OnlineHomeFeedKey>((
      ref,
      key,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('当前模式 sidecar 未启动');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineHomeFeed(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        refresh: false,
      );
    });

final onlineHomeRecommendedPlaylistsProvider =
    FutureProvider.family<List<rust_online.UiOnlineHomeItem>, String>((
      ref,
      source,
    ) async {
      final feed = await ref.watch(
        onlineHomeFeedProvider((source: source)).future,
      );
      List<rust_online.UiOnlineHomeItem> best =
          const <rust_online.UiOnlineHomeItem>[];
      for (final block in feed.blocks) {
        final isPlaylistBlock =
            block.code == 'HOMEPAGE_BLOCK_PLAYLIST_RCMD' ||
            block.title.contains('推荐歌单') ||
            block.code.startsWith('qq_home_');
        if (!isPlaylistBlock) continue;
        final items = block.items
            .where((item) => item.kind != 'song')
            .toList(growable: false);
        if (items.length > best.length) best = items;
      }
      return best;
    });

final onlinePlatformStatusesProvider =
    FutureProvider<List<rust_online.UiOnlinePlatformStatus>>((ref) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlinePlatformStatuses(baseUrl: baseUrl, token: token);
    });

bool onlineHasCookie(
  List<rust_online.UiOnlinePlatformStatus> statuses,
  String source,
) {
  return statuses.any((status) => status.source == source && status.hasCookie);
}

final onlineStatusProvider = FutureProvider<rust_online.UiOnlineStatus>((
  ref,
) async {
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) {
    throw StateError('请先在设置中配置在线音源服务');
  }
  final token = await ref.watch(onlineTokenProvider.future);
  return rust_online.onlineHealth(baseUrl: baseUrl, token: token);
});

final onlineSongSearchProvider = FutureProvider.autoDispose
    .family<List<rust.UiTrack>, OnlineSearchKey>((ref, key) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineSearchSongs(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        query: key.query,
        limit: key.limit,
        offset: key.offset,
      );
    });

final onlinePlaylistSearchProvider = FutureProvider.autoDispose
    .family<List<rust_online.UiOnlinePlaylist>, OnlineSearchKey>((
      ref,
      key,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineSearchPlaylists(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        query: key.query,
        limit: key.limit,
        offset: key.offset,
      );
    });

final onlineAlbumSearchProvider = FutureProvider.autoDispose
    .family<List<rust_online.UiOnlineAlbum>, OnlineSearchKey>((ref, key) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineSearchAlbums(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        query: key.query,
        limit: key.limit,
        offset: key.offset,
      );
    });

final onlineArtistSearchProvider = FutureProvider.autoDispose
    .family<List<OnlineArtist>, OnlineSearchKey>((ref, key) async {
      final data = await _onlineGetData(ref, '/api/v1/music/search', {
        'q': key.query,
        'type': 'artist',
        'limit': '${key.limit}',
        'offset': '${key.offset}',
      });
      final artists = data['artists'];
      return artists is List
          ? artists
                .whereType<Map>()
                .map(
                  (value) =>
                      OnlineArtist.fromJson(Map<String, dynamic>.from(value)),
                )
                .toList(growable: false)
          : const <OnlineArtist>[];
    });

final onlineUserSearchProvider = FutureProvider.autoDispose
    .family<List<OnlineFollowUser>, OnlineSearchKey>((ref, key) async {
      final data = await _onlineGetData(ref, '/api/v1/music/search', {
        'q': key.query,
        'type': 'user',
        'limit': '${key.limit}',
        'offset': '${key.offset}',
      });
      final users = data['users'];
      return users is List
          ? users
                .whereType<Map>()
                .map(
                  (value) => OnlineFollowUser.fromJson(
                    Map<String, dynamic>.from(value),
                  ),
                )
                .toList(growable: false)
          : const <OnlineFollowUser>[];
    });

typedef OnlineTrackPageKey = ({
  String source,
  String id,
  int limit,
  int offset,
});

final onlinePlaylistTracksPageProvider =
    FutureProvider.family<List<rust.UiTrack>, OnlineTrackPageKey>((
      ref,
      key,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlinePlaylistTracks(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        playlistId: key.id,
        limit: key.limit,
        offset: key.offset,
      );
    });

final onlineAlbumTracksPageProvider =
    FutureProvider.family<List<rust.UiTrack>, OnlineTrackPageKey>((
      ref,
      key,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineAlbumTracks(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        albumId: key.id,
        limit: key.limit,
        offset: key.offset,
      );
    });

final onlineUserPlaylistsProvider =
    FutureProvider.family<
      List<rust_online.UiOnlinePlaylist>,
      OnlineUserPlaylistKey
    >((ref, key) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineUserPlaylists(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        page: key.page,
        limit: key.limit,
      );
    });

final onlineDailySongsProvider = FutureProvider<List<rust.UiTrack>>((
  ref,
) async {
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) {
    throw StateError('当前模式 sidecar 未启动');
  }
  final token = await ref.watch(onlineTokenProvider.future);
  final source = ref.watch(appModeProvider).hostId ?? 'netease';
  return rust_online.onlineDailySongs(
    baseUrl: baseUrl,
    token: token,
    source: source,
    refresh: false,
  );
});

final onlineNeteaseRecentSongsProvider =
    FutureProvider.autoDispose<List<rust.UiTrack>>((ref) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('在线音源 sidecar 未启动');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineRecentSongs(
        baseUrl: baseUrl,
        token: token,
        source: 'netease',
        limit: 100,
      );
    });

final onlineNeteaseRecentPlaylistsProvider =
    FutureProvider.autoDispose<List<rust_online.UiOnlinePlaylist>>((ref) async {
      final data = await _onlineGetData(ref, '/api/v1/user/recent/playlists', {
        'limit': '50',
      });
      final items = data['playlists'];
      if (items is! List) return const <rust_online.UiOnlinePlaylist>[];
      return items
          .whereType<Map>()
          .map((Map item) {
            final map = Map<String, dynamic>.from(item);
            return rust_online.UiOnlinePlaylist(
              source: 'netease',
              id: map['id']?.toString() ?? '',
              name: map['name'] as String? ?? '',
              coverUrl: map['cover'] as String?,
              trackCount: _asInt(map['track_count']),
              playCount: BigInt.from(_asInt(map['play_count'])),
              creator: map['creator'] as String?,
              description: map['description'] as String?,
              link: map['link'] as String?,
            );
          })
          .toList(growable: false);
    });

rust_online.UiOnlineAlbum _onlineAlbumFromJson(Map<String, dynamic> map) {
  return rust_online.UiOnlineAlbum(
    source: map['source'] as String? ?? 'netease',
    id: map['id']?.toString() ?? '',
    name: map['name'] as String? ?? '',
    coverUrl: map['cover'] as String?,
    trackCount: _asInt(map['track_count']),
    artist: map['creator'] as String?,
  );
}

final onlineNeteaseRecentAlbumsProvider =
    FutureProvider.autoDispose<List<rust_online.UiOnlineAlbum>>((ref) async {
      final data = await _onlineGetData(ref, '/api/v1/user/recent/albums', {
        'limit': '50',
      });
      final items = data['albums'];
      if (items is! List) return const <rust_online.UiOnlineAlbum>[];
      return items
          .whereType<Map>()
          .map((item) => _onlineAlbumFromJson(Map<String, dynamic>.from(item)))
          .toList(growable: false);
    });

final onlineNeteaseRecentArtistsProvider =
    FutureProvider.autoDispose<List<OnlineArtist>>((ref) async {
      final data = await _onlineGetData(ref, '/api/v1/user/recent/artists', {
        'limit': '100',
      });
      final items = data['artists'];
      if (items is! List) return const <OnlineArtist>[];
      return items
          .whereType<Map>()
          .map((item) => OnlineArtist.fromJson(Map<String, dynamic>.from(item)))
          .where((artist) => artist.name.trim().isNotEmpty)
          .toList(growable: false);
    });

final onlineAlbumNewestProvider =
    FutureProvider<List<rust_online.UiOnlineAlbum>>((ref) async {
      final data = await _onlineGetData(ref, '/api/v1/album/newest');
      final items = data['albums'];
      if (items is! List) return const <rust_online.UiOnlineAlbum>[];
      return items
          .whereType<Map>()
          .map((item) => _onlineAlbumFromJson(Map<String, dynamic>.from(item)))
          .toList(growable: false);
    });

final onlineAlbumNewProvider =
    FutureProvider.family<OnlineAlbumNewPage, OnlineAlbumNewKey>((
      ref,
      key,
    ) async {
      final data = await _onlineGetData(ref, '/api/v1/album/new', {
        'area': key.area,
        'limit': '${key.limit}',
        'offset': '${key.offset}',
      });
      final items = data['albums'];
      final albums = items is List
          ? items
                .whereType<Map>()
                .map(
                  (item) =>
                      _onlineAlbumFromJson(Map<String, dynamic>.from(item)),
                )
                .toList(growable: false)
          : const <rust_online.UiOnlineAlbum>[];
      return OnlineAlbumNewPage(albums: albums, total: _asInt(data['total']));
    });

final onlineRadarPlaylistsProvider =
    FutureProvider<List<rust_online.UiOnlinePlaylist>>((ref) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('当前模式 sidecar 未启动');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineRadarPlaylists(
        baseUrl: baseUrl,
        token: token,
        source: 'netease',
        limit: 50,
      );
    });

final onlinePersonalFmPreviewProvider = FutureProvider<List<rust.UiTrack>>((
  ref,
) async {
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) {
    throw StateError('当前模式 sidecar 未启动');
  }
  final token = await ref.watch(onlineTokenProvider.future);
  final source = ref.watch(appModeProvider).hostId ?? 'netease';
  return rust_online.onlinePersonalFm(
    baseUrl: baseUrl,
    token: token,
    source: source,
    mode: null,
    submode: null,
    limit: 4,
  );
});

final onlineRecommendPlaylistsProvider =
    FutureProvider.family<List<rust_online.UiOnlinePlaylist>, String>((
      ref,
      source,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineRecommendPlaylists(
        baseUrl: baseUrl,
        token: token,
        source: source,
      );
    });

final onlineTopListsProvider =
    FutureProvider.family<List<rust_online.UiOnlineTopList>, String>((
      ref,
      source,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineTopLists(
        baseUrl: baseUrl,
        token: token,
        source: source,
      );
    });

final onlineTopListSongsProvider =
    FutureProvider.family<List<rust.UiTrack>, OnlineListKey>((ref, key) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineTopListSongs(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        topListId: key.id,
      );
    });

final onlineHotSongsProvider =
    FutureProvider.family<List<rust.UiTrack>, OnlineHotSongsKey>((
      ref,
      key,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineHotSongs(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        limit: key.limit,
      );
    });

final onlineLyricProvider =
    FutureProvider.family<rust_online.UiOnlineLyric, OnlineListKey>((
      ref,
      key,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('请先在设置中配置在线音源服务');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineLyric(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        trackId: key.id,
      );
    });

/// 从 `UiTrack` 中取出平台内 id；兼容旧快照与 `sourceExtraJson`。
String onlinePlatformId(rust.UiTrack track) {
  final extra = track.sourceExtraJson;
  if (extra != null && extra.isNotEmpty) {
    try {
      final decoded = jsonDecode(extra);
      if (decoded is Map) {
        for (final key in <String>['platformId', 'songId', 'songmid']) {
          final value = decoded[key];
          if (value is String && value.isNotEmpty) return value;
          if (value is num) return value.toInt().toString();
        }
      }
    } catch (_) {
      // 快照损坏，回退到 id。
    }
  }
  final prefix = '${track.source}:';
  if (track.id.startsWith(prefix)) {
    return track.id.substring(prefix.length);
  }
  return track.id;
}

String onlineSourceLabel(String source) {
  return switch (source) {
    'netease' => '网易云',
    'qq' => 'QQ 音乐',
    _ => source,
  };
}

/// 在线 source 到 LX 平台 key 的映射。
String? onlineLxPlatform(String source) {
  return switch (source) {
    'netease' => 'wy',
    'qq' => 'tx',
    _ => null,
  };
}
