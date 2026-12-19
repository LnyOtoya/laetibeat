import 'dart:convert';

import 'package:laetibeat/src/rust/api/lx.dart' as rust_lx;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;


/// Convert the app's generic track into the music info expected by LX.
///
/// LX tracks use:
/// - [rust.UiTrack.source] = "lx"
/// - [rust.UiTrack.sourceId] = LX platform key, e.g. "kw", "kg", "tx"
/// - [rust.UiTrack.id] = music id inside that platform
/// - [rust.UiTrack.coverId] = optional resolved picture URL
rust_lx.UiLxMusicInfo lxMusicInfoFromTrack(rust.UiTrack track) {
  return rust_lx.UiLxMusicInfo(
    source: track.sourceId,
    id: track.id,
    name: track.title,
    singer: <String>[if (track.artist.trim().isNotEmpty) track.artist],
    album: track.album,
    albumId: track.albumId,
    interval: track.durationSeconds.toInt(),
    img: track.coverId,
    extraJson: track.sourceExtraJson,
  );
}

String lxQualityForTrack(rust.UiTrack track) {
  final bitrate = track.bitrate ?? 0;
  if (bitrate >= 1000) return 'flac';
  if (bitrate >= 320) return '320k';
  return '128k';
}

/// 在线原生音质到洛雪后备质量阶梯的映射。
///
/// 以洛雪四档（`flac24bit / flac / 320k / 128k`）为基准，按请求档位从高到低
/// 逐档降级；网易云 / QQ 的 hires（以及当前映射到 hires 的 master）对应
/// 24bit FLAC。`auto` 与网易云 host 一致按 standard 处理。
List<String> lxOnlineFallbackQualities(String onlineQuality) {
  return switch (onlineQuality) {
    'standard' || 'auto' => const <String>['128k'],
    'high' => const <String>['320k', '128k'],
    'lossless' => const <String>['flac', '320k', '128k'],
    'hires' || 'master' => const <String>[
      'flac24bit',
      'flac',
      '320k',
      '128k',
    ],
    _ => const <String>['320k', '128k'],
  };
}

rust.UiTrack lxSearchTrackToUiTrack(rust_lx.UiLxSearchTrack track) {
  final artist = track.singer.join('、');
  final seconds = track.interval < 0 ? 0 : track.interval;
  final minutes = seconds ~/ 60;
  final remainder = seconds % 60;
  return rust.UiTrack(
    id: track.id,
    title: track.name,
    artist: artist,
    album: track.album,
    albumArtist: artist,
    albumId: track.albumId,
    artistId: '',
    duration: '$minutes:${remainder.toString().padLeft(2, '0')}',
    durationSeconds: BigInt.from(seconds),
    path: '',
    source: 'lx',
    sourceId: track.source,
    coverId: track.img,
    sourceExtraJson: track.extraJson.isEmpty ? null : track.extraJson,
  );
}

/// 曲目可用音质（`sourceExtraJson.types`），按音质从高到低排列。
///
/// 该列表由 Rust 侧解析（kw / kg / tx / wy / mg 各自的质量字段）后写入
/// `extra`，随队列快照持久化；老数据没有这个字段时返回空列表。
List<String> lxAvailableQualities(String? extraJson) {
  if (extraJson == null || extraJson.isEmpty) return const <String>[];
  try {
    final decoded = jsonDecode(extraJson);
    if (decoded is Map) {
      final types = decoded['types'];
      if (types is List) {
        return types.whereType<String>().toList(growable: false);
      }
    }
  } catch (_) {
    // 快照损坏或旧格式：交给播放端回退到默认质量阶梯。
  }
  return const <String>[];
}
