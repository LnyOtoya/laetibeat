import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'remote_browser_provider.dart';
import 'music_library_provider.dart';
import 'remote_sync_provider.dart';
import 'subsonic_provider.dart';
import 'library_source_filter.dart';

/// 下拉刷新当前媒体库来源。
class LibraryRefreshService {
  const LibraryRefreshService(this._ref);

  final Ref _ref;

  Future<void> refresh() async {
    final filter = _ref.read(librarySourceFilterProvider);
    final includeLocal =
        filter == LibrarySourceFilter.local ||
        filter == LibrarySourceFilter.all;
    final includeRemote =
        filter == LibrarySourceFilter.navidrome ||
        filter == LibrarySourceFilter.all;

    if (includeLocal) {
      await _ref.read(musicLibraryProvider.notifier).rescan();
    }
    if (!includeRemote) return;

    final servers =
        _ref.read(subsonicServersProvider).value ??
        const <SubsonicServerConfig>[];
    if (servers.isEmpty) return;
    final server = servers.first;
    await _ref.read(remoteSyncProvider.notifier).start();
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(deadline)) {
      final state = _ref.read(remoteSyncProvider).value;
      if (state == null || !state.isSyncing) break;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    _ref.invalidate(remoteArtistsProvider);
    _ref.invalidate(remoteAlbumsProvider);
    _ref.invalidate(remoteTracksProvider);
    _ref.invalidate(remoteAllAlbumsProvider);
    _ref.invalidate(remoteAllTracksProvider);
    _ref.invalidate(remotePlaylistsProvider);
    await _ref.read(remoteAllTracksProvider(server.id).future);
  }
}

final libraryRefreshServiceProvider = Provider<LibraryRefreshService>(
  (ref) => LibraryRefreshService(ref),
);
