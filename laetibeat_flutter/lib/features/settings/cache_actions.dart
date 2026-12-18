import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/library.dart' as rust_library;

import '../library/cover_cache.dart';
import '../library/music_library_provider.dart';
import '../library/subsonic_provider.dart';
import '../online/lx_search_provider.dart';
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
}

final cacheActionsProvider = Provider<CacheActions>((ref) {
  return CacheActions(ref);
});
