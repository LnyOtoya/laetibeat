import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/library.dart' as rust_library;
import 'package:path_provider/path_provider.dart';

import '../library/cover_cache.dart';
import '../library/music_library_provider.dart';
import '../library/subsonic_provider.dart';
import '../online/lx_search_provider.dart';
import '../online/online_provider.dart';
import '../player/cover_provider.dart';
import 'cache_usage_service.dart';
import 'persistence.dart';

/// 缓存相关的业务动作，供桌面端和移动端储存设置共用。
class CacheActions {
  CacheActions(this._ref);

  final Ref _ref;

  /// 把当前总上限重新套用到各类封面缓存。
  Future<void> applyLimits() async {
    await applyCacheLimitsToCovers(
      limits: _ref.read(cacheLimitsProvider),
      localCovers: _ref.read(coverProvider),
      remoteCovers: _ref.read(remoteCoverSourceProvider),
      lxCovers: _ref.read(lxCoverSourceProvider),
    );
  }

  Future<void> setTotalMb(int mb) async {
    await _ref.read(cacheLimitsProvider.notifier).setTotalMb(mb);
    await applyLimits();
  }

  /// 清理所有可释放缓存，随后重新应用用户配置的总上限。
  Future<void> clearAllCaches() async {
    final servers =
        _ref.read(subsonicServersProvider).value ??
        const <SubsonicServerConfig>[];
    await clearOnlineCaches();
    await rust_library.clearLyricsCache();
    await remoteCoverDiskCache.clearAll();
    await lxCoverDiskCache.clearAll();
    await _ref.read(librarySnapshotStoreProvider).clear();
    for (final server in servers) {
      await rust_library.clearRemoteLibrary(sourceId: server.id);
    }
    _ref.invalidate(coverProvider);
    _ref.invalidate(remoteCoverSourceProvider);
    _ref.invalidate(lxCoverSourceProvider);
    _ref.invalidate(lxSearchProvider);
    _ref.invalidate(musicLibraryProvider);
    // Invalidate 会创建新的缓存实例；重新套用用户配置的总上限。
    await applyLimits();
  }

  /// 清理所有在线 host 的接口响应缓存（包括当前未运行的音源）。
  Future<void> clearOnlineCaches() async {
    try {
      await onlineClearCache(_ref);
    } catch (error) {
      debugPrint('通知在线 host 清理缓存失败: $error');
    }
    try {
      final support = await getApplicationSupportDirectory();
      final modesDir = Directory('${support.path}/modes');
      if (await modesDir.exists()) {
        await for (final mode in modesDir.list(followLinks: false)) {
          if (mode is! Directory) continue;
          final cacheDir = Directory('${mode.path}/cache');
          try {
            if (await cacheDir.exists()) {
              await cacheDir.delete(recursive: true);
            }
          } catch (error) {
            debugPrint('清理在线接口缓存失败 ${cacheDir.path}: $error');
          }
        }
      }
    } catch (error) {
      debugPrint('扫描在线接口缓存失败: $error');
    }
    _ref.invalidate(cacheUsageProvider);
  }
}

final cacheActionsProvider = Provider<CacheActions>((ref) {
  return CacheActions(ref);
});
