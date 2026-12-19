import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/subsonic.dart' as rust_subsonic;

import '../../app/app_mode.dart';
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

class OnlineLikedSongIdsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final source = ref.watch(appModeProvider).hostId;
    if (source == null) return const <String>{};
    final baseUrl = ref.watch(onlineBaseUrlProvider);
    if (baseUrl.isEmpty) throw StateError('在线音源 sidecar 未启动');
    final token = await ref.watch(onlineTokenProvider.future);
    final ids = await rust_online.onlineLikedSongIds(
      baseUrl: baseUrl,
      token: token,
      source: source,
    );
    return ids.toSet();
  }

  Future<void> setLiked(
    String trackId, {
    required bool liked,
    String? source,
  }) async {
    final currentSource =
        source ?? ref.read(appModeProvider).hostId ?? 'netease';
    final baseUrl = ref.read(onlineBaseUrlProvider);
    if (baseUrl.isEmpty) throw StateError('在线音源 sidecar 未启动');
    final token = await ref.read(onlineTokenProvider.future);
    await rust_online.onlineSetSongLiked(
      baseUrl: baseUrl,
      token: token,
      source: currentSource,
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

final onlineLikedSongIdsProvider =
    AsyncNotifierProvider<OnlineLikedSongIdsNotifier, Set<String>>(
      OnlineLikedSongIdsNotifier.new,
    );

final onlinePlaylistFavoriteProvider =
    FutureProvider.family<bool, ({String source, String id})>((ref, key) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) throw StateError('在线音源 sidecar 未启动');
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlinePlaylistFavoriteStatus(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        playlistId: key.id,
      );
    });

final onlineAlbumFavoriteProvider =
    FutureProvider.family<bool, ({String source, String id})>((ref, key) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) throw StateError('在线音源 sidecar 未启动');
      final token = await ref.watch(onlineTokenProvider.future);
      return rust_online.onlineAlbumFavoriteStatus(
        baseUrl: baseUrl,
        token: token,
        source: key.source,
        albumId: key.id,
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

  Future<void> setOnlineSong({
    required String source,
    required String trackId,
    required bool liked,
  }) {
    return _ref
        .read(onlineLikedSongIdsProvider.notifier)
        .setLiked(trackId, liked: liked, source: source);
  }

  Future<void> toggleOnlineSong(
    String trackId, {
    required String source,
  }) async {
    final ids = await _ref.read(onlineLikedSongIdsProvider.future);
    await setOnlineSong(
      source: source,
      trackId: trackId,
      liked: !ids.contains(trackId),
    );
  }

  Future<void> setNeteaseSong(String trackId, {required bool liked}) =>
      setOnlineSong(source: 'netease', trackId: trackId, liked: liked);

  Future<void> toggleNeteaseSong(String trackId, {String source = 'netease'}) =>
      toggleOnlineSong(trackId, source: source);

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

  Future<void> toggleOnlinePlaylist(String source, String playlistId) async {
    final provider = onlinePlaylistFavoriteProvider((
      source: source,
      id: playlistId,
    ));
    final favoriteFuture = _ref.read(provider.future);
    final baseUrl = _ref.read(onlineBaseUrlProvider);
    final tokenFuture = _ref.read(onlineTokenProvider.future);
    final isFavorite = await favoriteFuture;
    final token = await tokenFuture;
    await rust_online.onlineSetPlaylistFavorite(
      baseUrl: baseUrl,
      token: token,
      source: source,
      playlistId: playlistId,
      collected: !isFavorite,
    );
    _ref.invalidate(provider);
    _ref.invalidate(onlineCollectedPlaylistsPageProvider);
  }

  Future<void> toggleNeteasePlaylist(String playlistId) =>
      toggleOnlinePlaylist('netease', playlistId);

  Future<void> toggleOnlineAlbum(String source, String albumId) async {
    final provider = onlineAlbumFavoriteProvider((
      source: source,
      id: albumId,
    ));
    final favoriteFuture = _ref.read(provider.future);
    final baseUrl = _ref.read(onlineBaseUrlProvider);
    final tokenFuture = _ref.read(onlineTokenProvider.future);
    final isFavorite = await favoriteFuture;
    final token = await tokenFuture;
    await rust_online.onlineSetAlbumFavorite(
      baseUrl: baseUrl,
      token: token,
      source: source,
      albumId: albumId,
      collected: !isFavorite,
    );
    _ref.invalidate(provider);
    _ref.invalidate(onlineCollectedAlbumsPageProvider);
  }

  Future<void> toggleNeteaseAlbum(String albumId) =>
      toggleOnlineAlbum('netease', albumId);
}

final libraryFavoriteActionsProvider = Provider<LibraryFavoriteActions>(
  (ref) => LibraryFavoriteActions(ref),
);
