import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/remote_browser_provider.dart';
import '../../../widgets/settings/music_library_provider.dart';
import '../../../widgets/settings/remote_sync_provider.dart';
import '../../../widgets/settings/subsonic_provider.dart';
import 'library_source_filter.dart';

/// 下拉刷新当前媒体库来源。
Future<void> refreshLibrarySources(WidgetRef ref) async {
  final filter = ref.read(librarySourceFilterProvider);
  final includeLocal =
      filter == LibrarySourceFilter.local || filter == LibrarySourceFilter.all;
  final includeRemote =
      filter == LibrarySourceFilter.navidrome ||
      filter == LibrarySourceFilter.all;

  if (includeLocal) {
    await ref.read(musicLibraryProvider.notifier).rescan();
  }
  if (!includeRemote) return;

  final servers =
      ref.read(subsonicServersProvider).value ?? const <SubsonicServerConfig>[];
  if (servers.isEmpty) return;
  final server = servers.first;
  await ref.read(remoteSyncProvider.notifier).start();
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (DateTime.now().isBefore(deadline)) {
    final state = ref.read(remoteSyncProvider).value;
    if (state == null || !state.isSyncing) break;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  ref.invalidate(remoteArtistsProvider);
  ref.invalidate(remoteAlbumsProvider);
  ref.invalidate(remoteTracksProvider);
  ref.invalidate(remoteAllAlbumsProvider);
  ref.invalidate(remoteAllTracksProvider);
  ref.invalidate(remotePlaylistsProvider);
  await ref.read(remoteAllTracksProvider(server.id).future);
}
