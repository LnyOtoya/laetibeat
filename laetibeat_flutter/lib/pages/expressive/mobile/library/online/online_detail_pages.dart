import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../shared/layout/app_bottom_inset.dart';
import '../../../../../features/player/player_provider.dart';
import '../../../../../features/library/favorites_provider.dart';
import '../../../../../features/settings/appearance_color_settings.dart';
import '../../../../../skins/expressive/design/theme/color_palette_settings.dart';
import '../../../../../features/online/online_provider.dart';
import '../../mobile_navigation.dart';
import '../playlists/playlist_dialogs.dart';
import '../../routes.dart';
import 'online_artist_page.dart';
import '../widgets/collection_widgets.dart';
import 'online_user_page.dart';
import 'online_widgets.dart';
import '../../../../../features/online/online_image.dart';

enum OnlinePlaylistOrigin { unknown, created, collected }

enum _PlaylistShareAction { privateMessage, copyLink, systemShare }

class OnlinePlaylistDetailPage extends ConsumerWidget {
  const OnlinePlaylistDetailPage({
    super.key,
    required this.playlist,
    this.origin = OnlinePlaylistOrigin.unknown,
    this.ownedByViewer = true,
  });

  final rust_online.UiOnlinePlaylist playlist;
  final OnlinePlaylistOrigin origin;
  final bool ownedByViewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loadPage = (WidgetRef pageRef, int offset, int limit) => pageRef.read(
      onlinePlaylistTracksPageProvider((
        source: playlist.source,
        id: playlist.id,
        limit: limit,
        offset: offset,
      )).future,
    );
    final meta = ref.watch(onlinePlaylistMetaProvider(playlist.id)).value;
    final effectiveCreator = meta?.creatorName.trim().isNotEmpty == true
        ? meta!.creatorName.trim()
        : (playlist.creator?.trim() ?? '');
    final creatorId = meta?.creatorId ?? '';
    final creatorAvatar = meta?.creatorAvatarUrl;
    final isOnlineSource =
        playlist.source == 'netease' || playlist.source == 'qq';
    final isVirtualShelfPlaylist = playlist.id.startsWith('songshelf:');
    final isFavorite = isOnlineSource && !isVirtualShelfPlaylist
        ? ref
                  .watch(
                    onlinePlaylistFavoriteProvider((
                      source: playlist.source,
                      id: playlist.id,
                    )),
                  )
                  .value ??
              false
        : false;
    final description = (playlist.description ?? '').trim();
    final isCreated = origin == OnlinePlaylistOrigin.created;
    final subtitleParts = <String>[
      if (isCreated && ownedByViewer)
        '我创建的'
      else if (effectiveCreator.isNotEmpty)
        effectiveCreator,
      if (playlist.trackCount > 0) '${playlist.trackCount} 首',
    ];
    return OnlineTracksScaffold(
      title: playlist.name,
      subtitle: subtitleParts.join(' · '),
      coverUrl: playlist.coverUrl,
      source: playlist.source,
      loadPage: loadPage,
      playlistId: playlist.id,
      shareResourceType: 'playlist',
      shareResourceId: isVirtualShelfPlaylist ? null : playlist.id,
      origin: origin,
      playlistStyle: true,
      showCreatorHeader: true,
      ownedByViewer: ownedByViewer,
      creatorName: effectiveCreator.isNotEmpty
          ? effectiveCreator
          : (isCreated ? '我' : '${onlineSourceLabel(playlist.source)}用户'),
      creatorAvatarUrl: creatorAvatar,
      onCreatorTap: creatorId.isEmpty
          ? null
          : () => pushMobileRootPage(
              context,
              OnlineUserDetailPage(
                uid: creatorId,
                fallbackName: effectiveCreator,
                fallbackAvatar: creatorAvatar,
              ),
              name: MobileRoutes.libraryArtists,
            ),
      trackCount: playlist.trackCount,
      playCount: playlist.playCount.toInt(),
      isFavorite: isFavorite,
      onFavorite: isOnlineSource && !isCreated && !isVirtualShelfPlaylist
          ? () => unawaited(
              _runFavoriteAction(
                context,
                () => ref
                    .read(libraryFavoriteActionsProvider)
                    .toggleOnlinePlaylist(playlist.source, playlist.id),
              ),
            )
          : null,
      infoText: description.isEmpty
          ? (isCreated ? '还没有填写歌单简介' : '暂无简介')
          : description,
      onInfoTap: () => pushMobileRootPage(
        context,
        _OnlineInfoPage(
          title: '歌单简介',
          name: playlist.name,
          coverUrl: playlist.coverUrl,
          details: <String>[
            if (playlist.creator?.trim().isNotEmpty == true)
              '创建者：${playlist.creator}',
            if (playlist.trackCount > 0) '歌曲：${playlist.trackCount} 首',
            if (playlist.playCount > BigInt.zero) '播放：${playlist.playCount} 次',
            onlineSourceLabel(playlist.source),
          ],
          description: description,
        ),
        name: MobileRoutes.libraryPlaylists,
      ),
    );
  }
}

class OnlineAlbumDetailPage extends ConsumerWidget {
  const OnlineAlbumDetailPage({super.key, required this.album});

  final rust_online.UiOnlineAlbum album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loadPage = (WidgetRef pageRef, int offset, int limit) => pageRef.read(
      onlineAlbumTracksPageProvider((
        source: album.source,
        id: album.id,
        limit: limit,
        offset: offset,
      )).future,
    );
    final meta = ref.watch(onlineAlbumMetaProvider(album.id)).value;
    final artists = meta?.artists ?? const <OnlineAlbumArtist>[];
    final artist = artists.isNotEmpty
        ? artists
              .map((item) => item.name)
              .where((name) => name.isNotEmpty)
              .join(' / ')
        : (meta?.artist.trim().isNotEmpty == true
              ? meta!.artist
              : (album.artist ?? ''));
    final artistAvatar = artists.isNotEmpty
        ? artists.first.avatarUrl
        : meta?.artistAvatarUrl;
    final releaseDate = meta != null && meta.publishTime > 0
        ? _formatReleaseDate(meta.publishTime)
        : null;
    final description = meta?.description.trim() ?? '';
    final isOnlineSource = album.source == 'netease' || album.source == 'qq';
    final isFavorite = isOnlineSource
        ? ref
                  .watch(
                    onlineAlbumFavoriteProvider((
                      source: album.source,
                      id: album.id,
                    )),
                  )
                  .value ??
              false
        : false;
    return OnlineTracksScaffold(
      title: album.name,
      subtitle: '',
      coverUrl: album.coverUrl,
      source: album.source,
      loadPage: loadPage,
      albumStyle: true,
      shareResourceType: 'album',
      shareResourceId: album.id,
      artistName: artist,
      artistAvatarUrl: artistAvatar,
      artistAvatarUrls: artists
          .map((item) => item.avatarUrl)
          .toList(growable: false),
      onArtistTap: artists.isEmpty
          ? null
          : () => _openAlbumArtist(context, artists),
      releaseDate: releaseDate,
      companyName: meta?.company,
      trackCount: album.trackCount,
      isFavorite: isFavorite,
      onFavorite: isOnlineSource
          ? () => unawaited(
              _runFavoriteAction(
                context,
                () => ref
                    .read(libraryFavoriteActionsProvider)
                    .toggleOnlineAlbum(album.source, album.id),
              ),
            )
          : null,
      infoTitle: '专辑介绍',
      infoText: description.isEmpty ? '暂无专辑介绍' : description,
      onInfoTap: () => pushMobileRootPage(
        context,
        _OnlineAlbumInfoPage(album: album),
        name: MobileRoutes.libraryAlbums,
      ),
    );
  }

  Future<void> _openAlbumArtist(
    BuildContext context,
    List<OnlineAlbumArtist> artists,
  ) async {
    if (artists.isEmpty) return;
    var selected = artists.first;
    if (artists.length > 1) {
      final picked = await M3EDialog.show<OnlineAlbumArtist>(
        context,
        dialog: M3EDialog(
          title: '选择歌手',
          icon: const Icon(M3EIcons.people),
          content: _AlbumArtistPicker(artists: artists),
          actions: <Widget>[
            M3EButton(
              label: const Text('取消'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
      if (picked == null || !context.mounted) return;
      selected = picked;
    }
    await pushMobileRootPage(
      context,
      OnlineArtistDetailPage(
        artistId: selected.id,
        fallbackName: selected.name,
        fallbackCover: selected.avatarUrl,
      ),
      name: MobileRoutes.libraryArtists,
    );
  }
}

class _AlbumArtistPicker extends StatelessWidget {
  const _AlbumArtistPicker({required this.artists});

  final List<OnlineAlbumArtist> artists;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: double.maxFinite,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final artist in artists)
            InkWell(
              borderRadius: BorderRadius.circular(AppRadii.lg),
              onTap: () => Navigator.of(context).pop(artist),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: <Widget>[
                    M3EShapeContainer.circle(
                      width: 40,
                      height: 40,
                      child: OnlineCover(
                        url: artist.avatarUrl,
                        size: 40,
                        borderRadius: BorderRadius.zero,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        artist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.bodyLarge.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    Icon(
                      M3EIcons.chevron_right,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _runFavoriteAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (!context.mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${l10n.favoriteUpdateFailed}: $error')),
    );
  }
}

class OnlineTopListDetailPage extends ConsumerWidget {
  const OnlineTopListDetailPage({super.key, required this.topList});

  final rust_online.UiOnlineTopList topList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loadPage = (WidgetRef pageRef, int offset, int limit) async {
      final all = await pageRef.read(
        onlineTopListSongsProvider((
          source: topList.source,
          id: topList.id,
        )).future,
      );
      return all.skip(offset).take(limit).toList(growable: false);
    };
    return OnlineTracksScaffold(
      title: topList.name,
      subtitle: topList.updateFrequency ?? '',
      coverUrl: topList.coverUrl,
      source: topList.source,
      loadPage: loadPage,
    );
  }
}

class OnlinePlaylistCollectionPage extends ConsumerStatefulWidget {
  const OnlinePlaylistCollectionPage({
    super.key,
    required this.title,
    required this.kind,
  });

  final String title;
  final String kind;

  @override
  ConsumerState<OnlinePlaylistCollectionPage> createState() =>
      _OnlinePlaylistCollectionPageState();
}

class _OnlinePlaylistCollectionPageState
    extends ConsumerState<OnlinePlaylistCollectionPage> {
  static const int _pageSize = 30;

  bool _isGrid = true;
  final ScrollController _scrollController = ScrollController();
  final List<rust_online.UiOnlinePlaylist> _items =
      <rust_online.UiOnlinePlaylist>[];
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  bool _initialized = false;
  Object? _error;
  bool _searching = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter < 400) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
    });
    try {
      final provider = widget.kind == 'collected'
          ? onlineCollectedPlaylistsPageProvider
          : onlineCreatedPlaylistsPageProvider;
      final page = await ref.read(
        provider((page: _page, limit: _pageSize)).future,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page);
        _page += 1;
        _hasMore = page.length >= _pageSize;
        _loading = false;
        _initialized = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _initialized = true;
        _error = error;
      });
    }
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _searchQuery = '';
        _searchController.clear();
      }
    });
    if (_searching) unawaited(_loadAllForSearch());
  }

  Future<void> _loadAllForSearch() async {
    while (mounted && _hasMore) {
      if (_loading) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        continue;
      }
      final before = _items.length;
      await _loadMore();
      if (_error != null || _items.length == before) break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.subpage(
        title: widget.title,
        onSearch: _toggleSearch,
        showLayout: true,
        isGrid: _isGrid,
        onToggleLayout: () => setState(() => _isGrid = !_isGrid),
      ),
      body: Column(
        children: <Widget>[
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: OnlineLocalSearchBar(
                controller: _searchController,
                hintText: '搜索${widget.title}',
                onChanged: (value) => setState(() => _searchQuery = value),
                onClose: _toggleSearch,
              ),
            ),
          Expanded(child: _buildBody(theme, scheme)),
        ],
      ),
    );
  }

  Future<void> _refresh() async {
    await ref.read(onlineActionsProvider).clearCache();
    ref.invalidate(onlineCreatedPlaylistsPageProvider);
    ref.invalidate(onlineCollectedPlaylistsPageProvider);
    if (!mounted) return;
    setState(() {
      _items.clear();
      _page = 1;
      _hasMore = true;
      _loading = false;
      _initialized = false;
      _error = null;
    });
    await _loadMore();
  }

  void _showRefreshError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('刷新失败：$error')));
  }

  Widget _buildBody(M3EThemeData theme, M3EColorScheme scheme) {
    if (!_initialized && _loading) {
      return const CollectionSkeleton();
    }
    if (!_initialized && _error != null) {
      return CollectionError(error: _error!, onRetry: _loadMore);
    }
    if (_items.isEmpty && _initialized && _error != null) {
      return CollectionError(error: _error!, onRetry: _loadMore);
    }
    if (_items.isEmpty) {
      return const CollectionEmpty(
        title: '暂无歌单',
        message: '创建或收藏歌单后会显示在这里',
        icon: M3EIcons.queue_music,
      );
    }
    final query = _searchQuery.trim().toLowerCase();
    final visibleItems = query.isEmpty
        ? _items
        : _items
              .where(
                (item) =>
                    item.name.toLowerCase().contains(query) ||
                    _playlistMeta(item).toLowerCase().contains(query),
              )
              .toList(growable: false);
    final entries = <CollectionEntry>[
      for (final item in visibleItems)
        CollectionEntry(
          title: item.name,
          subtitle: _playlistMeta(item),
          coverUrl: item.coverUrl,
          onTap: () => _openPlaylist(context, item),
        ),
    ];
    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: _refresh,
      onError: (Object error, StackTrace stack) => _showRefreshError(error),
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary,
      ),
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          if (entries.isEmpty)
            const CollectionEmpty(
              title: '没有匹配结果',
              message: '换个关键词试试',
              icon: M3EIcons.search,
            )
          else if (_isGrid)
            CollectionGrid(entries: entries)
          else
            CollectionList(entries: entries),
          if (entries.isNotEmpty) _buildFooter(theme, scheme),
        ],
      ),
    );
  }

  Widget _buildFooter(M3EThemeData theme, M3EColorScheme scheme) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: M3ELoadingIndicator(
              variant: M3ELoadingIndicatorVariant.contained,
              size: 24,
            ),
          ),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: TextButton(
          onPressed: _loadMore,
          child: const Text('加载更多失败，点击重试'),
        ),
      );
    }
    if (!_hasMore) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: Text(
            '已加载全部',
            style: theme.typeScale.bodySmall.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 40);
  }

  void _openPlaylist(
    BuildContext context,
    rust_online.UiOnlinePlaylist playlist,
  ) {
    pushMobileRootPage(
      context,
      OnlinePlaylistDetailPage(
        playlist: playlist,
        origin: widget.kind == 'created'
            ? OnlinePlaylistOrigin.created
            : OnlinePlaylistOrigin.collected,
      ),
      name: MobileRoutes.libraryPlaylists,
    );
  }
}

class OnlineAlbumCollectionPage extends ConsumerStatefulWidget {
  const OnlineAlbumCollectionPage({super.key});

  @override
  ConsumerState<OnlineAlbumCollectionPage> createState() =>
      _OnlineAlbumCollectionPageState();
}

class _OnlineAlbumCollectionPageState
    extends ConsumerState<OnlineAlbumCollectionPage> {
  static const int _pageSize = 25;

  bool _isGrid = true;
  final ScrollController _scrollController = ScrollController();
  final List<rust_online.UiOnlineAlbum> _items = <rust_online.UiOnlineAlbum>[];
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  bool _initialized = false;
  Object? _error;
  bool _searching = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter < 400) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
    });
    try {
      final page = await ref.read(
        onlineCollectedAlbumsPageProvider((
          page: _page,
          limit: _pageSize,
        )).future,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page);
        _page += 1;
        _hasMore = page.length >= _pageSize;
        _loading = false;
        _initialized = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _initialized = true;
        _error = error;
      });
    }
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _searchQuery = '';
        _searchController.clear();
      }
    });
    if (_searching) unawaited(_loadAllForSearch());
  }

  Future<void> _loadAllForSearch() async {
    while (mounted && _hasMore) {
      if (_loading) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        continue;
      }
      final before = _items.length;
      await _loadMore();
      if (_error != null || _items.length == before) break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.subpage(
        title: '收藏的专辑',
        onSearch: _toggleSearch,
        showLayout: true,
        isGrid: _isGrid,
        onToggleLayout: () => setState(() => _isGrid = !_isGrid),
      ),
      body: Column(
        children: <Widget>[
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: OnlineLocalSearchBar(
                controller: _searchController,
                hintText: '搜索收藏的专辑',
                onChanged: (value) => setState(() => _searchQuery = value),
                onClose: _toggleSearch,
              ),
            ),
          Expanded(child: _buildBody(theme, scheme)),
        ],
      ),
    );
  }

  Future<void> _refresh() async {
    await ref.read(onlineActionsProvider).clearCache();
    ref.invalidate(onlineCollectedAlbumsPageProvider);
    if (!mounted) return;
    setState(() {
      _items.clear();
      _page = 1;
      _hasMore = true;
      _loading = false;
      _initialized = false;
      _error = null;
    });
    await _loadMore();
  }

  void _showRefreshError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('刷新失败：$error')));
  }

  Widget _buildBody(M3EThemeData theme, M3EColorScheme scheme) {
    if (!_initialized && _loading) {
      return const CollectionSkeleton();
    }
    if (!_initialized && _error != null) {
      return CollectionError(error: _error!, onRetry: _loadMore);
    }
    if (_items.isEmpty && _initialized && _error != null) {
      return CollectionError(error: _error!, onRetry: _loadMore);
    }
    if (_items.isEmpty) {
      return const CollectionEmpty(
        title: '暂无收藏专辑',
        message: '收藏专辑后会显示在这里',
        icon: M3EIcons.album,
      );
    }
    final query = _searchQuery.trim().toLowerCase();
    final visibleItems = query.isEmpty
        ? _items
        : _items
              .where(
                (item) =>
                    item.name.toLowerCase().contains(query) ||
                    _albumMeta(item).toLowerCase().contains(query),
              )
              .toList(growable: false);
    final entries = <CollectionEntry>[
      for (final item in visibleItems)
        CollectionEntry(
          title: item.name,
          subtitle: _albumMeta(item),
          coverUrl: item.coverUrl,
          onTap: () => _openAlbum(context, item),
        ),
    ];
    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: _refresh,
      onError: (Object error, StackTrace stack) => _showRefreshError(error),
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary,
      ),
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          if (entries.isEmpty)
            const CollectionEmpty(
              title: '没有匹配结果',
              message: '换个关键词试试',
              icon: M3EIcons.search,
            )
          else if (_isGrid)
            CollectionGrid(entries: entries)
          else
            CollectionList(entries: entries),
          if (entries.isNotEmpty) _buildFooter(theme, scheme),
        ],
      ),
    );
  }

  Widget _buildFooter(M3EThemeData theme, M3EColorScheme scheme) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: M3ELoadingIndicator(
              variant: M3ELoadingIndicatorVariant.contained,
              size: 24,
            ),
          ),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: TextButton(
          onPressed: _loadMore,
          child: const Text('加载更多失败，点击重试'),
        ),
      );
    }
    if (!_hasMore) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: Text(
            '已加载全部',
            style: theme.typeScale.bodySmall.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 40);
  }

  void _openAlbum(BuildContext context, rust_online.UiOnlineAlbum album) {
    pushMobileRootPage(
      context,
      OnlineAlbumDetailPage(album: album),
      name: MobileRoutes.libraryAlbums,
    );
  }
}

class OnlineLikedSongsPage extends ConsumerWidget {
  const OnlineLikedSongsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final liked = ref.watch(onlineLikedPlaylistProvider);

    return liked.when(
      loading: () => Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppPageBar.detail(),
        body: const Center(
          child: M3ELoadingIndicator(
            variant: M3ELoadingIndicatorVariant.contained,
          ),
        ),
      ),
      error: (Object error, StackTrace? stack) => Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppPageBar.detail(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              '加载失败：$error',
              textAlign: TextAlign.center,
              style: theme.typeScale.bodyMedium,
            ),
          ),
        ),
      ),
      data: (rust_online.UiOnlinePlaylist? playlist) {
        if (playlist == null) {
          return Scaffold(
            backgroundColor: scheme.surface,
            appBar: AppPageBar.detail(),
            body: Center(
              child: Text('暂无喜欢的音乐', style: theme.typeScale.bodyMedium),
            ),
          );
        }
        final loadPage = (WidgetRef pageRef, int offset, int limit) =>
            pageRef.read(
              onlinePlaylistTracksPageProvider((
                source: playlist.source,
                id: playlist.id,
                limit: limit,
                offset: offset,
              )).future,
            );
        final profile = ref.watch(onlineUserProfileProvider).value;
        final creatorName = profile?.nickname.trim().isNotEmpty == true
            ? profile!.nickname
            : (playlist.creator?.trim().isNotEmpty == true
                  ? playlist.creator!
                  : '${onlineSourceLabel(playlist.source)}用户');
        return OnlineTracksScaffold(
          title: '我喜欢的音乐',
          subtitle: '',
          coverUrl: playlist.coverUrl,
          source: playlist.source,
          loadPage: loadPage,
          likedStyle: true,
          shareResourceType: 'playlist',
          shareResourceId:
              playlist.source == 'qq' && playlist.id == 'liked'
              ? null
              : playlist.id,
          showCreatorHeader: true,
          creatorName: creatorName,
          creatorAvatarUrl: profile?.avatarUrl,
          trackCount: playlist.trackCount,
          playCount: playlist.playCount.toInt(),
          onCreatorTap: profile == null || profile.uid <= 0
              ? null
              : () => pushMobileRootPage(
                  context,
                  OnlineUserDetailPage(
                    uid: profile.uid.toString(),
                    fallbackName: creatorName,
                    fallbackAvatar: profile.avatarUrl,
                  ),
                  name: MobileRoutes.libraryArtists,
                ),
        );
      },
    );
  }
}

String _playlistMeta(rust_online.UiOnlinePlaylist playlist) {
  final creator = playlist.creator?.trim() ?? '';
  return creator.isEmpty ? '网易云歌单' : creator;
}

String _albumMeta(rust_online.UiOnlineAlbum album) {
  final artist = album.artist?.trim() ?? '';
  return artist.isEmpty ? '未知歌手' : artist;
}

enum _PlaylistSaveKind { create, liked, existing }

class _PlaylistSaveTarget {
  const _PlaylistSaveTarget.create()
    : kind = _PlaylistSaveKind.create,
      playlist = null;

  const _PlaylistSaveTarget.liked()
    : kind = _PlaylistSaveKind.liked,
      playlist = null;

  const _PlaylistSaveTarget.existing(rust_online.UiOnlinePlaylist this.playlist)
    : kind = _PlaylistSaveKind.existing;

  final _PlaylistSaveKind kind;
  final rust_online.UiOnlinePlaylist? playlist;
}

class _SaveToPlaylistDialog extends ConsumerStatefulWidget {
  const _SaveToPlaylistDialog();

  @override
  ConsumerState<_SaveToPlaylistDialog> createState() =>
      _SaveToPlaylistDialogState();
}

class _SaveToPlaylistDialogState extends ConsumerState<_SaveToPlaylistDialog> {
  static const int _pageSize = 20;

  final ScrollController _controller = ScrollController();
  final List<rust_online.UiOnlinePlaylist> _playlists =
      <rust_online.UiOnlinePlaylist>[];
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_controller.position.extentAfter < 180) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
    });
    try {
      final page = await ref.read(
        onlineCreatedPlaylistsPageProvider((
          page: _page,
          limit: _pageSize,
        )).future,
      );
      if (!mounted) return;
      setState(() {
        _playlists.addAll(page);
        _page += 1;
        _hasMore = page.length >= _pageSize;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _hasMore = false;
      });
    }
  }

  void _select(_PlaylistSaveTarget target) {
    Navigator.of(context).pop(target);
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final extra = _hasMore || _loading ? 1 : 0;
    final itemCount = 2 + _playlists.length + extra;
    return M3EDialog(
      title: '收藏到歌单',
      icon: const Icon(M3EIcons.playlist_add),
      content: SizedBox(
        height: 360,
        child: m3e_core.M3ESegmentedList.builder(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: itemCount,
          shrinkWrap: false,
          padding: EdgeInsets.zero,
          listPadding: EdgeInsets.zero,
          color: scheme.surfaceContainerHigh,
          outerRadius: 20,
          innerRadius: 12,
          gap: 2,
          onTap: (int index) {
            if (index == 0) {
              _select(const _PlaylistSaveTarget.create());
            } else if (index == 1) {
              _select(const _PlaylistSaveTarget.liked());
            } else if (index - 2 < _playlists.length) {
              _select(_PlaylistSaveTarget.existing(_playlists[index - 2]));
            }
          },
          itemBuilder: (BuildContext context, int index) {
            if (index == 0) {
              return m3e_core.M3EListItem(
                minHeight: 56,
                leading: const Icon(M3EIcons.playlist_add),
                headline: const Text('新建歌单'),
                supportingText: const Text('创建后加入选中的歌曲'),
                headlineStyle: theme.typeScale.bodyLarge.copyWith(
                  color: scheme.onSurface,
                ),
                supportingTextStyle: theme.typeScale.bodySmall.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              );
            }
            if (index == 1) {
              return m3e_core.M3EListItem(
                minHeight: 56,
                leading: const Icon(M3EIcons.favorite),
                headline: const Text('我喜欢的音乐'),
                supportingText: const Text('把选中的歌曲标记为喜欢'),
                headlineStyle: theme.typeScale.bodyLarge.copyWith(
                  color: scheme.onSurface,
                ),
                supportingTextStyle: theme.typeScale.bodySmall.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              );
            }
            final playlistIndex = index - 2;
            if (playlistIndex >= _playlists.length) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Center(
                  child: SizedBox.square(
                    dimension: 20,
                    child: M3ELoadingIndicator(
                      variant: M3ELoadingIndicatorVariant.contained,
                      size: 20,
                    ),
                  ),
                ),
              );
            }
            final playlist = _playlists[playlistIndex];
            return m3e_core.M3EListItem(
              minHeight: 56,
              leading: const Icon(M3EIcons.queue_music),
              headline: Text(
                playlist.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              supportingText: playlist.trackCount > 0
                  ? Text('${playlist.trackCount} 首歌曲')
                  : null,
              headlineStyle: theme.typeScale.bodyLarge.copyWith(
                color: scheme.onSurface,
              ),
              supportingTextStyle: theme.typeScale.bodySmall.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            );
          },
        ),
      ),
      actions: <Widget>[
        M3EButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ],
    );
  }
}

class _PlaylistShareOptions extends StatelessWidget {
  const _PlaylistShareOptions({
    required this.name,
    required this.allowPrivateMessage,
  });

  final String name;
  final bool allowPrivateMessage;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: double.maxFinite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (allowPrivateMessage)
            _ShareOption(
              icon: M3EIcons.chat_bubble_outline,
              title: '私信发送',
              subtitle: '发送给关注的网易云用户',
              onTap: () => Navigator.of(
                context,
              ).pop(_PlaylistShareAction.privateMessage),
            ),
          _ShareOption(
            icon: M3EIcons.link,
            title: '复制链接',
            subtitle: '复制网页链接',
            onTap: () =>
                Navigator.of(context).pop(_PlaylistShareAction.copyLink),
          ),
          _ShareOption(
            icon: M3EIcons.ios_share,
            title: '系统分享',
            subtitle: '通过微信、QQ 或其他应用发送',
            onTap: () =>
                Navigator.of(context).pop(_PlaylistShareAction.systemShare),
          ),
        ],
      ),
    );
  }
}

class _ShareOption extends StatelessWidget {
  const _ShareOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.lg),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, color: scheme.primary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.typeScale.bodyLarge.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(M3EIcons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _ShareRecipientDialog extends ConsumerStatefulWidget {
  const _ShareRecipientDialog();

  @override
  ConsumerState<_ShareRecipientDialog> createState() =>
      _ShareRecipientDialogState();
}

class _ShareRecipientDialogState extends ConsumerState<_ShareRecipientDialog> {
  final TextEditingController _controller = TextEditingController();
  List<OnlineFollowUser>? _users;
  Object? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadFollowedUsers();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadFollowedUsers() async {
    try {
      final profile = await ref.read(onlineUserProfileProvider.future);
      final users = <OnlineFollowUser>[];
      var page = 1;
      while (mounted && page <= 20) {
        final result = await ref.read(
          onlineFollowedUsersPageProvider((
            uid: profile.uid.toString(),
            page: page,
            limit: 100,
          )).future,
        );
        users.addAll(result.users);
        if (!result.hasMore || result.users.isEmpty) break;
        page += 1;
      }
      if (!mounted) return;
      setState(() => _users = users);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final query = _query.trim().toLowerCase();
    final users = _users;
    final visible = users == null
        ? const <OnlineFollowUser>[]
        : (query.isEmpty
              ? users
              : users
                    .where(
                      (user) =>
                          user.nickname.toLowerCase().contains(query) ||
                          user.signature.toLowerCase().contains(query),
                    )
                    .toList(growable: false));
    return SizedBox(
      width: double.maxFinite,
      height: 360,
      child: Column(
        children: <Widget>[
          M3ESearchBar(
            controller: _controller,
            hintText: '搜索关注的用户',
            leading: const Icon(M3EIcons.search),
            showClearButton: true,
            expandOnFocus: false,
            autoFocus: true,
            constraints: const BoxConstraints.tightFor(height: 48),
            backgroundColor: WidgetStatePropertyAll<Color?>(
              scheme.surfaceContainerHighest,
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: users == null
                ? (_error == null
                      ? const Center(
                          child: m3e_core.M3EContainedLoadingIndicator(
                            width: 36,
                            height: 36,
                          ),
                        )
                      : Center(
                          child: Text(
                            '关注用户加载失败：$_error',
                            textAlign: TextAlign.center,
                          ),
                        ))
                : visible.isEmpty
                ? Center(
                    child: Text(
                      query.isEmpty ? '还没有关注的用户' : '没有匹配的关注用户',
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (BuildContext context, int index) {
                      final user = visible[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                        onTap: () => Navigator.of(context).pop(user),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            children: <Widget>[
                              M3EShapeContainer.circle(
                                width: 40,
                                height: 40,
                                child: OnlineCover(
                                  url: user.avatarUrl,
                                  size: 40,
                                  borderRadius: BorderRadius.zero,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      user.nickname,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.typeScale.bodyLarge.copyWith(
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                    if (user.signature.trim().isNotEmpty)
                                      Text(
                                        user.signature,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.typeScale.bodySmall
                                            .copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                  ],
                                ),
                              ),
                              Icon(
                                M3EIcons.chevron_right,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class OnlineTracksScaffold extends ConsumerStatefulWidget {
  const OnlineTracksScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    required this.source,
    required this.loadPage,
    this.playlistId,
    this.shareResourceType,
    this.shareResourceId,
    this.origin = OnlinePlaylistOrigin.unknown,
    this.playlistStyle = false,
    this.albumStyle = false,
    this.ownedByViewer = true,
    this.likedStyle = false,
    this.showCreatorHeader = false,
    this.creatorName,
    this.creatorAvatarUrl,
    this.onCreatorTap,
    this.trackCount,
    this.playCount,
    this.artistName,
    this.artistAvatarUrl,
    this.artistAvatarUrls = const <String?>[],
    this.onArtistTap,
    this.releaseDate,
    this.companyName,
    this.isFavorite = false,
    this.onFavorite,
    this.infoTitle,
    this.infoText,
    this.onInfoTap,
  });

  final String title;
  final String subtitle;
  final String? coverUrl;
  final String source;
  final Future<List<rust.UiTrack>> Function(
    WidgetRef ref,
    int offset,
    int limit,
  )
  loadPage;

  /// 当前歌单 ID；只有创建的歌单支持歌曲增删。
  final String? playlistId;

  /// 当前详情页可分享的资源类型与 ID。
  final String? shareResourceType;
  final String? shareResourceId;

  /// 歌单来源，用于决定左滑删除等操作。
  final OnlinePlaylistOrigin origin;

  /// 创建/收藏歌单：使用歌单信息头与批量选择操作。
  final bool playlistStyle;

  /// 专辑：全宽封面、发行资料、无随机的播放操作。
  final bool albumStyle;
  final bool ownedByViewer;

  /// 我喜欢的音乐：个人收藏集合，使用独立 header。
  final bool likedStyle;
  final bool showCreatorHeader;
  final String? creatorName;
  final String? creatorAvatarUrl;
  final VoidCallback? onCreatorTap;
  final int? trackCount;
  final int? playCount;
  final String? artistName;
  final String? artistAvatarUrl;
  final List<String?> artistAvatarUrls;
  final VoidCallback? onArtistTap;
  final String? releaseDate;
  final String? companyName;
  final bool isFavorite;
  final VoidCallback? onFavorite;
  final String? infoTitle;
  final String? infoText;
  final VoidCallback? onInfoTap;

  @override
  ConsumerState<OnlineTracksScaffold> createState() =>
      OnlineTracksScaffoldState();
}

class OnlineTracksScaffoldState extends ConsumerState<OnlineTracksScaffold> {
  static const int _pageSize = 50;

  final List<rust.UiTrack> _items = <rust.UiTrack>[];
  final ScrollController _scrollController = ScrollController();
  bool _loading = false;
  bool _hasMore = true;
  Object? _error;
  int _offset = 0;
  bool _showLikedTitle = false;
  final Map<String, bool> _favoriteOverrides = <String, bool>{};
  Set<String>? _lastLikedIds;
  bool _selectionMode = false;
  final Set<String> _selectedTrackIds = <String>{};
  bool _savingSelection = false;
  bool _searching = false;
  String _trackSearchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  bool get _canSearch =>
      widget.likedStyle || widget.playlistStyle || widget.albumStyle;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) {
        _trackSearchQuery = '';
        _searchController.clear();
      }
    });
    if (_searching) unawaited(_loadAllForSearch());
  }

  Future<void> _loadAllForSearch() async {
    while (mounted && _hasMore) {
      if (_loading) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        continue;
      }
      final before = _items.length;
      await _loadMore();
      if (_error != null || _items.length == before) break;
    }
  }

  List<rust.UiTrack> get _visibleTracks {
    final query = _trackSearchQuery.trim().toLowerCase();
    if (query.isEmpty) return _items;
    return _items
        .where(
          (track) =>
              track.title.toLowerCase().contains(query) ||
              track.artist.toLowerCase().contains(query) ||
              track.album.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  Future<void> _copyTrackName(rust.UiTrack track) async {
    await Clipboard.setData(ClipboardData(text: track.title));
    if (!mounted) return;
    _showUndoSnack('已复制歌曲名：${track.title}');
  }

  Future<void> _shareResource() async {
    final resourceId = widget.shareResourceId;
    final resourceType = widget.shareResourceType;
    if (resourceId == null ||
        resourceId.isEmpty ||
        resourceType == null ||
        resourceType.isEmpty) {
      return;
    }
    final label = widget.likedStyle
        ? '我喜欢的音乐'
        : (resourceType == 'album' ? '专辑' : '歌单');
    final action = await M3EDialog.show<_PlaylistShareAction>(
      context,
      dialog: M3EDialog(
        title: '分享$label',
        icon: const Icon(M3EIcons.share),
        content: _PlaylistShareOptions(
          name: widget.title,
          allowPrivateMessage: widget.source == 'netease',
        ),
        actions: <Widget>[
          M3EButton(
            label: const Text('取消'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    final link = widget.source == 'qq'
        ? (resourceType == 'album'
              ? 'https://y.qq.com/n/ryqq/albumDetail/$resourceId'
              : 'https://y.qq.com/n/ryqq/playlist/$resourceId')
        : 'https://music.163.com/$resourceType?id=$resourceId';
    final text = '分享$label：${widget.title}\n$link';
    switch (action) {
      case _PlaylistShareAction.copyLink:
        await Clipboard.setData(ClipboardData(text: link));
        if (mounted) _showUndoSnack('已复制歌单链接');
      case _PlaylistShareAction.systemShare:
        try {
          await SharePlus.instance.share(
            ShareParams(text: text, subject: widget.title),
          );
        } catch (error) {
          if (mounted) _showUndoSnack('分享失败：$error');
        }
      case _PlaylistShareAction.privateMessage:
        final user = await M3EDialog.show<OnlineFollowUser>(
          context,
          dialog: M3EDialog(
            title: '选择私信收件人',
            icon: const Icon(M3EIcons.chat_bubble_outline),
            content: const _ShareRecipientDialog(),
            actions: <Widget>[
              M3EButton(
                label: const Text('取消'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
        if (!mounted || user == null) return;
        try {
          await ref
              .read(onlineActionsProvider)
              .sharePrivateResource(
                userId: user.id,
                type: resourceType,
                id: resourceId,
                message: '分享$label：${widget.title}',
              );
          if (mounted) _showUndoSnack('已发送给 ${user.nickname}');
        } catch (error) {
          if (mounted) _showUndoSnack('发送失败：$error');
        }
    }
  }

  void _onScroll() {
    if (widget.likedStyle || widget.playlistStyle || widget.albumStyle) {
      final bool next = _scrollController.offset > 140;
      if (next != _showLikedTitle) {
        setState(() => _showLikedTitle = next);
      }
    }
    if (_scrollController.position.extentAfter < 400) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.loadPage(ref, _offset, _pageSize);
      if (!mounted) return;
      setState(() {
        _items.addAll(page);
        _offset += page.length;
        _hasMore = page.length >= _pageSize;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = M3ETheme.of(context);
    final coverColor = widget.coverUrl == null
        ? null
        : ref.watch(onlineCoverColorProvider(widget.coverUrl!)).value;
    final paletteStyle = ref.watch(colorPaletteStyleProvider);
    final intensity = ref.watch(appThemeIntensityProvider);
    final amoled = ref.watch(amoledThemeProvider);
    final M3EColorScheme scheme;
    if (coverColor == null) {
      scheme = baseTheme.colorScheme;
    } else {
      final themed = MaterialYouColorScheme.fromSeed(
        coverColor,
        brightness: baseTheme.colorScheme.brightness,
        variant:
            paletteStyle.variant ??
            MaterialYouColorScheme.artworkVariantForSeed(coverColor),
        contrastLevel: intensity.contrastLevel,
        chromaMultiplier: intensity.chromaMultiplier,
      );
      final expressive = MaterialYouColorScheme.expressiveSurfaces(themed);
      scheme = amoled
          ? MaterialYouColorScheme.amoledSurfaces(expressive)
          : expressive;
    }
    final headerColor = widget.playlistStyle || widget.albumStyle
        ? _playlistPageBackground(scheme)
        : widget.likedStyle
        ? scheme.surfaceContainerLow
        : detailContentColor(scheme);
    final pageBackground = headerColor;

    if (widget.likedStyle) {
      ref.listen<AsyncValue<Set<String>>>(onlineLikedSongIdsProvider, (
        AsyncValue<Set<String>>? previous,
        AsyncValue<Set<String>> next,
      ) {
        final ids = next.value;
        if (ids == null) return;
        final last = _lastLikedIds;
        _lastLikedIds = ids;
        if (last == null) return;
        if (last.length == ids.length && last.containsAll(ids)) return;
        _reloadLikedTracks();
      });
    }

    return M3ETheme(
      data: AppTheme.withDetailTextEmphasis(baseTheme.withColorScheme(scheme)),
      child: PopScope(
        canPop:
            !(_selectionMode && (widget.playlistStyle || widget.albumStyle)),
        onPopInvokedWithResult: (bool didPop, Object? result) {
          if (!didPop && _selectionMode) {
            _finishSelection();
          }
        },
        child: Scaffold(
          backgroundColor: pageBackground,
          extendBodyBehindAppBar:
              !(widget.playlistStyle || widget.albumStyle) && !_searching,
          appBar: AppPageBar.detail(
            onSearch: _canSearch ? _toggleSearch : null,
            onShare: widget.shareResourceId == null ? null : _shareResource,
            backgroundColor:
                widget.likedStyle || widget.playlistStyle || widget.albumStyle
                ? headerColor
                : Colors.transparent,
            title:
                widget.likedStyle || widget.playlistStyle || widget.albumStyle
                ? widget.title
                : null,
            titleVisible: _showLikedTitle,
          ),
          body: _searching
              ? Column(
                  children: <Widget>[
                    ColoredBox(
                      color: pageBackground,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: OnlineLocalSearchBar(
                          controller: _searchController,
                          hintText: '搜索当前歌曲',
                          onChanged: (value) =>
                              setState(() => _trackSearchQuery = value),
                          onClose: _toggleSearch,
                        ),
                      ),
                    ),
                    Expanded(child: _buildBody(context, baseTheme, scheme)),
                  ],
                )
              : _buildBody(context, baseTheme, scheme),
        ),
      ),
    );
  }

  Future<void> _refreshTracks() async {
    await ref.read(onlineActionsProvider).clearCache();
    ref.invalidate(onlinePlaylistTracksPageProvider);
    ref.invalidate(onlineAlbumTracksPageProvider);
    ref.invalidate(onlineLikedPlaylistProvider);
    ref.invalidate(onlineLikedSongIdsProvider);
    if (!mounted) return;
    setState(() {
      _items.clear();
      _offset = 0;
      _hasMore = true;
      _error = null;
      _loading = false;
      _favoriteOverrides.clear();
      _lastLikedIds = null;
      _selectionMode = false;
      _selectedTrackIds.clear();
    });
    await _loadMore();
  }

  List<rust.UiTrack> get _selectedTracks => _items
      .where((rust.UiTrack track) => _selectedTrackIds.contains(track.id))
      .toList(growable: false);

  bool get _allTracksSelected =>
      _items.isNotEmpty && _selectedTrackIds.length >= _items.length;

  void _playAll() {
    if (_items.isEmpty) return;
    ref
        .read(playerProvider.notifier)
        .load(_items, 0, source: onlineSourceLabel(widget.source));
  }

  void _startSelectionMode() {
    if (_items.isEmpty) return;
    setState(() {
      _selectionMode = true;
      _selectedTrackIds.clear();
    });
  }

  Future<void> _toggleSelectAll() async {
    if (_items.isEmpty) return;
    if (_allTracksSelected) {
      setState(_selectedTrackIds.clear);
      return;
    }
    setState(() {
      _selectedTrackIds
        ..clear()
        ..addAll(_items.map((rust.UiTrack track) => track.id));
    });
    await _loadRemainingForSelection();
  }

  Future<void> _loadRemainingForSelection() async {
    while (_hasMore && mounted) {
      final before = _items.length;
      await _loadMore();
      if (!mounted) return;
      if (_items.length == before) break;
      setState(() {
        _selectedTrackIds.addAll(
          _items.skip(before).map((rust.UiTrack track) => track.id),
        );
      });
    }
  }

  void _toggleTrackSelection(String trackId) {
    setState(() {
      if (_selectedTrackIds.contains(trackId)) {
        _selectedTrackIds.remove(trackId);
      } else {
        _selectedTrackIds.add(trackId);
      }
    });
  }

  void _finishSelection() {
    if (!_selectionMode && _selectedTrackIds.isEmpty) return;
    setState(() {
      _selectionMode = false;
      _selectedTrackIds.clear();
    });
  }

  void _showDownloadUnavailable() {
    _showUndoSnack('下载功能尚未接入');
  }

  void _insertSelectedNext() {
    final tracks = _selectedTracks;
    if (tracks.isEmpty) return;
    ref.read(playerProvider.notifier).insertNext(tracks);
    _finishSelection();
    _showUndoSnack(
      tracks.length == 1
          ? '已将《${tracks.first.title}》设为下一首播放'
          : '已将 ${tracks.length} 首歌曲设为下一首播放',
    );
  }

  Future<void> _deleteSelectedTracks() async {
    if (!_canModifyPlaylist) return;
    final tracks = _selectedTracks;
    if (tracks.isEmpty) return;
    try {
      for (final track in tracks) {
        await ref
            .read(onlineActionsProvider)
            .setOnlinePlaylistTrack(
              source: widget.source,
              playlistId: widget.playlistId!,
              trackId: _favoriteTrackId(track.id),
              add: false,
            );
      }
      if (!mounted) return;
      setState(() {
        final ids = tracks.map((rust.UiTrack track) => track.id).toSet();
        _items.removeWhere((rust.UiTrack track) => ids.contains(track.id));
        _selectionMode = false;
        _selectedTrackIds.clear();
      });
      _showUndoSnack('已从歌单移除 ${tracks.length} 首歌曲');
    } catch (error) {
      if (mounted) _showUndoSnack('批量移除失败：$error');
    }
  }

  Future<void> _choosePlaylistTarget() async {
    if (_selectedTracks.isEmpty) return;
    final target = await M3EDialog.show<_PlaylistSaveTarget>(
      context,
      dialog: const _SaveToPlaylistDialog(),
    );
    if (target == null || !mounted) return;

    switch (target.kind) {
      case _PlaylistSaveKind.create:
        await _createPlaylistForSelection();
      case _PlaylistSaveKind.liked:
        await _saveSelectionToLiked();
      case _PlaylistSaveKind.existing:
        await _saveSelectionToPlaylist(target.playlist!);
    }
  }

  List<String> get _selectedTrackIdsForSave => _selectedTracks
      .map((rust.UiTrack track) => _favoriteTrackId(track.id))
      .toList(growable: false);

  Future<void> _runSelectionSave(
    Future<void> Function(List<String> trackIds) action,
    String successMessage,
  ) async {
    if (_savingSelection) return;
    final trackIds = _selectedTrackIdsForSave;
    if (trackIds.isEmpty) return;
    setState(() => _savingSelection = true);
    try {
      await action(trackIds);
      if (!mounted) return;
      _finishSelection();
      _showUndoSnack(successMessage);
    } catch (error) {
      if (mounted) _showUndoSnack('操作失败：$error');
    } finally {
      if (mounted) setState(() => _savingSelection = false);
    }
  }

  Future<void> _createPlaylistForSelection() async {
    final name = await showPlaylistNameDialog(context);
    if (name == null || name.trim().isEmpty || !mounted) return;
    await _runSelectionSave((trackIds) async {
      await ref
          .read(onlineActionsProvider)
          .createOnlinePlaylist(
            source: widget.source,
            name: name.trim(),
            trackIds: trackIds,
          );
    }, '已新建歌单并加入 ${_selectedTrackIds.length} 首歌曲');
  }

  Future<void> _saveSelectionToLiked() async {
    await _runSelectionSave((trackIds) async {
      for (final trackId in trackIds) {
        await ref
            .read(libraryFavoriteActionsProvider)
            .setOnlineSong(
              source: widget.source,
              trackId: trackId,
              liked: true,
            );
      }
    }, '已加入我喜欢的音乐');
  }

  Future<void> _saveSelectionToPlaylist(
    rust_online.UiOnlinePlaylist playlist,
  ) async {
    await _runSelectionSave((trackIds) async {
      for (final trackId in trackIds) {
        await ref
            .read(onlineActionsProvider)
            .setOnlinePlaylistTrack(
              source: playlist.source,
              playlistId: playlist.id,
              trackId: trackId,
              add: true,
            );
      }
    }, '已加入《${playlist.name}》');
  }

  void _reloadLikedTracks() {
    if (!mounted) return;
    setState(() {
      _items.clear();
      _offset = 0;
      _hasMore = true;
      _error = null;
      _favoriteOverrides.clear();
      _selectionMode = false;
      _selectedTrackIds.clear();
    });
    _loadMore();
  }

  Widget _buildBody(
    BuildContext context,
    M3EThemeData baseTheme,
    M3EColorScheme scheme,
  ) {
    final allItems = _items;
    final items = _searching ? _visibleTracks : allItems;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    if (items.isEmpty) {
      if (_searching &&
          _trackSearchQuery.trim().isNotEmpty &&
          allItems.isNotEmpty) {
        return const Center(child: Text('没有匹配结果'));
      }
      if (_loading) {
        return const Center(
          child: M3ELoadingIndicator(
            variant: M3ELoadingIndicatorVariant.contained,
          ),
        );
      }
      if (_error != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '加载失败：${_error!}',
                  textAlign: TextAlign.center,
                  style: baseTheme.typeScale.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                M3EButton(
                  style: M3EButtonStyle.tonal,
                  onPressed: _loadMore,
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        );
      }
      return const Center(child: Text('暂无歌曲'));
    }

    final trackSource = onlineSourceLabel(widget.source);
    final isCurrent = ref.watch(
      playerProvider.select((PlayerState player) {
        final current = player.current;
        return current != null &&
            items.any((rust.UiTrack track) => track.id == current.id);
      }),
    );
    final isPlaying = ref.watch(
      playerProvider.select((PlayerState player) => player.isPlaying),
    );
    void onPlayPause() {
      final notifier = ref.read(playerProvider.notifier);
      if (isCurrent) {
        notifier.toggle();
      } else {
        notifier.load(items, 0, source: trackSource);
      }
    }

    void onShuffle() {
      ref
          .read(playerProvider.notifier)
          .playShuffled(items, source: trackSource);
    }

    final likedIds = _canFavorite
        ? ref.watch(onlineLikedSongIdsProvider).value ?? const <String>{}
        : const <String>{};
    final listColor = widget.likedStyle
        ? scheme.surfaceContainerHigh
        : scheme.secondaryContainer;
    final listForeground = widget.likedStyle
        ? scheme.onSurface
        : scheme.onSecondaryContainer;
    final headerColor = widget.playlistStyle || widget.albumStyle
        ? _playlistPageBackground(scheme)
        : widget.likedStyle
        ? scheme.surfaceContainerLow
        : detailContentColor(scheme);
    final listBackground = headerColor;
    return m3e_core.M3EPullToRefreshIndicator(
      onRefresh: _refreshTracks,
      onError: (Object error, StackTrace stack) {
        _showUndoSnack('刷新失败：$error');
      },
      style: m3e_core.M3EPullToRefreshStyle(
        containerColor: scheme.surfaceContainerHigh,
        indicatorColor: scheme.primary,
      ),
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          if (widget.likedStyle)
            SliverToBoxAdapter(
              child: _LikedHeader(
                title: widget.title,
                creatorName: widget.creatorName ?? '网易云用户',
                creatorAvatarUrl: widget.creatorAvatarUrl,
                onCreatorTap: widget.onCreatorTap,
                trackCount: widget.trackCount ?? items.length,
                playCount: widget.playCount ?? 0,
                scheme: scheme,
              ),
            )
          else if (widget.playlistStyle) ...<Widget>[
            SliverToBoxAdapter(
              child: _buildPlaylistSummaryHeader(
                baseTheme,
                scheme,
                items.length,
                headerColor,
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _PlaylistActionsHeaderDelegate(
                extent: _selectionMode ? 184 : 72,
                child: _buildPlaylistActionsHeader(baseTheme, scheme),
              ),
            ),
          ] else if (widget.albumStyle) ...<Widget>[
            SliverToBoxAdapter(
              child: _buildAlbumSummaryHeader(
                baseTheme,
                scheme,
                items.length,
                headerColor,
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _PlaylistActionsHeaderDelegate(
                extent: _selectionMode ? 184 : 72,
                child: _buildAlbumActionsHeader(baseTheme, scheme),
              ),
            ),
          ] else ...[
            SliverToBoxAdapter(
              child: _OnlineDetailHero(coverUrl: widget.coverUrl),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  children: <Widget>[
                    Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: baseTheme.typeScale.headlineMedium.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                    if (widget.showCreatorHeader) ...<Widget>[
                      const SizedBox(height: AppSpacing.sm),
                      _OnlineCreatorRow(
                        name: widget.creatorName ?? '网易云用户',
                        avatarUrl: widget.creatorAvatarUrl,
                        onTap: widget.onCreatorTap,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _OnlineStatsRow(
                        trackCount: (widget.trackCount ?? 0) > 0
                            ? widget.trackCount!
                            : items.length,
                        playCount: widget.playCount ?? 0,
                      ),
                    ] else if ((widget.artistName ?? '')
                        .trim()
                        .isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        widget.artistName!.trim(),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: baseTheme.typeScale.bodyLarge.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if ((widget.releaseDate ?? '')
                          .trim()
                          .isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          '发行时间 ${widget.releaseDate!.trim()}',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: baseTheme.typeScale.bodySmall.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ] else if (widget.subtitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        widget.subtitle,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: baseTheme.typeScale.bodyLarge.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    if (widget.playlistStyle)
                      _PlaylistHeaderActions(
                        selectionMode: _selectionMode,
                        allSelected: _allTracksSelected,
                        selectedCount: _selectedTrackIds.length,
                        isFavorite: widget.isFavorite,
                        onFavorite: widget.onFavorite,
                        onPlayAll: _playAll,
                        onDownload: _showDownloadUnavailable,
                        onStartSelection: _startSelectionMode,
                        onSelectAll: () => unawaited(_toggleSelectAll()),
                        onDone: _finishSelection,
                        selectionActionRow: _selectionMode
                            ? _buildSelectionActionRow(scheme)
                            : null,
                      )
                    else
                      _OnlinePlaybackControls(
                        isPlaying: isCurrent && isPlaying,
                        isFavorite: widget.isFavorite,
                        onFavorite: widget.onFavorite,
                        onShuffle: onShuffle,
                        onPlayPause: onPlayPause,
                      ),
                    if (widget.infoTitle != null ||
                        widget.infoText != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.md),
                      _OnlineInfoBox(
                        title: widget.infoTitle,
                        text: widget.infoText ?? '',
                        onTap: widget.onInfoTap,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: ColoredBox(
              color: listBackground,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  children: <Widget>[
                    if (widget.albumStyle)
                      ..._buildAlbumTrackRows(
                        items: items,
                        allItems: allItems,
                        baseTheme: baseTheme,
                        scheme: scheme,
                        listColor: listColor,
                        listForeground: listForeground,
                        likedIds: likedIds,
                        trackSource: trackSource,
                        selectionMode: _selectionMode,
                      )
                    else
                      for (var index = 0; index < items.length; index++)
                        if (_selectionMode && widget.playlistStyle)
                          _buildSelectableTrackRow(
                            track: items[index],
                            baseTheme: baseTheme,
                            scheme: scheme,
                            listColor: listColor,
                            listForeground: listForeground,
                          )
                        else
                          m3e_core.M3EDismissibleCardColumn(
                            itemCount: 1,
                            onTap: (_) => ref
                                .read(playerProvider.notifier)
                                .load(items, index, source: trackSource),
                            onDismiss: (_, DismissDirection direction) =>
                                _handleTrackDismiss(
                                  allItems.indexOf(items[index]),
                                  direction,
                                ),
                            style: _trackSwipeStyle(
                              scheme,
                              listColor,
                              listForeground,
                              isLiked: _isTrackLiked(items[index].id, likedIds),
                            ),
                            itemBuilder: (BuildContext context, int _) {
                              final track = items[index];
                              return GestureDetector(
                                onLongPress: () => _copyTrackName(track),
                                child: m3e_core.M3EListItem(
                                  minHeight: 60,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 4,
                                  ),
                                  leading: OnlineCover(
                                    url: track.coverId,
                                    size: 52,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  headline: Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  supportingText: Text(
                                    track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  headlineStyle: baseTheme.typeScale.bodyMedium
                                      .copyWith(color: listForeground),
                                  supportingTextStyle: baseTheme
                                      .typeScale
                                      .bodySmall
                                      .copyWith(
                                        color: listForeground.withValues(
                                          alpha: 0.9,
                                        ),
                                      ),
                                ),
                              );
                            },
                          ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: ColoredBox(
              color: listBackground,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + bottomInset),
                child: _buildFooter(baseTheme, scheme),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool get _canFavorite =>
      widget.source == 'netease' || widget.source == 'qq';

  bool get _canModifyPlaylist =>
      (widget.source == 'netease' || widget.source == 'qq') &&
      widget.origin == OnlinePlaylistOrigin.created &&
      (widget.playlistId?.isNotEmpty ?? false);

  Future<bool> _handleTrackDismiss(
    int index,
    DismissDirection direction,
  ) async {
    if (index < 0 || index >= _items.length) return false;
    final track = _items[index];

    if (direction == DismissDirection.startToEnd) {
      final likedIds = await ref.read(onlineLikedSongIdsProvider.future);
      final wasLiked = _isTrackLiked(track.id, likedIds);
      await _setTrackFavorite(track, liked: !wasLiked);
      return false;
    }

    if (!_canModifyPlaylist) {
      _showUndoSnack('只有创建的歌单支持移除歌曲');
      return false;
    }

    try {
      await ref
          .read(onlineActionsProvider)
          .setOnlinePlaylistTrack(
            source: widget.source,
            playlistId: widget.playlistId!,
            trackId: track.id,
            add: false,
          );
      if (!mounted) return false;
      setState(() => _items.removeAt(index));
      _showUndoSnack(
        '已从歌单移除《${track.title}》',
        onUndo: () => _restoreTrack(track, index),
      );
      return true;
    } catch (error) {
      if (mounted) _showUndoSnack('移除失败：$error');
      return false;
    }
  }

  String _favoriteTrackId(String trackId) {
    final prefix = '${widget.source}:';
    return trackId.startsWith(prefix)
        ? trackId.substring(prefix.length)
        : trackId;
  }

  bool _isTrackLiked(String trackId, Set<String> likedIds) {
    final favoriteId = _favoriteTrackId(trackId);
    return _favoriteOverrides[favoriteId] ?? likedIds.contains(favoriteId);
  }

  Future<void> _setTrackFavorite(
    rust.UiTrack track, {
    required bool liked,
    bool allowUndo = true,
  }) async {
    if (!_canFavorite) return;
    try {
      final favoriteId = _favoriteTrackId(track.id);
      await ref
          .read(libraryFavoriteActionsProvider)
          .setOnlineSong(
        source: widget.source,
        trackId: favoriteId,
        liked: liked,
      );
      if (!mounted) return;
      setState(() => _favoriteOverrides[favoriteId] = liked);
      if (allowUndo) {
        _showUndoSnack(
          liked ? '已喜欢《${track.title}》' : '已取消喜欢《${track.title}》',
          onUndo: () async {
            await _setTrackFavorite(track, liked: !liked, allowUndo: false);
            if (mounted) {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            }
          },
        );
      }
    } catch (error) {
      if (mounted) _showUndoSnack('更新喜欢失败：$error');
    }
  }

  Future<void> _restoreTrack(rust.UiTrack track, int index) async {
    if (!_canModifyPlaylist) return;
    try {
      await ref
          .read(onlineActionsProvider)
          .setOnlinePlaylistTrack(
            source: widget.source,
            playlistId: widget.playlistId!,
            trackId: track.id,
            add: true,
          );
      if (!mounted) return;
      setState(() {
        if (!_items.any((item) => item.id == track.id)) {
          _items.insert(index.clamp(0, _items.length), track);
        }
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    } catch (error) {
      if (mounted) _showUndoSnack('撤销失败：$error');
    }
  }

  void _showUndoSnack(String message, {Future<void> Function()? onUndo}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        persist: false,
        duration: const Duration(seconds: 5),
        action: onUndo == null
            ? null
            : SnackBarAction(
                label: '撤销',
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  unawaited(onUndo());
                },
              ),
      ),
    );
  }

  m3e_core.M3EDismissibleCardStyle _trackSwipeStyle(
    M3EColorScheme scheme,
    Color listColor,
    Color listForeground, {
    required bool isLiked,
  }) {
    final canFavorite = _canFavorite;
    return m3e_core.M3EDismissibleCardStyle(
      direction: canFavorite
          ? (_canModifyPlaylist
                ? DismissDirection.horizontal
                : DismissDirection.startToEnd)
          : DismissDirection.none,
      color: listColor,
      gap: 1,
      outerRadius: 20,
      innerRadius: 20,
      elevation: 0,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 1,
      ),
      autoExecutePrimaryOnFullSwipe: false,
      actions: canFavorite
          ? <m3e_core.M3ESwipeAction>[
              m3e_core.M3ESwipeAction(
                icon: Icon(
                  isLiked ? M3EIcons.favorite : M3EIcons.favorite_border,
                ),
                label: Text(isLiked ? '取消喜欢' : '喜欢'),
                isPrimary: true,
                dismissOnTap: true,
                backgroundColor: scheme.tertiaryContainer,
                foregroundColor: scheme.onTertiaryContainer,
              ),
            ]
          : null,
      secondaryActions: _canModifyPlaylist
          ? <m3e_core.M3ESwipeAction>[
              m3e_core.M3ESwipeAction(
                icon: const Icon(M3EIcons.delete_outline),
                label: const Text('从歌单移除'),
                isPrimary: true,
                dismissOnTap: true,
                backgroundColor: scheme.errorContainer,
                foregroundColor: scheme.onErrorContainer,
              ),
            ]
          : null,
      splashColor: listForeground.withValues(alpha: 0.12),
    );
  }

  Widget _buildSelectableTrackRow({
    required rust.UiTrack track,
    required M3EThemeData baseTheme,
    required M3EColorScheme scheme,
    required Color listColor,
    required Color listForeground,
  }) {
    final selected = _selectedTrackIds.contains(track.id);
    final foreground = selected ? scheme.onPrimaryContainer : listForeground;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 1,
      ),
      child: M3ECard(
        variant: M3ECardVariant.filled,
        color: selected ? scheme.primaryContainer : listColor,
        borderRadius: BorderRadius.circular(20),
        padding: EdgeInsets.zero,
        onPressed: () => _toggleTrackSelection(track.id),
        child: m3e_core.M3EListItem(
          minHeight: 60,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 4,
          ),
          leading: OnlineCover(
            url: track.coverId,
            size: 52,
            borderRadius: BorderRadius.circular(20),
          ),
          headline: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          supportingText: Text(
            track.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          headlineStyle: baseTheme.typeScale.bodyMedium.copyWith(
            color: foreground,
          ),
          supportingTextStyle: baseTheme.typeScale.bodySmall.copyWith(
            color: foreground.withValues(alpha: 0.9),
          ),
          trailing: M3ECheckbox(
            value: selected,
            focusable: false,
            onChanged: (_) => _toggleTrackSelection(track.id),
          ),
        ),
      ),
    );
  }

  Color _playlistPageBackground(M3EColorScheme scheme) =>
      _onlineDetailBackground(scheme);

  Widget _buildPlaylistSummaryHeader(
    M3EThemeData baseTheme,
    M3EColorScheme scheme,
    int itemCount,
    Color headerColor,
  ) {
    const topInset = AppSpacing.lg;
    final coverSize = MediaQuery.sizeOf(context).width < 380 ? 164.0 : 188.0;
    final isCreated = widget.origin == OnlinePlaylistOrigin.created;
    final count = (widget.trackCount ?? 0) > 0 ? widget.trackCount! : itemCount;
    final playCount = widget.playCount ?? 0;
    final stats = playCount > 0 ? '$count 首歌曲 · $playCount 次播放' : '$count 首歌曲';

    return ColoredBox(
      color: headerColor,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppLayout.pageGutter,
          topInset + AppSpacing.lg,
          AppLayout.pageGutter,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: M3EShapeContainer.cookie12Sided(
                width: coverSize,
                height: coverSize,
                child: OnlineCover(
                  url: widget.coverUrl,
                  size: coverSize,
                  borderRadius: BorderRadius.zero,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              widget.title,
              textAlign: TextAlign.left,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: baseTheme.typeScale.headlineLarge.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: _LikedCreatorRow(
                    name: widget.creatorName ?? '网易云用户',
                    avatarUrl: widget.creatorAvatarUrl,
                    onTap: widget.onCreatorTap,
                  ),
                ),
                if (widget.origin != OnlinePlaylistOrigin.unknown) ...<Widget>[
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                    child: Text(
                      widget.ownedByViewer
                          ? (isCreated ? '我创建的' : '已收藏')
                          : (isCreated ? 'TA 创建的' : 'TA 收藏的'),
                      style: baseTheme.typeScale.labelSmall.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              stats,
              style: baseTheme.typeScale.bodyMedium.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (widget.infoTitle != null ||
                widget.infoText != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              _OnlineInfoBox(
                title: widget.infoTitle,
                text: widget.infoText ?? '',
                onTap: widget.onInfoTap,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlaylistActionsHeader(
    M3EThemeData baseTheme,
    M3EColorScheme scheme,
  ) {
    return ColoredBox(
      color: _playlistPageBackground(scheme),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.pageGutter,
          vertical: AppSpacing.sm,
        ),
        child: _PlaylistHeaderActions(
          selectionMode: _selectionMode,
          allSelected: _allTracksSelected,
          selectedCount: _selectedTrackIds.length,
          isFavorite: widget.isFavorite,
          onFavorite: widget.onFavorite,
          onPlayAll: _playAll,
          onDownload: _showDownloadUnavailable,
          onStartSelection: _startSelectionMode,
          onSelectAll: () => unawaited(_toggleSelectAll()),
          onDone: _finishSelection,
          selectionActionRow: _selectionMode
              ? _buildSelectionActionRow(scheme)
              : null,
        ),
      ),
    );
  }

  Widget _buildAlbumSummaryHeader(
    M3EThemeData baseTheme,
    M3EColorScheme scheme,
    int itemCount,
    Color headerColor,
  ) {
    final artist = (widget.artistName ?? '').trim();
    final release = (widget.releaseDate ?? '').trim();
    final company = (widget.companyName ?? '').trim();
    final count = (widget.trackCount ?? 0) > 0 ? widget.trackCount! : itemCount;
    final meta = <String>[
      if (release.isNotEmpty) release,
      if (company.isNotEmpty) company,
      '$count 首歌曲',
    ].join(' · ');
    final coverSize = MediaQuery.sizeOf(context).width < 380 ? 164.0 : 188.0;

    return ColoredBox(
      color: headerColor,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppLayout.pageGutter,
          AppSpacing.lg,
          AppLayout.pageGutter,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: M3EShapeContainer.cookie12Sided(
                width: coverSize,
                height: coverSize,
                child: OnlineCover(
                  url: widget.coverUrl,
                  size: coverSize,
                  borderRadius: BorderRadius.zero,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              widget.title,
              textAlign: TextAlign.left,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: baseTheme.typeScale.headlineLarge.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (artist.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _AlbumArtistRow(
                      name: artist,
                      avatarUrls: widget.artistAvatarUrls.isNotEmpty
                          ? widget.artistAvatarUrls
                          : <String?>[widget.artistAvatarUrl],
                      onTap: widget.onArtistTap,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadii.full),
                    ),
                    child: Text(
                      widget.isFavorite ? '已收藏' : '专辑',
                      style: baseTheme.typeScale.labelSmall.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.xxs),
            Text(
              meta,
              textAlign: TextAlign.left,
              style: baseTheme.typeScale.bodyMedium.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (widget.infoTitle != null ||
                widget.infoText != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              _OnlineInfoBox(
                title: widget.infoTitle,
                text: widget.infoText ?? '',
                onTap: widget.onInfoTap,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAlbumActionsHeader(
    M3EThemeData baseTheme,
    M3EColorScheme scheme,
  ) {
    return ColoredBox(
      color: _playlistPageBackground(scheme),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppLayout.pageGutter,
          vertical: AppSpacing.sm,
        ),
        child: _PlaylistHeaderActions(
          selectionMode: _selectionMode,
          allSelected: _allTracksSelected,
          selectedCount: _selectedTrackIds.length,
          isFavorite: widget.isFavorite,
          onFavorite: widget.onFavorite,
          onPlayAll: _playAll,
          onDownload: _showDownloadUnavailable,
          onStartSelection: _startSelectionMode,
          onSelectAll: () => unawaited(_toggleSelectAll()),
          onDone: _finishSelection,
          selectionActionRow: _selectionMode
              ? _buildSelectionActionRow(scheme)
              : null,
          favoriteLabel: '收藏专辑',
          unfavoriteLabel: '取消收藏专辑',
        ),
      ),
    );
  }

  List<Widget> _buildAlbumTrackRows({
    required List<rust.UiTrack> items,
    required List<rust.UiTrack> allItems,
    required M3EThemeData baseTheme,
    required M3EColorScheme scheme,
    required Color listColor,
    required Color listForeground,
    required Set<String> likedIds,
    required String trackSource,
    required bool selectionMode,
  }) {
    final groups = <int, List<(int, rust.UiTrack)>>{};
    for (var index = 0; index < items.length; index++) {
      final track = items[index];
      groups.putIfAbsent(track.discNumber ?? 1, () => []).add((index, track));
    }
    final multipleDiscs = groups.length > 1;
    final rows = <Widget>[];
    for (final entry in groups.entries) {
      if (multipleDiscs) {
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppLayout.pageGutter,
              AppSpacing.md,
              AppLayout.pageGutter,
              AppSpacing.xs,
            ),
            child: Text(
              'Disc ${entry.key}',
              style: baseTheme.typeScale.titleSmall.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }
      for (final (index, track) in entry.value) {
        if (selectionMode) {
          rows.add(
            _buildSelectableTrackRow(
              track: track,
              baseTheme: baseTheme,
              scheme: scheme,
              listColor: listColor,
              listForeground: listForeground,
            ),
          );
          continue;
        }
        rows.add(
          m3e_core.M3EDismissibleCardColumn(
            itemCount: 1,
            onTap: (_) => ref
                .read(playerProvider.notifier)
                .load(items, index, source: trackSource),
            onDismiss: (_, DismissDirection direction) =>
                _handleTrackDismiss(index, direction),
            style: _trackSwipeStyle(
              scheme,
              listColor,
              listForeground,
              isLiked: _isTrackLiked(track.id, likedIds),
            ),
            itemBuilder: (BuildContext context, int _) {
              return GestureDetector(
                onLongPress: () => _copyTrackName(track),
                child: m3e_core.M3EListItem(
                  minHeight: 60,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  leading: OnlineCover(
                    url: track.coverId,
                    size: 52,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  headline: Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  supportingText: Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: track.trackNumber == null
                      ? null
                      : Text(
                          track.trackNumber!.toString().padLeft(2, '0'),
                          style: baseTheme.typeScale.bodySmall.copyWith(
                            color: listForeground.withValues(alpha: 0.8),
                          ),
                        ),
                  headlineStyle: baseTheme.typeScale.bodyMedium.copyWith(
                    color: listForeground,
                  ),
                  supportingTextStyle: baseTheme.typeScale.bodySmall.copyWith(
                    color: listForeground.withValues(alpha: 0.9),
                  ),
                ),
              );
            },
          ),
        );
      }
    }
    return rows;
  }

  Widget _buildSelectionActionRow(M3EColorScheme scheme) {
    final enabled = _selectedTrackIds.isNotEmpty;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          M3EButton.icon(
            onPressed: enabled ? _insertSelectedNext : null,
            icon: const Icon(M3EIcons.play_arrow),
            label: const Text('下一首播放'),
            style: M3EButtonStyle.filled,
            shape: M3EButtonShape.square,
          ),
          const SizedBox(width: AppSpacing.sm),
          M3EButton.icon(
            onPressed: enabled ? _choosePlaylistTarget : null,
            icon: const Icon(M3EIcons.playlist_add),
            label: const Text('收藏到歌单'),
            style: M3EButtonStyle.tonal,
            shape: M3EButtonShape.square,
          ),
          const SizedBox(width: AppSpacing.sm),
          M3EButton.icon(
            onPressed: _showDownloadUnavailable,
            icon: const Icon(M3EIcons.download),
            label: const Text('下载'),
            style: M3EButtonStyle.tonal,
            shape: M3EButtonShape.square,
          ),
          if (_canModifyPlaylist) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            M3EButton.icon(
              onPressed: enabled ? _deleteSelectedTracks : null,
              icon: const Icon(M3EIcons.delete_outline),
              label: const Text('删除'),
              style: M3EButtonStyle.tonal,
              shape: M3EButtonShape.square,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFooter(M3EThemeData baseTheme, M3EColorScheme scheme) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: SizedBox.square(
            dimension: 24,
            child: M3ELoadingIndicator(
              variant: M3ELoadingIndicatorVariant.contained,
              size: 24,
            ),
          ),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: TextButton(
          onPressed: _loadMore,
          child: const Text('加载更多失败，点击重试'),
        ),
      );
    }
    if (!_hasMore) {
      return Center(
        child: Text(
          '已加载全部',
          style: baseTheme.typeScale.bodySmall.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return const SizedBox(height: 40);
  }
}

class _PlaylistActionsHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _PlaylistActionsHeaderDelegate({
    required this.extent,
    required this.child,
  });

  final double extent;
  final Widget child;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(height: extent, child: child);
  }

  @override
  bool shouldRebuild(_PlaylistActionsHeaderDelegate oldDelegate) {
    return oldDelegate.extent != extent || oldDelegate.child != child;
  }
}

/// “我喜欢的音乐”的专属顶部，不跟普通歌单共用大封面。
class _LikedHeader extends StatelessWidget {
  const _LikedHeader({
    required this.title,
    required this.creatorName,
    required this.creatorAvatarUrl,
    required this.onCreatorTap,
    required this.trackCount,
    required this.playCount,
    required this.scheme,
  });

  final String title;
  final String creatorName;
  final String? creatorAvatarUrl;
  final VoidCallback? onCreatorTap;
  final int trackCount;
  final int playCount;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final topInset = MediaQuery.paddingOf(context).top + kToolbarHeight;
    final stats = <String>[
      '$trackCount 首歌曲',
      if (playCount > 0) '$playCount 次播放',
    ].join(' · ');

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        topInset + AppSpacing.md,
        AppLayout.pageGutter,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          M3EShapeContainer.cookie12Sided(
            width: 88,
            height: 88,
            color: scheme.primary,
            child: Icon(M3EIcons.favorite, size: 44, color: scheme.onPrimary),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.typeScale.headlineLarge.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _LikedCreatorRow(
            name: creatorName,
            avatarUrl: creatorAvatarUrl,
            onTap: onCreatorTap,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            stats,
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlbumArtistRow extends StatelessWidget {
  const _AlbumArtistRow({
    required this.name,
    required this.avatarUrls,
    required this.onTap,
  });

  final String name;
  final List<String?> avatarUrls;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.full),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _AlbumArtistAvatars(urls: avatarUrls),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.titleSmall.copyWith(
                  color: scheme.onSurface,
                ),
              ),
            ),
            if (onTap != null) ...<Widget>[
              const SizedBox(width: AppSpacing.xxs),
              Icon(
                M3EIcons.chevron_right,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AlbumArtistAvatars extends StatelessWidget {
  const _AlbumArtistAvatars({required this.urls});

  final List<String?> urls;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    final avatars = urls
        .where((url) => url?.trim().isNotEmpty == true)
        .toList();
    if (avatars.isEmpty) avatars.add(null);
    final visible = avatars.take(5).toList(growable: false);
    const size = 28.0;
    const step = 18.0;
    final width = size + (visible.length - 1) * step;
    return SizedBox(
      width: width,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          for (var index = 0; index < visible.length; index++)
            Positioned(
              left: index * step,
              top: 0,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.surface, width: 2),
                ),
                child: ClipOval(
                  child: OnlineCover(
                    url: visible[index],
                    size: size,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LikedCreatorRow extends StatelessWidget {
  const _LikedCreatorRow({
    required this.name,
    required this.avatarUrl,
    required this.onTap,
  });

  final String name;
  final String? avatarUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              M3EShapeContainer.circle(
                width: 28,
                height: 28,
                child: OnlineCover(url: avatarUrl, size: 28),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.titleSmall.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Icon(
                M3EIcons.chevron_right,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnlineCreatorRow extends StatelessWidget {
  const _OnlineCreatorRow({required this.name, this.avatarUrl, this.onTap});

  final String name;
  final String? avatarUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xxs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              M3EShapeContainer.circle(
                width: 32,
                height: 32,
                child: OnlineCover(url: avatarUrl, size: 32),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.titleSmall.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Icon(
                M3EIcons.chevron_right,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnlineStatsRow extends StatelessWidget {
  const _OnlineStatsRow({required this.trackCount, required this.playCount});

  final int trackCount;
  final int playCount;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.typeScale.bodyMedium.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text('$trackCount 首', style: style),
          const SizedBox(width: AppSpacing.md),
          Icon(M3EIcons.play_arrow, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.xxs),
          Text('$playCount', style: style),
        ],
      ),
    );
  }
}

class _OnlinePlaybackControls extends StatelessWidget {
  const _OnlinePlaybackControls({
    required this.isPlaying,
    required this.onShuffle,
    required this.onPlayPause,
    this.isFavorite = false,
    this.onFavorite,
  });

  final bool isPlaying;
  final VoidCallback onShuffle;
  final VoidCallback onPlayPause;
  final bool isFavorite;
  final VoidCallback? onFavorite;

  @override
  Widget build(BuildContext context) {
    const double capsuleWidth = 88;
    const double capsuleHeight = 56;
    const double cookieSize = 56;
    const double gap = 16;
    return SizedBox(
      width: double.infinity,
      height: 64,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double capsuleLeft =
              constraints.maxWidth / 2 - capsuleWidth / 2;
          final double cookieLeft = capsuleLeft - gap - cookieSize;
          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Align(
                alignment: Alignment.center,
                child: M3EButton(
                  onPressed: onPlayPause,
                  style: M3EButtonStyle.filled,
                  shape: M3EButtonShape.round,
                  tooltip: isPlaying ? '暂停' : '播放',
                  semanticLabel: isPlaying ? '暂停' : '播放',
                  decoration: const M3EButtonDecoration(
                    minimumSize: Size(capsuleWidth, capsuleHeight),
                    fixedSize: Size(capsuleWidth, capsuleHeight),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  child: Icon(
                    isPlaying ? M3EIcons.pause : M3EIcons.play_arrow,
                    size: 28,
                  ),
                ),
              ),
              Positioned(
                left: math.max(0, cookieLeft),
                top: (64 - cookieSize) / 2,
                child: _CookieShuffleButton(onPressed: onShuffle),
              ),
              if (onFavorite != null)
                Positioned(
                  left: capsuleLeft + capsuleWidth + gap,
                  top: (64 - cookieSize) / 2,
                  child: _VerySunnyFavoriteButton(
                    isFavorite: isFavorite,
                    onPressed: onFavorite!,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PlaylistHeaderActions extends StatelessWidget {
  const _PlaylistHeaderActions({
    required this.selectionMode,
    required this.allSelected,
    required this.selectedCount,
    required this.isFavorite,
    required this.onFavorite,
    required this.onPlayAll,
    required this.onDownload,
    required this.onStartSelection,
    required this.onSelectAll,
    required this.onDone,
    this.selectionActionRow,
    this.favoriteLabel = '收藏歌单',
    this.unfavoriteLabel = '取消收藏歌单',
  });

  final bool selectionMode;
  final bool allSelected;
  final int selectedCount;
  final bool isFavorite;
  final VoidCallback? onFavorite;
  final VoidCallback onPlayAll;
  final VoidCallback onDownload;
  final VoidCallback onStartSelection;
  final VoidCallback onSelectAll;
  final VoidCallback onDone;
  final Widget? selectionActionRow;
  final String favoriteLabel;
  final String unfavoriteLabel;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final callbacks = <VoidCallback>[];
    final actions = <M3EButtonGroupAction>[];

    ButtonLayerBuilder cookieBackground(M3EShapeKind kind, Color color) {
      return (BuildContext context, Set<WidgetState> states, Widget? child) {
        return M3EShapeContainer(
          kind: kind,
          color: color,
          child: child ?? const SizedBox.expand(),
        );
      };
    }

    if (onFavorite != null) {
      callbacks.add(onFavorite!);
      actions.add(
        M3EButtonGroupAction(
          icon: Icon(
            isFavorite ? M3EIcons.favorite : M3EIcons.favorite_border,
            size: 20,
          ),
          tooltip: isFavorite ? unfavoriteLabel : favoriteLabel,
          semanticLabel: isFavorite ? unfavoriteLabel : favoriteLabel,
          decoration: M3EButtonDecoration(
            borderRadius: 0,
            hoveredRadius: 0,
            pressedRadius: 0,
            backgroundColor: const WidgetStatePropertyAll<Color?>(
              Colors.transparent,
            ),
            foregroundColor: WidgetStatePropertyAll<Color?>(
              scheme.onSecondaryContainer,
            ),
            elevation: const WidgetStatePropertyAll<double?>(0),
            shadowColor: const WidgetStatePropertyAll<Color?>(
              Colors.transparent,
            ),
            backgroundBuilder: cookieBackground(
              M3EShapeKind.cookie4Sided,
              scheme.secondaryContainer,
            ),
          ),
        ),
      );
    }

    callbacks.add(onPlayAll);
    actions.add(
      M3EButtonGroupAction(
        icon: const Icon(M3EIcons.play_arrow, size: 20),
        label: const Text('播放全部'),
        decoration: const M3EButtonDecoration(
          borderRadius: 28,
          hoveredRadius: 28,
          pressedRadius: 28,
          elevation: WidgetStatePropertyAll<double?>(0),
          shadowColor: WidgetStatePropertyAll<Color?>(Colors.transparent),
        ),
      ),
    );

    callbacks.add(onDownload);
    actions.add(
      M3EButtonGroupAction(
        icon: const Icon(M3EIcons.download, size: 20),
        tooltip: '下载',
        semanticLabel: '下载',
        decoration: M3EButtonDecoration(
          borderRadius: 0,
          hoveredRadius: 0,
          pressedRadius: 0,
          backgroundColor: const WidgetStatePropertyAll<Color?>(
            Colors.transparent,
          ),
          foregroundColor: WidgetStatePropertyAll<Color?>(
            scheme.onSecondaryContainer,
          ),
          elevation: const WidgetStatePropertyAll<double?>(0),
          shadowColor: const WidgetStatePropertyAll<Color?>(Colors.transparent),
          backgroundBuilder: cookieBackground(
            M3EShapeKind.cookie12Sided,
            scheme.secondaryContainer,
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: M3EButtonGroup(
                type: M3EButtonGroupType.standard,
                direction: Axis.horizontal,
                shape: M3EButtonShape.square,
                size: M3EButtonSize.md,
                style: M3EButtonStyle.filled,
                neighborSquish: true,
                expandedRatio: 0.15,
                overflow: M3EButtonGroupOverflow.scroll,
                decoration: const M3EButtonDecoration(
                  elevation: WidgetStatePropertyAll<double?>(0),
                  shadowColor: WidgetStatePropertyAll<Color?>(
                    Colors.transparent,
                  ),
                ),
                actions: actions,
                onSelectedIndexChanged: (int? index) {
                  if (index == null || index < 0 || index >= callbacks.length) {
                    return;
                  }
                  callbacks[index]();
                },
              ),
            ),
            if (!selectionMode) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              M3EButton(
                onPressed: onStartSelection,
                style: M3EButtonStyle.tonal,
                shape: M3EButtonShape.round,
                size: M3EButtonSize.md,
                tooltip: '全选',
                semanticLabel: '全选',
                decoration: const M3EButtonDecoration(
                  minimumSize: Size(64, 56),
                  fixedSize: Size(64, 56),
                  padding: EdgeInsets.zero,
                ),
                child: const Icon(M3EIcons.checklist, size: 20),
              ),
            ],
          ],
        ),
        if (selectionMode) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              M3ECheckbox(value: allSelected, onChanged: (_) => onSelectAll()),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '全选',
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              if (selectedCount > 0) ...<Widget>[
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '已选 $selectedCount 首',
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const Spacer(),
              M3EButton(
                onPressed: onDone,
                style: M3EButtonStyle.filled,
                shape: M3EButtonShape.square,
                child: const Text('完成'),
              ),
            ],
          ),
          if (selectionActionRow != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            selectionActionRow!,
          ],
        ],
      ],
    );
  }
}

class _CookieShuffleButton extends StatelessWidget {
  const _CookieShuffleButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: '随机播放',
      child: M3EShapeContainer.cookie4Sided(
        width: 56,
        height: 56,
        color: scheme.secondaryContainer,
        child: InkWell(
          onTap: onPressed,
          child: Center(
            child: Icon(
              M3EIcons.shuffle,
              size: 24,
              color: scheme.onSecondaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}

class _VerySunnyFavoriteButton extends StatelessWidget {
  const _VerySunnyFavoriteButton({
    required this.isFavorite,
    required this.onPressed,
  });

  final bool isFavorite;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: isFavorite ? '取消收藏' : '收藏',
      child: M3EShapeContainer.verySunny(
        width: 56,
        height: 56,
        color: scheme.secondaryContainer,
        child: InkWell(
          onTap: onPressed,
          child: Center(
            child: Icon(
              isFavorite ? M3EIcons.favorite : M3EIcons.favorite_border,
              size: 24,
              color: scheme.onSecondaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}

class _OnlineInfoBox extends StatelessWidget {
  const _OnlineInfoBox({
    required this.title,
    required this.text,
    required this.onTap,
  });

  final String? title;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final heading = title?.trim() ?? '';
    final body = text.trim().isEmpty ? '来说说创建歌单的理由吧~' : text.trim();
    return Material(
      color: scheme.secondaryContainer.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (heading.isNotEmpty) ...<Widget>[
                      Text(
                        heading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.titleSmall.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                    ],
                    Text(
                      body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.bodySmall.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                M3EIcons.chevron_right,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _onlineDetailBackground(M3EColorScheme scheme) {
  return Color.alphaBlend(
    scheme.secondaryContainer.withValues(alpha: 0.20),
    scheme.surfaceContainerLow,
  );
}

M3EColorScheme _onlineCoverColorScheme(
  WidgetRef ref,
  M3EThemeData baseTheme,
  String? coverUrl,
) {
  final coverColor = coverUrl == null || coverUrl.trim().isEmpty
      ? null
      : ref.watch(onlineCoverColorProvider(coverUrl)).value;
  if (coverColor == null) return baseTheme.colorScheme;
  final paletteStyle = ref.watch(colorPaletteStyleProvider);
  final intensity = ref.watch(appThemeIntensityProvider);
  final amoled = ref.watch(amoledThemeProvider);
  final themed = MaterialYouColorScheme.fromSeed(
    coverColor,
    brightness: baseTheme.colorScheme.brightness,
    variant:
        paletteStyle.variant ??
        MaterialYouColorScheme.artworkVariantForSeed(coverColor),
    contrastLevel: intensity.contrastLevel,
    chromaMultiplier: intensity.chromaMultiplier,
  );
  final expressive = MaterialYouColorScheme.expressiveSurfaces(themed);
  return amoled
      ? MaterialYouColorScheme.amoledSurfaces(expressive)
      : expressive;
}

class _OnlineInfoScaffold extends ConsumerWidget {
  const _OnlineInfoScaffold({
    required this.title,
    required this.coverUrl,
    required this.bodyBuilder,
  });

  final String title;
  final String? coverUrl;
  final Widget Function(
    BuildContext context,
    M3EThemeData theme,
    M3EColorScheme scheme,
  )
  bodyBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final baseTheme = M3ETheme.of(context);
    final scheme = _onlineCoverColorScheme(ref, baseTheme, coverUrl);
    final background = _onlineDetailBackground(scheme);
    return M3ETheme(
      data: AppTheme.withDetailTextEmphasis(baseTheme.withColorScheme(scheme)),
      child: Builder(
        builder: (BuildContext context) {
          final theme = M3ETheme.of(context);
          return Scaffold(
            backgroundColor: background,
            appBar: AppPageBar.settings(
              title: title,
              backgroundColor: background,
            ),
            body: bodyBuilder(context, theme, scheme),
          );
        },
      ),
    );
  }
}

class _OnlineInfoPage extends ConsumerWidget {
  const _OnlineInfoPage({
    required this.title,
    required this.name,
    required this.coverUrl,
    required this.details,
    required this.description,
  });

  final String title;
  final String name;
  final String? coverUrl;
  final List<String> details;
  final String description;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _OnlineInfoScaffold(
      title: title,
      coverUrl: coverUrl,
      bodyBuilder:
          (BuildContext context, M3EThemeData theme, M3EColorScheme scheme) {
            final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
            final rows = details
                .map((line) {
                  final separator = line.indexOf('：');
                  if (separator <= 0 || separator == line.length - 1) {
                    return ('信息', line);
                  }
                  return (
                    line.substring(0, separator),
                    line.substring(separator + 1),
                  );
                })
                .toList(growable: false);

            return ListView(
              padding: EdgeInsets.fromLTRB(
                AppLayout.pageGutter,
                AppSpacing.md,
                AppLayout.pageGutter,
                AppSpacing.xxl + bottomInset,
              ),
              children: <Widget>[
                _AlbumInfoCard(
                  scheme: scheme,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      OnlineCover(
                        url: coverUrl,
                        size: 96,
                        borderRadius: BorderRadius.circular(AppRadii.lg),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.typeScale.headlineSmall.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (rows.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  _AlbumInfoCard(
                    scheme: scheme,
                    title: '基本信息',
                    child: Column(
                      children: <Widget>[
                        for (var index = 0; index < rows.length; index++) ...[
                          _AlbumInfoRow(
                            label: rows[index].$1,
                            value: rows[index].$2,
                            scheme: scheme,
                          ),
                          if (index < rows.length - 1)
                            Divider(
                              height: AppSpacing.md,
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.5,
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                _AlbumInfoCard(
                  scheme: scheme,
                  title: '歌单简介',
                  child: SelectableText(
                    description.trim().isEmpty ? '暂无简介' : description.trim(),
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            );
          },
    );
  }
}

class _OnlineAlbumInfoPage extends ConsumerWidget {
  const _OnlineAlbumInfoPage({required this.album});

  final rust_online.UiOnlineAlbum album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metadata = ref.watch(onlineAlbumMetaProvider(album.id));
    return _OnlineInfoScaffold(
      title: '专辑介绍',
      coverUrl: album.coverUrl,
      bodyBuilder:
          (
            BuildContext context,
            M3EThemeData theme,
            M3EColorScheme scheme,
          ) => metadata.when(
            data: (meta) {
              final artistNames = meta.artists
                  .map((item) => item.name.trim())
                  .where((name) => name.isNotEmpty)
                  .toList(growable: false);
              final artist = artistNames.isNotEmpty
                  ? artistNames.join(' / ')
                  : (meta.artist.trim().isNotEmpty
                        ? meta.artist.trim()
                        : (album.artist ?? '').trim());
              final name = meta.name.trim().isNotEmpty ? meta.name : album.name;
              final release = meta.publishTime > 0
                  ? _formatReleaseDate(meta.publishTime)
                  : '';
              final company = meta.company.trim();
              final description = meta.description.trim();
              final rows = <(String, String)>[
                ('专辑名', name),
                if (artist.isNotEmpty) ('歌手', artist),
                if (release.isNotEmpty) ('发行时间', release),
                if (company.isNotEmpty) ('唱片公司', company),
                if (album.trackCount > 0) ('歌曲数', '${album.trackCount} 首'),
                ('来源', onlineSourceLabel(album.source)),
              ];
              final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  AppLayout.pageGutter,
                  AppSpacing.md,
                  AppLayout.pageGutter,
                  AppSpacing.xxl + bottomInset,
                ),
                children: <Widget>[
                  _AlbumInfoCard(
                    scheme: scheme,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        OnlineCover(
                          url: meta.coverUrl ?? album.coverUrl,
                          size: 96,
                          borderRadius: BorderRadius.circular(AppRadii.lg),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                name,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: theme.typeScale.headlineSmall.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (artist.isNotEmpty) ...<Widget>[
                                const SizedBox(height: AppSpacing.xxs),
                                Text(
                                  artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.typeScale.bodyMedium.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _AlbumInfoCard(
                    scheme: scheme,
                    title: '基本信息',
                    child: Column(
                      children: <Widget>[
                        for (var index = 0; index < rows.length; index++) ...[
                          _AlbumInfoRow(
                            label: rows[index].$1,
                            value: rows[index].$2,
                            scheme: scheme,
                          ),
                          if (index < rows.length - 1)
                            Divider(
                              height: AppSpacing.md,
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.5,
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _AlbumInfoCard(
                    scheme: scheme,
                    title: '专辑介绍',
                    child: SelectableText(
                      description.isEmpty ? '暂无专辑介绍' : description,
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              );
            },
            loading: () => const Center(
              child: m3e_core.M3EContainedLoadingIndicator(
                width: 56,
                height: 56,
                shapes: <m3e_core.Shapes>[
                  m3e_core.Shapes.softBurst,
                  m3e_core.Shapes.pill,
                  m3e_core.Shapes.c4SidedCookie,
                ],
              ),
            ),
            error: (error, stackTrace) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '专辑介绍加载失败：$error',
                      textAlign: TextAlign.center,
                      style: theme.typeScale.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    M3EButton(
                      style: M3EButtonStyle.tonal,
                      onPressed: () =>
                          ref.invalidate(onlineAlbumMetaProvider(album.id)),
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

class _AlbumInfoCard extends StatelessWidget {
  const _AlbumInfoCard({required this.scheme, required this.child, this.title});

  final M3EColorScheme scheme;
  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (title != null && title!.trim().isNotEmpty) ...<Widget>[
            Text(
              title!,
              style: theme.typeScale.titleMedium.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          child,
        ],
      ),
    );
  }
}

class _AlbumInfoRow extends StatelessWidget {
  const _AlbumInfoRow({
    required this.label,
    required this.value,
    required this.scheme,
  });

  final String label;
  final String value;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 76,
          child: Text(
            label,
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            value,
            style: theme.typeScale.bodyMedium.copyWith(color: scheme.onSurface),
          ),
        ),
      ],
    );
  }
}

String _formatReleaseDate(int milliseconds) {
  final date = DateTime.fromMillisecondsSinceEpoch(milliseconds);
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)}';
}

class _OnlineDetailHero extends ConsumerWidget {
  const _OnlineDetailHero({required this.coverUrl});

  final String? coverUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final height = math.min(MediaQuery.sizeOf(context).width, 420.0);
    final imageConfig = ref.watch(onlineImageConfigProvider);
    final value = coverUrl?.trim() ?? '';
    final proxyUrl = value.isEmpty ? null : imageConfig.proxyUrl(value);
    final fallback = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          M3EIcons.music_note,
          size: 72,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Colors.white,
                Colors.white,
                Colors.white70,
                Colors.transparent,
              ],
              stops: <double>[0, 0.55, 0.78, 1],
            ).createShader(rect),
            child: proxyUrl == null
                ? fallback
                : Image.network(
                    proxyUrl,
                    headers: imageConfig.headers,
                    fit: BoxFit.cover,
                    cacheWidth: 900,
                    errorBuilder:
                        (
                          BuildContext context,
                          Object error,
                          StackTrace? stack,
                        ) {
                          return fallback;
                        },
                  ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0x59000000), Color(0x00000000)],
                stops: <double>[0, 0.32],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
