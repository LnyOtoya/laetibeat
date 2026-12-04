import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/lx.dart' as rust_lx;
import 'package:laetibeat/src/rust/api/metadata.dart' as rust_meta;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/src/rust/api/subsonic.dart' as rust_subsonic;
import 'package:saf/saf.dart';

import '../../core/services/saf_uri.dart';
import '../cache/cover_cache.dart';
import '../settings/online_settings.dart';
import 'cover_color.dart';
import 'lx_track.dart';
import 'player_provider.dart';

export 'cover_color.dart';

/// 主色取色所需的 Color 类型(dart:ui 命名空间)
typedef Color = ui.Color;

// ---------------------------------------------------------------------------
// 封面来源抽象 + 本地实现 + 封面主色取色
// ---------------------------------------------------------------------------
// 上层(播放面板/音乐库列表)只依赖 CoverProvider 这个拼口:
//   * 本地 -> 从音频文件元数据读内嵌封面(MP3 ID3 / FLAC / M4A),按曲目缓存
//   * 网络源(Navidrome) -> 以后实现同接口,按 getCoverArt URL 拉取即可
// 注意:media_kit 的 player.screenshot() 截的是视频输出帧,纯音频文件取不到内嵌
// 封面,且只能取"正在播放"的那首——故封面一律改从文件路径直接读。

/// 某曲目的封面字节(JPEG/PNG)。无封面返回 null。
abstract class CoverProvider {
  /// 获取曲目封面原始字节;实现方应按 track.id 缓存,避免重复读取。
  Future<Uint8List?> cover(rust.UiTrack track);
}

/// 衍生信息:封面字节 + 封面主色(用于派生播放页 ColorScheme)。
class PlaybackCover {
  /// 原始封面字节,用于 Image.memory 缩放显示
  final Uint8List bytes;

  /// 封面主色(采样量化出的主导色),作为本页取色的 seed
  final Color coverColor;

  /// 封面是否基本为黑白/低饱和内容。
  final bool isMonochrome;

  /// 封面平均色，用于亮度/极性判断。
  final Color averageColor;

  /// 封面平均亮度 0..1。
  final double? averageLuminance;

  const PlaybackCover(
    this.bytes,
    this.coverColor, {
    this.isMonochrome = false,
    Color? averageColor,
    this.averageLuminance,
  }) : averageColor = averageColor ?? coverColor;
}

/// 本地封面来源:从 track.path 的音频文件读内嵌封面,按曲目 id 做 LRU 缓存。
/// 封面解析在 Rust 侧完成(与扫描共用 lofty),网络源接入时新增实现即可。
class FileCoverProvider implements CoverProvider {
  FileCoverProvider();

  /// 封面缓存上限(字节)。原图通常几百 KB,限制总量避免整库浏览后内存膨胀。
  int _maxCacheBytes = 64 * 1024 * 1024;

  /// Dart Map 保持插入顺序:命中时删掉再插回末尾即为"最近使用",
  /// 超限时从头部淘汰最久未使用的条目。
  final Map<String, Uint8List> _cache = <String, Uint8List>{};
  int _cachedBytes = 0;

  static const int _maxConcurrentReads = 3;
  int _activeReads = 0;
  final List<Completer<void>> _readWaiters = <Completer<void>>[];

  Future<T> _withReadSlot<T>(Future<T> Function() action) async {
    if (_activeReads >= _maxConcurrentReads) {
      final waiter = Completer<void>();
      _readWaiters.add(waiter);
      await waiter.future;
    }
    _activeReads += 1;
    try {
      return await action();
    } finally {
      _activeReads -= 1;
      if (_readWaiters.isNotEmpty) {
        _readWaiters.removeAt(0).complete();
      }
    }
  }

  void setMaxBytes(int bytes) {
    _maxCacheBytes = bytes;
    _trim();
  }

  void _trim() {
    while (_cachedBytes > _maxCacheBytes && _cache.isNotEmpty) {
      final oldestKey = _cache.keys.first;
      final removed = _cache.remove(oldestKey);
      _cachedBytes -= removed?.length ?? 0;
    }
  }

  @override
  Future<Uint8List?> cover(rust.UiTrack track) async {
    final cached = _cache.remove(track.id);
    if (cached != null) {
      _cache[track.id] = cached; // 刷新为最近使用
      return cached;
    }
    if (track.path.isEmpty) return null; // 未来网络源:url 分支

    return _withReadSlot(() async {
      final bytes = await _readEmbeddedArtForTrack(track.path);
      if (bytes == null || bytes.isEmpty) return null;

      _cache[track.id] = bytes;
      _cachedBytes += bytes.length;
      _trim();
      return bytes;
    });
  }
}

/// SAF 曲目没有普通文件路径，需要先打开 fd 再交给 Rust。
Future<Uint8List?> _readEmbeddedArtForTrack(String path) async {
  if (!path.startsWith('content://')) {
    return _readEmbeddedArt(path);
  }
  if (!Platform.isAndroid) return null;

  try {
    final embedded = await Saf().withFileDescriptor(
      path,
      'r',
      (descriptor) => rust_meta.readCoverFd(fd: descriptor.fd),
    );
    if (embedded != null && embedded.isNotEmpty) return embedded;
    return await _readSafFolderCover(path);
  } catch (error) {
    debugPrint('读取 SAF 封面失败: $error');
    return null;
  }
}

const List<String> _folderCoverNames = <String>[
  'cover.jpg',
  'cover.jpeg',
  'cover.png',
  'folder.jpg',
  'folder.jpeg',
  'folder.png',
  'front.jpg',
  'front.png',
  'albumart.jpg',
  'albumart.png',
];

Future<Uint8List?> _readSafFolderCover(String trackUri) async {
  final parentUri = safParentDocumentUri(trackUri);
  if (parentUri == null) return null;

  try {
    final files = await Saf().list(parentUri);
    for (final candidate in _folderCoverNames) {
      for (final file in files) {
        if (file.isDir || file.name.toLowerCase() != candidate) continue;
        final bytes = await Saf().readFileBytes(file.uri);
        if (bytes.isNotEmpty) return bytes;
      }
    }
  } catch (error) {
    debugPrint('读取 SAF 文件夹封面失败: $error');
  }
  return null;
}

/// 从本地文件读内嵌封面字节。
/// 解析在 Rust 侧完成,FRB 调用在后台线程执行,不阻塞 UI。
Future<Uint8List?> _readEmbeddedArt(String path) =>
    rust_meta.readCover(path: path);

/// LX 音源封面:先让脚本解析 pic URL,再下载并缓存字节。
class LxCoverProvider {
  LxCoverProvider();

  int _maxCacheBytes = 32 * 1024 * 1024;
  final Map<String, Uint8List> _cache = <String, Uint8List>{};
  int _cachedBytes = 0;

  void setMaxBytes(int bytes) {
    _maxCacheBytes = bytes;
    _trim();
  }

  void _trim() {
    while (_cachedBytes > _maxCacheBytes && _cache.isNotEmpty) {
      final oldestKey = _cache.keys.first;
      final removed = _cache.remove(oldestKey);
      _cachedBytes -= removed?.length ?? 0;
    }
  }

  Future<Uint8List?> cover(rust.UiTrack track) async {
    if (track.sourceId.isEmpty) return null;
    String? url = track.coverId?.trim().isNotEmpty == true
        ? track.coverId
        : null;
    if (url == null) {
      try {
        url = await rust_lx.resolveLxPic(
          source: track.sourceId,
          music: lxMusicInfoFromTrack(track),
        );
      } catch (_) {
        return null;
      }
    }
    if (url == null || url.isEmpty) return null;
    return _download(track.sourceId, track.id, url);
  }

  Future<Uint8List?> _download(
    String sourceId,
    String cacheKey,
    String url,
  ) async {
    final cached = _cache.remove(url);
    if (cached != null) {
      _cache[url] = cached;
      return cached;
    }

    final disk = await lxCoverDiskCache.read(sourceId, cacheKey);
    if (disk != null && disk.isNotEmpty) {
      _cache[url] = disk;
      _cachedBytes += disk.length;
      _trim();
      return disk;
    }

    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      return null;
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final bytes = await response.fold<Uint8List>(
        Uint8List(0),
        (previous, chunk) => Uint8List.fromList(<int>[...previous, ...chunk]),
      );
      if (bytes.isEmpty) return null;
      await lxCoverDiskCache.write(sourceId, cacheKey, bytes);
      _cache[url] = bytes;
      _cachedBytes += bytes.length;
      _trim();
      return bytes;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}

/// 远端封面来源:按 (sourceId, coverId) 做 LRU 缓存。
class RemoteCoverProvider {
  RemoteCoverProvider();

  int _maxCacheBytes = 64 * 1024 * 1024;
  final Map<String, Uint8List> _cache = <String, Uint8List>{};
  int _cachedBytes = 0;

  void setMaxBytes(int bytes) {
    _maxCacheBytes = bytes;
    _trim();
  }

  void _trim() {
    while (_cachedBytes > _maxCacheBytes && _cache.isNotEmpty) {
      final oldestKey = _cache.keys.first;
      final removed = _cache.remove(oldestKey);
      _cachedBytes -= removed?.length ?? 0;
    }
  }

  Future<Uint8List?> cover(String sourceId, String coverId) async {
    final key = '$sourceId:$coverId';
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return cached;
    }

    // 内存未命中 -> 磁盘缓存 -> 网络
    final disk = await remoteCoverDiskCache.read(sourceId, coverId);
    if (disk != null && disk.isNotEmpty) {
      _putMemory(key, disk);
      return disk;
    }

    final bytes = await rust_subsonic.subsonicGetCoverArt(
      sourceId: sourceId,
      coverId: coverId,
      size: 600,
    );
    if (bytes.isEmpty) return null;

    await remoteCoverDiskCache.write(sourceId, coverId, bytes);
    _putMemory(key, bytes);
    return bytes;
  }

  void _putMemory(String key, Uint8List bytes) {
    _cache[key] = bytes;
    _cachedBytes += bytes.length;
    _trim();
  }
}

// ---------------------------------------------------------------------------
// Riverpod 接线
// ---------------------------------------------------------------------------

/// 全局封面来源(本地文件实现)。
final coverProvider = Provider<FileCoverProvider>((ref) {
  return FileCoverProvider();
});

final remoteCoverSourceProvider = Provider<RemoteCoverProvider>((ref) {
  return RemoteCoverProvider();
});

final lxCoverSourceProvider = Provider<LxCoverProvider>((ref) {
  return LxCoverProvider();
});

Future<Uint8List?> _onlineCoverBytes(Ref ref, String url) async {
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  final tokenFuture = ref.watch(onlineTokenProvider.future);
  if (baseUrl.isEmpty) return null;
  final token = await tokenFuture;
  if (token == null || token.isEmpty) return null;
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse(
        '$baseUrl/api/v1/image',
      ).replace(queryParameters: <String, String>{'url': url}),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      debugPrint('在线封面请求失败: HTTP ${response.statusCode}');
      return null;
    }
    return await consolidateHttpClientResponseBytes(response);
  } catch (error) {
    debugPrint('在线封面请求异常: $error');
    return null;
  } finally {
    client.close(force: true);
  }
}

/// 当前播放曲目的封面信息(字节 + 主色)。随当前曲目切换而刷新。
/// 只订阅 current,避免 position 每 tick 更新 state 时反复重跑。
/// 无封面 / 取色失败时返回 null,UI 回退占位图标并保留应用默认配色。
final playbackCoverProvider = FutureProvider<PlaybackCover?>((ref) async {
  final track = ref.watch(playerProvider.select((s) => s.current));
  if (track == null) return null;

  final Uint8List? bytes;
  final coverId = track.coverId;
  if (track.source == 'lx') {
    bytes = await ref.read(lxCoverSourceProvider).cover(track);
  } else if (track.source == 'opensubsonic' &&
      coverId != null &&
      coverId.isNotEmpty) {
    bytes = await ref
        .read(remoteCoverSourceProvider)
        .cover(track.sourceId, coverId);
  } else if (coverId != null &&
      (coverId.startsWith('http://') || coverId.startsWith('https://'))) {
    bytes = await _onlineCoverBytes(ref, coverId);
  } else {
    bytes = await ref.read(coverProvider).cover(track);
  }
  if (bytes == null || bytes.isEmpty) return null;

  final palette = await extractCoverPalette(bytes);
  return PlaybackCover(
    bytes,
    palette.seedColor,
    isMonochrome: palette.isMonochrome,
    averageColor: palette.averageColor,
    averageLuminance: palette.averageLuminance,
  );
});

/// 按曲目取封面字节(供音乐库列表等并行展示)。以 track 对象作 family key,
/// 缓存按 UiTrack 值相等(id/path 等)命中;Provider 内部再按 id 缓存。
final trackCoverProvider = FutureProvider.family<Uint8List?, rust.UiTrack>((
  ref,
  track,
) async {
  final coverId = track.coverId;
  if (track.source == 'lx') {
    return ref.read(lxCoverSourceProvider).cover(track);
  }
  if (track.source == 'opensubsonic' && coverId != null && coverId.isNotEmpty) {
    return ref.read(remoteCoverSourceProvider).cover(track.sourceId, coverId);
  }
  if (coverId != null &&
      (coverId.startsWith('http://') || coverId.startsWith('https://'))) {
    return _onlineCoverBytes(ref, coverId);
  }
  if (track.path.isEmpty) return null;
  return ref.read(coverProvider).cover(track);
});

/// 按远端封面 id 取封面(艺术家/专辑/曲目列表用)
final remoteCoverProvider =
    FutureProvider.family<Uint8List?, ({String sourceId, String? coverId})>((
      ref,
      key,
    ) async {
      final coverId = key.coverId;
      if (coverId == null || coverId.isEmpty) return null;
      return ref.read(remoteCoverSourceProvider).cover(key.sourceId, coverId);
    });

// ---------------------------------------------------------------------------
// 主色取色:把封面缩放后按低饱和桶量化,取采样最多的桶的平均色当 seed。
// ColorScheme.fromSeed 会把该色映射到协调的 M3 色板,安全用于覆盖播放页配色。
// ---------------------------------------------------------------------------
