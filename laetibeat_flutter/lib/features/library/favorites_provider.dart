import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/subsonic.dart' as rust_subsonic;

import '../online/online_provider.dart';
import '../online/online_settings.dart';
import '../settings/persistence.dart';

/// 收藏的艺人 id 集合（本地持久化）。
const String kFavoriteArtistsKey = 'library.favorite_artists';

/// 收藏的专辑 id 集合（本地持久化，key 形如 `sourceId:albumId`）。
const String kFavoriteAlbumsKey = 'library.favorite_albums';

/// 收藏的歌单 id 集合（本地持久化，key 形如 `local:playlistId`）。
const String kFavoritePlaylistsKey = 'library.favorite_playlists';

/// 通用的“收藏 id 集合”存储。
///
/// 目前用于艺人、专辑和歌单；后续歌曲收藏可以再加一个子类，避免重复实现持久化。
abstract class _FavoriteIdsNotifier extends Notifier<Set<String>> {
  _FavoriteIdsNotifier(this.storageKey);

  final String storageKey;

  @override
  Set<String> build() {
    final saved = ref.read(sharedPreferencesProvider).getStringList(storageKey);
    return (saved ?? const <String>[]).toSet();
  }

  void toggle(String id) {
    final next = <String>{...state};
    if (!next.add(id)) {
      next.remove(id);
    }
    state = next;
    unawaited(
      ref
          .read(sharedPreferencesProvider)
          .setStringList(storageKey, next.toList()),
    );
  }
}

class FavoriteArtistsNotifier extends _FavoriteIdsNotifier {
  FavoriteArtistsNotifier() : super(kFavoriteArtistsKey);
}

class FavoriteAlbumsNotifier extends _FavoriteIdsNotifier {
  FavoriteAlbumsNotifier() : super(kFavoriteAlbumsKey);
}

class FavoritePlaylistsNotifier extends _FavoriteIdsNotifier {
  FavoritePlaylistsNotifier() : super(kFavoritePlaylistsKey);
}

final favoriteArtistsProvider =
    NotifierProvider<FavoriteArtistsNotifier, Set<String>>(
      FavoriteArtistsNotifier.new,
    );

final favoriteAlbumsProvider =
    NotifierProvider<FavoriteAlbumsNotifier, Set<String>>(
      FavoriteAlbumsNotifier.new,
    );

final favoritePlaylistsProvider =
    NotifierProvider<FavoritePlaylistsNotifier, Set<String>>(
      FavoritePlaylistsNotifier.new,
    );

class NeteaseLikedSongIdsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final baseUrl = ref.watch(onlineBaseUrlProvider);
    if (baseUrl.isEmpty) throw StateError('网易云 sidecar 未启动');
    final token = await ref.watch(onlineTokenProvider.future);
    final ids = await rust_online.onlineNeteaseLikedSongIds(
      baseUrl: baseUrl,
      token: token,
    );
    return ids.toSet();
  }

  Future<void> setLiked(String trackId, {required bool liked}) async {
    final baseUrl = ref.read(onlineBaseUrlProvider);
    if (baseUrl.isEmpty) throw StateError('网易云 sidecar 未启动');
    final token = await ref.read(onlineTokenProvider.future);
    await rust_online.onlineSetNeteaseSongLiked(
      baseUrl: baseUrl,
      token: token,
      trackId: trackId,
      liked: liked,
    );
    final next = <String>{...?state.value};
    if (liked) {
      next.add(trackId);
    } else {
      next.remove(trackId);
    }
    ref.invalidate(onlinePlaylistTracksPageProvider);
    ref.invalidate(onlineLikedPlaylistProvider);
    state = AsyncData(Set<String>.unmodifiable(next));
  }
}

final onlineNeteaseLikedSongIdsProvider =
    AsyncNotifierProvider<NeteaseLikedSongIdsNotifier, Set<String>>(
      NeteaseLikedSongIdsNotifier.new,
    );

final onlineNeteasePlaylistFavoriteProvider =
    FutureProvider.family<bool, String>((ref, playlistId) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) throw StateError('网易云 sidecar 未启动');
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineNeteasePlaylistFavoriteStatus(
        baseUrl: baseUrl,
        token: token,
        playlistId: playlistId,
      );
    });

final onlineNeteaseAlbumFavoriteProvider = FutureProvider.family<bool, String>((
  ref,
  albumId,
) async {
  final baseUrl = ref.watch(onlineBaseUrlProvider);
  if (baseUrl.isEmpty) throw StateError('网易云 sidecar 未启动');
  final token = await ref.watch(onlineTokenProvider.future);
  return rust_online.onlineNeteaseAlbumFavoriteStatus(
    baseUrl: baseUrl,
    token: token,
    albumId: albumId,
  );
});

final subsonicStarredSongIdsProvider =
    FutureProvider.family<Set<String>, String>((ref, sourceId) async {
      final ids = await rust_subsonic.subsonicStarredSongIds(
        sourceId: sourceId,
      );
      return ids.toSet();
    });

/// 收藏写操作统一入口，UI 通过 `ref.read(libraryFavoriteActionsProvider)` 调用。
class LibraryFavoriteActions {
  const LibraryFavoriteActions(this._ref);

  final Ref _ref;

  Future<void> setNeteaseSong(String trackId, {required bool liked}) {
    return _ref
        .read(onlineNeteaseLikedSongIdsProvider.notifier)
        .setLiked(trackId, liked: liked);
  }

  Future<void> toggleNeteaseSong(String trackId) async {
    final ids = await _ref.read(onlineNeteaseLikedSongIdsProvider.future);
    await setNeteaseSong(trackId, liked: !ids.contains(trackId));
  }

  Future<void> toggleSubsonicSong(String sourceId, String trackId) async {
    final ids = await _ref.read(
      subsonicStarredSongIdsProvider(sourceId).future,
    );
    await rust_subsonic.subsonicSetSongStarred(
      sourceId: sourceId,
      trackId: trackId,
      starred: !ids.contains(trackId),
    );
    _ref.invalidate(subsonicStarredSongIdsProvider(sourceId));
  }

  Future<void> toggleNeteasePlaylist(String playlistId) async {
    final provider = onlineNeteasePlaylistFavoriteProvider(playlistId);
    final favoriteFuture = _ref.read(provider.future);
    final baseUrl = _ref.read(onlineBaseUrlProvider);
    final tokenFuture = _ref.read(onlineTokenProvider.future);
    final isFavorite = await favoriteFuture;
    final token = await tokenFuture;
    await rust_online.onlineSetNeteasePlaylistFavorite(
      baseUrl: baseUrl,
      token: token,
      playlistId: playlistId,
      collected: !isFavorite,
    );
    _ref.invalidate(provider);
    _ref.invalidate(onlineCollectedPlaylistsPageProvider);
  }

  Future<void> toggleNeteaseAlbum(String albumId) async {
    final provider = onlineNeteaseAlbumFavoriteProvider(albumId);
    final favoriteFuture = _ref.read(provider.future);
    final baseUrl = _ref.read(onlineBaseUrlProvider);
    final tokenFuture = _ref.read(onlineTokenProvider.future);
    final isFavorite = await favoriteFuture;
    final token = await tokenFuture;
    await rust_online.onlineSetNeteaseAlbumFavorite(
      baseUrl: baseUrl,
      token: token,
      albumId: albumId,
      collected: !isFavorite,
    );
    _ref.invalidate(provider);
    _ref.invalidate(onlineCollectedAlbumsPageProvider);
  }
}

final libraryFavoriteActionsProvider = Provider<LibraryFavoriteActions>(
  (ref) => LibraryFavoriteActions(ref),
);
