import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/providers/playback_backend_provider.dart';
import '../../../../core/services/window_service.dart';
import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/library/favorites_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/settings/spotify_preview_settings.dart';
import '../../../../features/settings/spotify_shortcuts_settings.dart';
import '../pages/spotify_settings_page.dart';
import '../widgets/spotify_cover.dart';
import '../widgets/spotify_shortcuts_dialog.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import 'mock_data.dart';
import 'mock_pages.dart';
import 'mock_real_adapter.dart';
import 'mock_widgets.dart';
import 'spotify_about_artist.dart';
import 'spotify_lyrics.dart';
import 'spotify_user_page.dart';

enum _MockRoute {
  home,
  search,
  collection,
  settings,
  more,
  mood,
  explore,
  downloads,
  transfer,
  lyrics,
  user,
}

enum _MockPanel { nowPlaying, queue }

Future<void> _showMockTrackMenu(
  BuildContext context,
  MockTrack track, {
  bool liked = false,
  bool downloaded = false,
  VoidCallback? onPlay,
  VoidCallback? onPlayNext,
  VoidCallback? onAddQueue,
  VoidCallback? onLike,
  VoidCallback? onRemove,
  VoidCallback? onAddToPlaylist,
  VoidCallback? onDownload,
  VoidCallback? onGoArtist,
  VoidCallback? onGoAlbum,
  String removeLabel = '从队列移除',
}) async {
  final box = context.findRenderObject() as RenderBox?;
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (box == null || overlay == null) return;
  final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
  final inQueue = onRemove != null;
  final selected = await showMenu<String>(
    context: context,
    color: SpotifyTokens.backgroundElevatedHighlight,
    position: RelativeRect.fromLTRB(
      origin.dx,
      origin.dy + box.size.height,
      overlay.size.width - origin.dx,
      overlay.size.height - origin.dy - box.size.height,
    ),
    items: <PopupMenuEntry<String>>[
      if (onPlay != null)
        const PopupMenuItem<String>(
          value: 'play',
          height: 40,
          child: Text('播放'),
        ),
      PopupMenuItem<String>(
        value: 'add',
        height: 40,
        child: const Text('添加到播放列表'),
      ),
      PopupMenuItem<String>(
        value: 'like',
        height: 40,
        child: Text(liked ? '从喜欢的歌曲中移除' : '保存到喜欢的歌曲'),
      ),
      if (inQueue)
        PopupMenuItem<String>(
          value: 'remove',
          height: 40,
          child: Text(removeLabel),
        )
      else ...<PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'next',
          height: 40,
          child: Text('下一首播放'),
        ),
        const PopupMenuItem<String>(
          value: 'queue',
          height: 40,
          child: Text('添加到队列'),
        ),
      ],
      PopupMenuItem<String>(
        value: 'download',
        height: 40,
        child: Text(downloaded ? '移除下载' : '下载'),
      ),
      const PopupMenuDivider(),
      const PopupMenuItem<String>(
        value: 'radio',
        height: 40,
        child: Text('前往歌曲电台'),
      ),
      PopupMenuItem<String>(
        value: 'artist',
        height: 40,
        enabled: onGoArtist != null,
        child: const Text('前往艺术家'),
      ),
      PopupMenuItem<String>(
        value: 'album',
        height: 40,
        enabled: onGoAlbum != null,
        child: const Text('前往专辑'),
      ),
      const PopupMenuDivider(),
      const PopupMenuItem<String>(
        value: 'copy',
        height: 40,
        child: Text('复制歌曲链接'),
      ),
    ],
  );
  if (!context.mounted || selected == null) return;
  switch (selected) {
    case 'play':
      onPlay?.call();
      showMockToast('正在播放');
    case 'add':
      if (onAddToPlaylist != null) {
        onAddToPlaylist();
      } else {
        showMockToast('已添加到播放列表');
      }
    case 'next':
      onPlayNext?.call();
      showMockToast('已添加到下一首');
    case 'queue':
      onAddQueue?.call();
      showMockToast('已添加到队列');
    case 'like':
      onLike?.call();
      showMockToast(liked ? '已从喜欢的歌曲移除' : '已添加到喜欢的歌曲');
    case 'remove':
      onRemove?.call();
      showMockToast('已从队列移除');
    case 'download':
      onDownload?.call();
      showMockToast(downloaded ? '已移除下载' : '已下载');
    case 'radio':
      showMockToast('正在播放歌曲电台');
    case 'artist':
      onGoArtist?.call();
    case 'album':
      onGoAlbum?.call();
    case 'copy':
      await Clipboard.setData(
        ClipboardData(text: '${track.title} - ${track.artist}'),
      );
      if (context.mounted) showMockToast('链接已复制');
  }
}

class _MockHistoryEntry {
  const _MockHistoryEntry({
    required this.route,
    this.collection,
    this.query = '',
    this.moreTitle,
    this.moreItems,
    this.moodTitle,
    this.moodShelves,
  });

  final _MockRoute route;
  final MockCollection? collection;
  final String query;
  final String? moreTitle;
  final List<MockCollection>? moreItems;
  final String? moodTitle;
  final List<MockShelf>? moodShelves;
}

class MockSpotifyShell extends ConsumerStatefulWidget {
  const MockSpotifyShell({super.key});

  @override
  ConsumerState<MockSpotifyShell> createState() => _MockSpotifyShellState();
}

class _MockSpotifyShellState extends ConsumerState<MockSpotifyShell> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final FocusNode _shellFocusNode = FocusNode(debugLabel: 'spotify-mock-shell');
  final ScrollController _mainScrollController = ScrollController();
  Timer? _ticker;

  _MockRoute _route = _MockRoute.home;
  MockCollection? _collection;
  String _searchQuery = '';
  final List<_MockHistoryEntry> _history = <_MockHistoryEntry>[];
  final List<_MockHistoryEntry> _forwardHistory = <_MockHistoryEntry>[];
  final List<String> _recentSearches = <String>[];
  final Map<String, int> _searchFilters = <String, int>{};
  String? _moreTitle;
  List<MockCollection> _moreItems = const <MockCollection>[];
  String? _moodTitle;
  List<MockShelf> _moodShelves = const <MockShelf>[];
  bool _leftCollapsed = false;
  bool _leftInitialized = false;
  double? _lastWindowWidth;
  bool _rightVisible = true;
  double _leftWidth = 280;
  double _leftDragWidth = 280;
  double? _rightWidth;
  double _rightDragWidth = 300;
  _MockPanel _panel = _MockPanel.nowPlaying;
  bool _fullscreen = false;
  bool _fullscreenLyrics = false;

  List<MockTrack> _queue = List<MockTrack>.of(mockTracks);
  int _index = 0;
  bool _playing = false;
  Duration _position = Duration.zero;
  bool _shuffle = false;
  bool _repeat = false;
  double _volume = .8;
  final Set<String> _liked = <String>{'t1', 't3', 't6'};
  bool _realMode = false;
  Set<String> _realLikedIds = const <String>{};

  MockTrack get _current => _queue[_index.clamp(0, _queue.length - 1)];

  MockTrack _effectiveCurrent() {
    if (!_realMode) return _current;
    final track = ref.read(playerProvider).current;
    if (track == null) return mockPlaceholderTrack;
    return mockTrackFromReal(
      track,
      liked: _realLikedIds.contains(track.id) || _liked.contains(track.id),
    );
  }

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_playing) return;
      final duration = _parseDuration(_current.duration);
      if (_position + const Duration(seconds: 1) >= duration) {
        _next();
      } else {
        setState(() => _position += const Duration(seconds: 1));
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width;
    if (!_leftInitialized) {
      _leftInitialized = true;
      _leftCollapsed = width <= 1100;
    } else if (_lastWindowWidth != null &&
        (_lastWindowWidth! > 1100) != (width > 1100)) {
      _leftCollapsed = !_leftCollapsed;
    }
    _lastWindowWidth = width;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _shellFocusNode.dispose();
    _mainScrollController.dispose();
    super.dispose();
  }

  Duration _parseDuration(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return const Duration(minutes: 3);
    return Duration(
      minutes: int.tryParse(parts[0]) ?? 3,
      seconds: int.tryParse(parts[1]) ?? 0,
    );
  }

  void _playCollection(MockCollection collection) {
    if (_realMode) {
      unawaited(_playRealCollection(collection));
      return;
    }
    if (collection.tracks.isEmpty) return;
    setState(() {
      _queue = List<MockTrack>.of(collection.tracks);
      _index = 0;
      _position = Duration.zero;
      _playing = true;
    });
  }

  Future<List<rust.UiTrack>> _fetchRealTracks(MockCollection collection) async {
    if (collection.id == 'liked') {
      final liked = await ref.read(onlineLikedPlaylistProvider.future);
      if (liked == null) return const <rust.UiTrack>[];
      return ref.read(
        onlinePlaylistTracksPageProvider((
          source: liked.source,
          id: liked.id,
          limit: 500,
          offset: 0,
        )).future,
      );
    }
    final source = collection.onlineSource ?? 'netease';
    switch (collection.kind) {
      case MockKind.playlist:
      case MockKind.liked:
        return ref.read(
          onlinePlaylistTracksPageProvider((
            source: source,
            id: collection.id,
            limit: 500,
            offset: 0,
          )).future,
        );
      case MockKind.album:
        return ref.read(
          onlineAlbumTracksPageProvider((
            source: source,
            id: collection.id,
            limit: 500,
            offset: 0,
          )).future,
        );
      case MockKind.artist:
        return ref.read(onlineArtistTopSongsProvider(collection.id).future);
      case MockKind.downloaded:
        return const <rust.UiTrack>[];
    }
  }

  Future<void> _playRealCollection(MockCollection collection) async {
    try {
      var tracks = realTracksOf(collection);
      if (tracks.isEmpty) tracks = await _fetchRealTracks(collection);
      if (!mounted) return;
      if (tracks.isEmpty) {
        showMockToast('没有可播放的歌曲');
        return;
      }
      ref
          .read(playerProvider.notifier)
          .load(tracks, 0, source: collection.title);
    } catch (_) {
      if (mounted) showMockToast('播放失败');
    }
  }

  void _playRealAt(MockCollection collection, int index) {
    final tracks = realTracksOf(collection);
    if (tracks.isEmpty) {
      _playCollection(collection);
      return;
    }
    ref
        .read(playerProvider.notifier)
        .load(
          tracks,
          index.clamp(0, tracks.length - 1),
          source: collection.title,
        );
  }

  void _playAt(int index) {
    if (_realMode) {
      ref.read(playerProvider.notifier).play(index);
      return;
    }
    setState(() {
      _index = index.clamp(0, _queue.length - 1);
      _position = Duration.zero;
      _playing = true;
    });
  }

  void _togglePlay() {
    if (_realMode) {
      unawaited(ref.read(playerProvider.notifier).toggle());
      return;
    }
    setState(() => _playing = !_playing);
  }

  void _seekBy(int seconds) {
    if (_realMode) {
      final state = ref.read(playerProvider);
      final next = state.position + Duration(seconds: seconds);
      final clamped = next < Duration.zero
          ? Duration.zero
          : next > state.duration
          ? state.duration
          : next;
      ref.read(playerProvider.notifier).seek(clamped);
      return;
    }
    final duration = _parseDuration(_current.duration);
    setState(() {
      final next = _position + Duration(seconds: seconds);
      _position = next < Duration.zero
          ? Duration.zero
          : next > duration
          ? duration
          : next;
    });
  }

  void _seekFraction(double value, Duration duration) {
    if (_realMode) {
      ref
          .read(playerProvider.notifier)
          .seek(
            Duration(milliseconds: (value * duration.inMilliseconds).round()),
          );
      return;
    }
    setState(
      () => _position = Duration(
        milliseconds: (value * _parseDuration(_current.duration).inMilliseconds)
            .round(),
      ),
    );
  }

  void _setVolume(double value) {
    setState(() => _volume = value);
    if (_realMode) {
      unawaited(ref.read(playbackBackendProvider).setVolume(value));
    }
  }

  void _next() {
    if (_realMode) {
      ref.read(playerProvider.notifier).next();
      return;
    }
    if (_queue.isEmpty) return;
    setState(() {
      if (_shuffle) {
        _index = (_index + 3) % _queue.length;
      } else if (_repeat && _index == _queue.length - 1) {
        _index = 0;
      } else {
        _index = (_index + 1).clamp(0, _queue.length - 1);
      }
      _position = Duration.zero;
      _playing = true;
    });
  }

  void _previous() {
    if (_realMode) {
      ref.read(playerProvider.notifier).prev();
      return;
    }
    if (_queue.isEmpty) return;
    setState(() {
      _index = (_index - 1).clamp(0, _queue.length - 1);
      _position = Duration.zero;
      _playing = true;
    });
  }

  void _toggleLike(MockTrack track) {
    if (_realMode) {
      if (track.id.isEmpty || track.id == mockPlaceholderTrack.id) return;
      unawaited(_toggleRealLike(track));
      return;
    }
    setState(() {
      if (!_liked.add(track.id)) _liked.remove(track.id);
    });
  }

  Future<void> _toggleRealLike(MockTrack track) async {
    try {
      await ref
          .read(libraryFavoriteActionsProvider)
          .toggleNeteaseSong(track.id);
    } catch (_) {
      if (mounted) showMockToast('操作失败');
    }
  }

  bool _isLiked(MockTrack track) {
    if (_realMode) {
      return _realLikedIds.contains(track.id) || _liked.contains(track.id);
    }
    return _liked.contains(track.id);
  }

  bool get _isTyping {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    if (context.widget is EditableText) return true;
    return context.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  VoidCallback _guarded(VoidCallback action) => () {
    if (_isTyping) return;
    action();
  };

  void _focusSearch() {
    _searchFocusNode.requestFocus();
    _searchController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchController.text.length,
    );
  }

  void _toggleMute() {
    _setVolume(_volume == 0 ? .8 : 0);
    showMockToast(_volume == 0 ? '已静音' : '已取消静音');
  }

  void _toggleCurrentLike() {
    final track = _effectiveCurrent();
    final wasLiked = _isLiked(track);
    _toggleLike(track);
    showMockToast(wasLiked ? '已从喜欢的歌曲移除' : '已添加到喜欢的歌曲');
  }

  void _playNextTrack(MockTrack track) {
    if (_realMode) {
      final real = track.realTrack;
      if (real == null) return;
      ref.read(playerProvider.notifier).insertNext(<rust.UiTrack>[real]);
      return;
    }
    setState(() {
      final at = (_index + 1).clamp(0, _queue.length);
      _queue.insert(at, track);
    });
  }

  void _addToQueueTrack(MockTrack track) {
    if (_realMode) {
      final real = track.realTrack;
      if (real == null) return;
      ref.read(playerProvider.notifier).addToQueue(<rust.UiTrack>[real]);
      return;
    }
    setState(() => _queue.add(track));
  }

  MockCollection? _findCollection(MockKind kind, String title) {
    for (final collection in mockCollections) {
      if (collection.kind == kind && collection.title == title) {
        return collection;
      }
    }
    return null;
  }

  void _openArtistForTrack(MockTrack track) {
    if (_realMode) {
      unawaited(_openRealArtistForTrack(track));
      return;
    }
    final artist = _findCollection(MockKind.artist, track.artist);
    if (artist == null) {
      showMockToast('未找到艺术家');
      return;
    }
    _openCollection(artist);
  }

  Future<void> _openRealArtistForTrack(MockTrack track) async {
    final real = track.realTrack;
    final artistName = (real?.artist.trim().isNotEmpty ?? false)
        ? real!.artist.trim()
        : track.artist.trim();
    final source = real?.source ?? 'netease';
    var artistId = real?.artistId.trim() ?? '';
    try {
      if (artistId.isEmpty && artistName.isNotEmpty) {
        final found = await ref.read(
          onlineArtistSearchProvider((
            source: source,
            query: artistName,
            limit: 1,
            offset: 0,
          )).future,
        );
        artistId = found.firstOrNull?.id ?? '';
      }
      if (!mounted) return;
      if (artistId.isEmpty) {
        showMockToast('未找到艺术家');
        return;
      }
      String name = artistName;
      String? coverUrl = track.coverUrl;
      try {
        final detail = await ref.read(
          onlineArtistDetailProvider(artistId).future,
        );
        if (!mounted) return;
        if (detail.name.trim().isNotEmpty) name = detail.name;
        coverUrl = detail.coverUrl ?? detail.avatarUrl ?? coverUrl;
      } catch (_) {
        // Detail failure falls back to the track artist name/cover.
      }
      if (!mounted) return;
      _openCollection(
        MockCollection(
          id: artistId,
          title: name.isEmpty ? '艺术家' : name,
          subtitle: '艺术家',
          kind: MockKind.artist,
          color: mockColorForId(artistId),
          icon: Icons.person,
          tracks: const <MockTrack>[],
          coverUrl: coverUrl,
          onlineSource: source,
        ),
      );
    } catch (_) {
      if (mounted) showMockToast('未找到艺术家');
    }
  }

  void _openAlbumForTrack(MockTrack track) {
    if (_realMode) {
      final real = track.realTrack;
      if (real == null || real.albumId.isEmpty) {
        showMockToast('未找到专辑');
        return;
      }
      _openCollection(
        MockCollection(
          id: real.albumId,
          title: real.album.isEmpty ? '专辑' : real.album,
          subtitle: real.artist,
          kind: MockKind.album,
          color: mockColorForId(real.albumId),
          icon: Icons.album,
          tracks: const <MockTrack>[],
          coverUrl: track.coverUrl,
          onlineSource: 'netease',
        ),
      );
      return;
    }
    final album = _findCollection(MockKind.album, track.album);
    if (album == null) {
      showMockToast('未找到专辑');
      return;
    }
    _openCollection(album);
  }

  void _openLiked() {
    if (_realMode) {
      unawaited(_openRealLiked());
      return;
    }
    final tracks = mockTracks
        .where((track) => _liked.contains(track.id))
        .toList(growable: false);
    _navigate(
      _MockRoute.collection,
      collection: MockCollection(
        id: 'liked',
        title: '喜欢的歌曲',
        subtitle: '播放列表',
        kind: MockKind.playlist,
        color: const Color(0xFF533B6B),
        icon: Icons.favorite,
        tracks: tracks.isEmpty
            ? mockTracks.take(3).toList(growable: false)
            : tracks,
      ),
    );
  }

  Future<void> _openRealLiked() async {
    try {
      final playlist = await ref.read(onlineLikedPlaylistProvider.future);
      if (!mounted) return;
      if (playlist == null) {
        showMockToast('未找到喜欢的歌曲');
        return;
      }
      _openCollection(
        realPlaylistCollection(
          playlist,
          title: playlist.name.isEmpty ? '我喜欢的音乐' : playlist.name,
          icon: Icons.favorite,
        ),
      );
    } catch (_) {
      if (mounted) showMockToast('加载失败');
    }
  }

  void _rememberSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _recentSearches.removeWhere(
      (item) => item.toLowerCase() == trimmed.toLowerCase(),
    );
    _recentSearches.insert(0, trimmed);
    if (_recentSearches.length > 10) {
      _recentSearches.removeRange(10, _recentSearches.length);
    }
  }

  _MockHistoryEntry _historyEntry() {
    return _MockHistoryEntry(
      route: _route,
      collection: _collection,
      query: _searchQuery,
      moreTitle: _moreTitle,
      moreItems: _moreItems,
      moodTitle: _moodTitle,
      moodShelves: _moodShelves,
    );
  }

  void _navigate(
    _MockRoute route, {
    MockCollection? collection,
    String? query,
    String? moreTitle,
    List<MockCollection>? moreItems,
    String? moodTitle,
    List<MockShelf>? moodShelves,
  }) {
    setState(() {
      _history.add(_historyEntry());
      _forwardHistory.clear();
      _route = route;
      if (collection != null) _collection = collection;
      if (query != null) _searchQuery = query;
      _moreTitle = moreTitle;
      _moreItems = moreItems ?? const <MockCollection>[];
      _moodTitle = moodTitle;
      _moodShelves = moodShelves ?? const <MockShelf>[];
    });
  }

  void _openSearch(String query) {
    _rememberSearch(query);
    setState(() {
      if (_route != _MockRoute.search) _history.add(_historyEntry());
      _forwardHistory.clear();
      _route = _MockRoute.search;
      _searchQuery = query;
    });
    if (_searchController.text != query) {
      _searchController.value = TextEditingValue(
        text: query,
        selection: TextSelection.collapsed(offset: query.length),
      );
    }
  }

  void _resetToHome() {
    setState(() {
      _history.clear();
      _forwardHistory.clear();
      _route = _MockRoute.home;
      _collection = null;
      _searchQuery = '';
      _moreTitle = null;
      _moreItems = const <MockCollection>[];
      _moodTitle = null;
      _moodShelves = const <MockShelf>[];
    });
    _searchController.clear();
  }

  void _goHome() {
    _resetToHome();
    if (_realMode) unawaited(_refreshRealHome());
  }

  Future<void> _refreshRealHome() async {
    try {
      await ref.read(onlineActionsProvider).clearCache();
    } catch (_) {
      // 清理失败不阻塞 provider 刷新。
    }
    if (!mounted) return;
    ref.invalidate(onlineHomeFeedProvider);
    ref.invalidate(onlineHomeRecommendedPlaylistsProvider);
    ref.invalidate(onlineRadarPlaylistsProvider);
    ref.invalidate(onlinePersonalFmPreviewProvider);
    ref.invalidate(onlineUserPlaylistsProvider);
    ref.invalidate(onlineDailySongsProvider);
    ref.invalidate(onlineRecommendPlaylistsProvider);
    ref.invalidate(onlineAlbumNewestProvider);
    ref.invalidate(onlineStyleListProvider);
    ref.invalidate(onlineNeteaseRecentSongsProvider);
    ref.invalidate(onlineNeteaseRecentPlaylistsProvider);
    ref.invalidate(onlineNeteaseRecentAlbumsProvider);
    ref.invalidate(onlineNeteaseRecentArtistsProvider);
    ref.invalidate(onlineTopListsProvider);
  }

  void _openCollection(MockCollection collection) {
    if (collection.id == 'downloads') {
      _navigate(_MockRoute.downloads);
      return;
    }
    if (_realMode && collection.id == 'liked') {
      _openRealLiked();
      return;
    }
    if (_realMode &&
        collection.onlineSource != null &&
        collection.tracks.isEmpty) {
      unawaited(_openRealCollection(collection));
      return;
    }
    _navigate(_MockRoute.collection, collection: collection);
  }

  Future<void> _openRealCollection(MockCollection collection) async {
    try {
      final tracks = await _fetchRealTracks(collection);
      if (!mounted) return;
      _navigate(
        _MockRoute.collection,
        collection: realCollectionWithTracks(
          collection,
          tracks,
          likedIds: _realLikedIds,
        ),
      );
    } catch (_) {
      if (mounted) showMockToast('加载失败');
    }
  }

  void _openMore(MockShelf shelf) {
    _navigate(_MockRoute.more, moreTitle: shelf.title, moreItems: shelf.items);
  }

  void _openMood(String title, int index) {
    final all = mockCollections;
    final rotated = <MockCollection>[
      for (var i = 0; i < all.length; i++) all[(i + index) % all.length],
    ];
    final shelves = <MockShelf>[
      MockShelf(
        title: '$title 热门',
        items: rotated.take(10).toList(growable: false),
        showAll: true,
      ),
      MockShelf(
        title: '$title 发现',
        items: rotated.skip(2).take(10).toList(growable: false),
        showAll: true,
      ),
    ];
    _navigate(_MockRoute.mood, moodTitle: title, moodShelves: shelves);
  }

  void _openUser() => _navigate(_MockRoute.user);

  void _openLyrics() {
    if (_route == _MockRoute.lyrics) {
      _back();
      return;
    }
    _navigate(_MockRoute.lyrics);
  }

  void _removeQueueAt(int index) {
    if (_realMode) {
      ref.read(playerProvider.notifier).removeFromQueue(index);
      return;
    }
    if (_queue.length <= 1 || index < 0 || index >= _queue.length) return;
    setState(() {
      _queue.removeAt(index);
      if (index < _index) {
        _index--;
      } else if (_index >= _queue.length) {
        _index = _queue.length - 1;
      }
      _position = Duration.zero;
    });
  }

  void _restoreEntry(_MockHistoryEntry entry) {
    setState(() {
      _route = entry.route;
      _collection = entry.collection;
      _searchQuery = entry.query;
      _moreTitle = entry.moreTitle;
      _moreItems = entry.moreItems ?? const <MockCollection>[];
      _moodTitle = entry.moodTitle;
      _moodShelves = entry.moodShelves ?? const <MockShelf>[];
    });
    if (_searchController.text != entry.query) {
      _searchController.value = TextEditingValue(
        text: entry.query,
        selection: TextSelection.collapsed(offset: entry.query.length),
      );
    }
  }

  void _back() {
    if (_history.isEmpty) {
      if (_route != _MockRoute.home) _resetToHome();
      return;
    }
    final current = _historyEntry();
    final entry = _history.removeLast();
    setState(() => _forwardHistory.add(current));
    _restoreEntry(entry);
  }

  void _forward() {
    if (_forwardHistory.isEmpty) return;
    final current = _historyEntry();
    final entry = _forwardHistory.removeLast();
    setState(() => _history.add(current));
    _restoreEntry(entry);
  }

  void _toggleFullscreen() {
    if (_fullscreen) {
      setState(() {
        _fullscreen = false;
        _fullscreenLyrics = false;
      });
      return;
    }
    setState(() {
      _fullscreen = true;
      _fullscreenLyrics = _route == _MockRoute.lyrics;
    });
  }

  void _toggleShuffle() {
    if (_realMode) {
      ref.read(playerProvider.notifier).toggleShuffle();
      return;
    }
    setState(() => _shuffle = !_shuffle);
  }

  void _cycleRepeat() {
    if (_realMode) {
      ref.read(playerProvider.notifier).cycleRepeat();
      return;
    }
    setState(() => _repeat = !_repeat);
  }

  @override
  Widget build(BuildContext context) {
    final window = ref.read(windowServiceProvider);
    _realMode = !ref.watch(spotifyMockPreviewProvider);
    final player = _realMode ? ref.watch(playerProvider) : null;
    if (_realMode) {
      _realLikedIds =
          ref.watch(onlineNeteaseLikedSongIdsProvider).value ??
          const <String>{};
      // 保持首页最近播放数据在页面切换期间存活，避免每次打开首页自动刷新。
      ref.watch(onlineNeteaseRecentSongsProvider);
      ref.watch(onlineNeteaseRecentPlaylistsProvider);
      ref.watch(onlineNeteaseRecentAlbumsProvider);
      ref.watch(onlineNeteaseRecentArtistsProvider);
    }
    final userProfile = _realMode
        ? ref.watch(onlineUserProfileProvider).value
        : null;
    final current = _realMode
        ? (player!.current == null
              ? mockPlaceholderTrack
              : mockTrackFromReal(
                  player.current!,
                  liked: _realLikedIds.contains(player.current!.id),
                ))
        : _current;
    final queue = _realMode
        ? player!.queue
              .map(
                (track) => mockTrackFromReal(
                  track,
                  liked: _realLikedIds.contains(track.id),
                ),
              )
              .toList(growable: false)
        : _queue;
    final queueIndex = _realMode
        ? (queue.isEmpty ? 0 : player!.currentIndex.clamp(0, queue.length - 1))
        : _index;
    final playing = _realMode ? player!.isPlaying : _playing;
    final position = _realMode ? player!.position : _position;
    final duration = _realMode
        ? player!.duration
        : _parseDuration(_current.duration);
    final shuffle = _realMode ? player!.shuffle : _shuffle;
    final repeat = _realMode
        ? player!.repeatMode != PlaybackRepeatMode.off
        : _repeat;
    final libraryItems = _realMode ? _buildRealLibraryItems() : null;
    final shortcutCombos = ref.watch(spotifyShortcutsProvider);
    VoidCallback handlerFor(SpotifyShortcutAction action) {
      return switch (action) {
        SpotifyShortcutAction.togglePlay => _guarded(_togglePlay),
        SpotifyShortcutAction.previous => _guarded(_previous),
        SpotifyShortcutAction.next => _guarded(_next),
        SpotifyShortcutAction.shuffle => _guarded(_toggleShuffle),
        SpotifyShortcutAction.repeat => _guarded(_cycleRepeat),
        SpotifyShortcutAction.queue => _guarded(
          () => setState(() {
            _rightVisible = true;
            _panel = _MockPanel.queue;
          }),
        ),
        SpotifyShortcutAction.fullscreen => _guarded(_toggleFullscreen),
        SpotifyShortcutAction.mute => _guarded(_toggleMute),
        SpotifyShortcutAction.focusSearch => _focusSearch,
        SpotifyShortcutAction.settings => _guarded(
          () => _navigate(_MockRoute.settings),
        ),
        SpotifyShortcutAction.lyrics => _guarded(_openLyrics),
        SpotifyShortcutAction.back => _guarded(_back),
        SpotifyShortcutAction.forward => _guarded(_forward),
        SpotifyShortcutAction.home => _guarded(_goHome),
        SpotifyShortcutAction.liked => _guarded(_openLiked),
        SpotifyShortcutAction.likeCurrent => _guarded(_toggleCurrentLike),
        SpotifyShortcutAction.toggleLeftSidebar => _guarded(
          () => setState(() => _leftCollapsed = !_leftCollapsed),
        ),
        SpotifyShortcutAction.toggleRightPanel => _guarded(
          () => setState(() => _rightVisible = !_rightVisible),
        ),
        SpotifyShortcutAction.seekForward => _guarded(() => _seekBy(10)),
        SpotifyShortcutAction.seekBack => _guarded(() => _seekBy(-10)),
        SpotifyShortcutAction.help => _guarded(
          () => showSpotifyShortcutsDialog(context),
        ),
      };
    }

    final bindings = <ShortcutActivator, VoidCallback>{
      for (final action in SpotifyShortcutAction.values)
        SingleActivator(
          (shortcutCombos[action] ?? SpotifyShortcutsDefaults.combos[action]!)
              .key,
          control:
              (shortcutCombos[action] ??
                      SpotifyShortcutsDefaults.combos[action]!)
                  .ctrl,
          shift:
              (shortcutCombos[action] ??
                      SpotifyShortcutsDefaults.combos[action]!)
                  .shift,
          alt:
              (shortcutCombos[action] ??
                      SpotifyShortcutsDefaults.combos[action]!)
                  .alt,
        ): handlerFor(
          action,
        ),
    };
    bool hasActivator(SingleActivator activator) {
      return bindings.keys.any(
        (existing) =>
            existing is SingleActivator &&
            existing.trigger == activator.trigger &&
            existing.control == activator.control &&
            existing.shift == activator.shift &&
            existing.alt == activator.alt &&
            existing.meta == activator.meta,
      );
    }

    final searchAlias = const SingleActivator(
      LogicalKeyboardKey.keyL,
      control: true,
    );
    if (!hasActivator(searchAlias)) {
      bindings[searchAlias] = _focusSearch;
    }
    final shuffleAlias = const SingleActivator(
      LogicalKeyboardKey.keyS,
      control: true,
    );
    if (!hasActivator(shuffleAlias)) {
      bindings[shuffleAlias] = _guarded(_toggleShuffle);
    }
    final repeatAlias = const SingleActivator(
      LogicalKeyboardKey.keyR,
      control: true,
    );
    if (!hasActivator(repeatAlias)) {
      bindings[repeatAlias] = _guarded(_cycleRepeat);
    }
    bindings[const SingleActivator(LogicalKeyboardKey.escape)] = () {
      if (_isTyping) {
        FocusManager.instance.primaryFocus?.unfocus();
        _shellFocusNode.requestFocus();
        return;
      }
      if (_fullscreen) {
        setState(() {
          _fullscreen = false;
          _fullscreenLyrics = false;
        });
      } else if (_route == _MockRoute.lyrics && _history.isNotEmpty) {
        _back();
      } else if (_rightVisible) {
        setState(() => _rightVisible = false);
      }
    };

    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(
        focusNode: _shellFocusNode,
        autofocus: true,
        child: Stack(
          children: <Widget>[
            Scaffold(
              backgroundColor: SpotifyTokens.black,
              body: Column(
                children: <Widget>[
                  SizedBox(
                    height: 64,
                    child: _MockTopBar(
                      window: window,
                      controller: _searchController,
                      searchFocusNode: _searchFocusNode,
                      onBack: _back,
                      onForward: _forward,
                      canBack: _history.isNotEmpty,
                      canForward: _forwardHistory.isNotEmpty,
                      onHome: _goHome,
                      homeActive: _route == _MockRoute.home,
                      browseActive:
                          _route == _MockRoute.search &&
                          _searchQuery.trim().isEmpty,
                      onQueryChanged: (value) => setState(() {
                        if (value.isNotEmpty && _route != _MockRoute.search) {
                          _history.add(_historyEntry());
                        }
                        if (value.isNotEmpty) _route = _MockRoute.search;
                        _forwardHistory.clear();
                        _searchQuery = value;
                      }),
                      onSearch: _openSearch,
                      onSettings: () => _navigate(_MockRoute.settings),
                      onProfile: _realMode ? _openUser : null,
                      userAvatarUrl: userProfile?.avatarUrl,
                      onShortcuts: () => showSpotifyShortcutsDialog(context),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder:
                          (BuildContext context, BoxConstraints constraints) {
                            final collapsed = _leftCollapsed;
                            final leftBase = collapsed
                                ? SpotifyTokens.sidebarCollapsedWidth
                                : _leftWidth.clamp(
                                    SpotifyTokens.sidebarWidth,
                                    400.0,
                                  );
                            // Side panels yield before the main view drops below
                            // SpotifyTokens.mainMinWidth.
                            const overhead =
                                SpotifyTokens.panelGap *
                                4; // padding + 2 resizers + gap
                            final canShowRight =
                                constraints.maxWidth -
                                    overhead -
                                    leftBase -
                                    SpotifyTokens.mainMinWidth >=
                                SpotifyTokens.rightPanelMinWidth;
                            final showRight = _rightVisible && canShowRight;
                            final rightLimit =
                                (constraints.maxWidth -
                                        leftBase -
                                        (showRight
                                            ? SpotifyTokens.mainMinWidth
                                            : 0) -
                                        overhead)
                                    .clamp(
                                      SpotifyTokens.rightPanelMinWidth,
                                      SpotifyTokens.rightPanelMaxWidth,
                                    );
                            final rightWidth = showRight
                                ? (_rightWidth ?? (constraints.maxWidth * .24))
                                      .clamp(
                                        SpotifyTokens.rightPanelMinWidth,
                                        rightLimit,
                                      )
                                : 0.0;
                            final leftLimit =
                                (constraints.maxWidth -
                                        (showRight ? rightWidth : 0.0) -
                                        SpotifyTokens.mainMinWidth -
                                        overhead)
                                    .clamp(SpotifyTokens.sidebarWidth, 400.0);
                            final leftWidth = collapsed
                                ? SpotifyTokens.sidebarCollapsedWidth
                                : leftBase.clamp(
                                    SpotifyTokens.sidebarWidth,
                                    leftLimit,
                                  );
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  SizedBox(
                                    width: leftWidth,
                                    child: _MockLibrary(
                                      key: const ValueKey<String>(
                                        'spotify-mock-library-panel',
                                      ),
                                      collapsed: collapsed,
                                      items: libraryItems,
                                      onToggle: () => setState(
                                        () => _leftCollapsed = !_leftCollapsed,
                                      ),
                                      onOpen: _openCollection,
                                      onImport: () =>
                                          _navigate(_MockRoute.transfer),
                                      onCreatePlaylist: _realMode
                                          ? _createRealPlaylist
                                          : null,
                                    ),
                                  ),
                                  _MockResizer(
                                    key: const ValueKey<String>(
                                      'spotify-mock-resizer-left',
                                    ),
                                    onDragStart: () {
                                      _leftDragWidth = _leftCollapsed
                                          ? SpotifyTokens.sidebarCollapsedWidth
                                          : _leftWidth;
                                    },
                                    onDrag: (delta) {
                                      _leftDragWidth = (_leftDragWidth + delta)
                                          .clamp(72.0, 400.0);
                                      final next = _leftDragWidth;
                                      if (next < 200) {
                                        setState(() {
                                          _leftCollapsed = true;
                                          _leftWidth =
                                              SpotifyTokens.sidebarWidth;
                                        });
                                      } else {
                                        setState(() {
                                          _leftCollapsed = false;
                                          _leftWidth = next.clamp(
                                            SpotifyTokens.sidebarWidth,
                                            400.0,
                                          );
                                        });
                                      }
                                    },
                                  ),
                                  Expanded(
                                    child: _MockMainPanel(
                                      key: const ValueKey<String>(
                                        'spotify-mock-main-panel',
                                      ),
                                      child: _buildMainContent(
                                        current: current,
                                        position: position,
                                        duration: duration,
                                      ),
                                    ),
                                  ),
                                  if (showRight) ...<Widget>[
                                    _MockResizer(
                                      key: const ValueKey<String>(
                                        'spotify-mock-resizer-right',
                                      ),
                                      onDragStart: () {
                                        _rightDragWidth = rightWidth;
                                      },
                                      onDrag: (delta) {
                                        final next = (_rightDragWidth - delta)
                                            .clamp(0.0, rightLimit);
                                        _rightDragWidth = next;
                                        if (next < 200) {
                                          setState(() {
                                            _rightVisible = false;
                                          });
                                        } else {
                                          setState(
                                            () => _rightWidth = next.clamp(
                                              280.0,
                                              rightLimit,
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                    SizedBox(
                                      key: const ValueKey<String>(
                                        'spotify-mock-right-panel',
                                      ),
                                      width: rightWidth,
                                      child: _MockRightPanel(
                                        panel: _panel,
                                        current: current,
                                        queue: queue,
                                        index: queueIndex,
                                        position: position,
                                        liked: _isLiked(current),
                                        onClose: () => setState(
                                          () => _rightVisible = false,
                                        ),
                                        onShowQueue: () => setState(
                                          () => _panel = _MockPanel.queue,
                                        ),
                                        onShowNowPlaying: () => setState(
                                          () => _panel = _MockPanel.nowPlaying,
                                        ),
                                        onPlayAt: _playAt,
                                        onRemoveAt: _removeQueueAt,
                                        onToggleLike: () =>
                                            _toggleLike(current),
                                        onToggleTrackLike: _toggleLike,
                                        onIsLiked: _isLiked,
                                        onPlayNextTrack: _playNextTrack,
                                        onAddToQueueTrack: _addToQueueTrack,
                                        onGoArtistTrack: _openArtistForTrack,
                                        onGoAlbumTrack: _openAlbumForTrack,
                                        onSaveToPlaylist: _saveTrackToPlaylist,
                                        onOpenLyrics: _openLyrics,
                                        onFullscreenLyrics: () => setState(() {
                                          _fullscreen = true;
                                          _fullscreenLyrics = true;
                                        }),
                                        onReorder: (oldIndex, newIndex) {
                                          if (_realMode) {
                                            ref
                                                .read(playerProvider.notifier)
                                                .reorderQueue(
                                                  oldIndex,
                                                  newIndex,
                                                );
                                            return;
                                          }
                                          setState(() {
                                            if (newIndex > oldIndex) newIndex--;
                                            final item = _queue.removeAt(
                                              oldIndex,
                                            );
                                            _queue.insert(newIndex, item);
                                            if (_index > oldIndex) _index--;
                                            if (_index < newIndex) _index++;
                                          });
                                        },
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                    ),
                  ),
                  SizedBox(
                    height: 72,
                    child: _MockPlayerBar(
                      track: current,
                      playing: playing,
                      position: position,
                      duration: duration,
                      shuffle: shuffle,
                      repeat: repeat,
                      volume: _volume,
                      liked: _isLiked(current),
                      panel: _panel,
                      onTogglePlay: _togglePlay,
                      onPrevious: _previous,
                      onNext: _next,
                      onSeek: (value) => _seekFraction(value, duration),
                      onVolume: _setVolume,
                      onShuffle: _toggleShuffle,
                      onRepeat: _cycleRepeat,
                      onLike: () => _toggleLike(current),
                      onPlayNext: () => _playNextTrack(current),
                      onAddQueue: () => _addToQueueTrack(current),
                      onGoArtist: () => _openArtistForTrack(current),
                      onGoAlbum: () => _openAlbumForTrack(current),
                      onNowPlaying: () {
                        if (_rightVisible && _panel == _MockPanel.nowPlaying) {
                          setState(() => _rightVisible = false);
                        } else {
                          setState(() {
                            _rightVisible = true;
                            _panel = _MockPanel.nowPlaying;
                          });
                        }
                      },
                      onQueue: () => setState(() {
                        _rightVisible = true;
                        _panel = _MockPanel.queue;
                      }),
                      onLyrics: _openLyrics,
                      onFullscreen: _toggleFullscreen,
                    ),
                  ),
                ],
              ),
            ),
            if (_fullscreen)
              Positioned.fill(
                child: Material(
                  color: SpotifyTokens.black,
                  child: _MockFullscreen(
                    track: current,
                    playing: playing,
                    position: position,
                    duration: duration,
                    shuffle: shuffle,
                    repeat: repeat,
                    volume: _volume,
                    showLyrics: _fullscreenLyrics,
                    onToggleLyrics: () =>
                        setState(() => _fullscreenLyrics = !_fullscreenLyrics),
                    onClose: () => setState(() {
                      _fullscreen = false;
                      _fullscreenLyrics = false;
                    }),
                    onTogglePlay: _togglePlay,
                    onPrevious: _previous,
                    onNext: _next,
                    onShuffle: _toggleShuffle,
                    onRepeat: _cycleRepeat,
                    onToggleMute: _toggleMute,
                    onAddToPlaylist: () => _saveTrackToPlaylist(current),
                    onSeek: (value) => _seekFraction(value, duration),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 96,
              child: Center(child: MockToastHost()),
            ),
          ],
        ),
      ),
    );
  }

  List<MockCollection> _buildRealLibraryItems() {
    final liked = ref.watch(onlineLikedPlaylistProvider).value;
    final created =
        ref
            .watch(onlineCreatedPlaylistsPageProvider((page: 1, limit: 30)))
            .value ??
        const <rust_online.UiOnlinePlaylist>[];
    final collected =
        ref
            .watch(onlineCollectedPlaylistsPageProvider((page: 1, limit: 30)))
            .value ??
        const <rust_online.UiOnlinePlaylist>[];
    final albums =
        ref
            .watch(onlineCollectedAlbumsPageProvider((page: 1, limit: 25)))
            .value ??
        const <rust_online.UiOnlineAlbum>[];
    final followedArtists =
        ref
            .watch(onlineFollowedArtistsPageProvider((page: 1, limit: 30)))
            .value
            ?.artists ??
        const <OnlineArtist>[];
    final likedItem = liked != null
        ? realPlaylistCollection(
            liked,
            title: '我喜欢的音乐',
            subtitle: '播放列表',
            icon: Icons.favorite,
          )
        : const MockCollection(
            id: 'liked',
            title: '我喜欢的音乐',
            subtitle: '播放列表',
            kind: MockKind.playlist,
            color: Color(0xFF533B6B),
            icon: Icons.favorite,
            tracks: <MockTrack>[],
            onlineSource: 'netease',
          );
    final playlists = <MockCollection>[
      ...created.map(
        (playlist) => realPlaylistCollection(playlist, ownedByViewer: true),
      ),
      ...collected.map(realPlaylistCollection),
    ];
    final artists = followedArtists
        .map(realArtistCollection)
        .toList(growable: false);
    final albumItems = albums.map(realAlbumCollection).toList(growable: false);
    return <MockCollection>[
      likedItem,
      ..._mixLibraryItems(
        playlists: playlists,
        artists: artists,
        albums: albumItems,
      ),
    ];
  }

  List<MockCollection> _mixLibraryItems({
    required List<MockCollection> playlists,
    required List<MockCollection> artists,
    required List<MockCollection> albums,
  }) {
    final mixed = <MockCollection>[];
    final total = math.max(
      playlists.length,
      math.max(artists.length, albums.length),
    );
    for (var index = 0; index < total; index++) {
      if (index < playlists.length) mixed.add(playlists[index]);
      if (index < artists.length) mixed.add(artists[index]);
      if (index < albums.length) mixed.add(albums[index]);
    }
    return mixed;
  }

  Future<void> _saveTrackToPlaylist(MockTrack track) async {
    if (!_realMode) {
      showMockToast('已添加到播放列表');
      return;
    }
    final real = track.realTrack;
    if (real == null || real.id.isEmpty) {
      showMockToast('未找到歌曲');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => _SaveToPlaylistDialog(track: real),
    );
  }

  Future<void> _createRealPlaylist() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
          title: const Text(
            '创建播放列表',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          content: SizedBox(
            width: 360,
            child: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 40,
              style: const TextStyle(color: SpotifyTokens.textBase),
              decoration: const InputDecoration(
                hintText: '播放列表名称',
                hintStyle: TextStyle(color: SpotifyTokens.textSubdued),
                counterStyle: TextStyle(color: SpotifyTokens.textSubdued),
              ),
              onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: const Text('创建'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return;
    try {
      await ref
          .read(onlineActionsProvider)
          .createNeteasePlaylist(name: trimmed);
      if (mounted) showMockToast('已创建播放列表「$trimmed」');
    } catch (error) {
      if (mounted) showMockToast('创建失败：$error');
    }
  }

  Widget _buildRealHomePage(MockTrack current) {
    final daily =
        ref.watch(onlineDailySongsProvider).value ?? const <rust.UiTrack>[];
    final radar =
        ref.watch(onlineRadarPlaylistsProvider).value ??
        const <rust_online.UiOnlinePlaylist>[];
    final recommended =
        ref.watch(onlineHomeRecommendedPlaylistsProvider('netease')).value ??
        const <rust_online.UiOnlineHomeItem>[];
    final recommendPlaylists =
        ref.watch(onlineRecommendPlaylistsProvider('netease')).value ??
        const <rust_online.UiOnlinePlaylist>[];
    final newest =
        ref.watch(onlineAlbumNewestProvider).value ??
        const <rust_online.UiOnlineAlbum>[];
    final recentSongs =
        ref.watch(onlineNeteaseRecentSongsProvider).value ??
        const <rust.UiTrack>[];
    final recentPlaylists =
        ref.watch(onlineNeteaseRecentPlaylistsProvider).value ??
        const <rust_online.UiOnlinePlaylist>[];
    final recentAlbums =
        ref.watch(onlineNeteaseRecentAlbumsProvider).value ??
        const <rust_online.UiOnlineAlbum>[];
    final recentArtists =
        ref.watch(onlineNeteaseRecentArtistsProvider).value ??
        const <OnlineArtist>[];
    final styleTags =
        ref.watch(onlineStyleListProvider).value ?? const <OnlineStyleTag>[];

    final recentItems = <MockCollection>[
      ...recentPlaylists.map(realPlaylistCollection),
      ...recentAlbums.map(realAlbumCollection),
      ...recentArtists.map(realArtistCollection),
      ...recentSongs.map(realTrackCollection),
    ];
    final shelves = <MockShelf>[
      if (recentItems.isNotEmpty) MockShelf(title: '最近播放', items: recentItems),
      if (radar.isNotEmpty)
        MockShelf(
          title: '为你打造',
          items: radar.map(realPlaylistCollection).toList(growable: false),
        ),
      if (recommended.isNotEmpty)
        MockShelf(
          title: '推荐歌单',
          items: recommended
              .map(realHomeItemCollection)
              .toList(growable: false),
        ),
      if (recommendPlaylists.isNotEmpty)
        MockShelf(
          title: '个性化推荐',
          items: recommendPlaylists
              .map(realPlaylistCollection)
              .toList(growable: false),
        ),
      if (newest.isNotEmpty)
        MockShelf(
          title: '新发行',
          items: newest.map(realAlbumCollection).toList(growable: false),
        ),
    ];
    final chips = <String>[
      '全部',
      '为你推荐',
      '最近播放',
      '新发行',
      for (final tag in styleTags)
        if (tag.name.trim().isNotEmpty) tag.name,
    ];
    final shortcuts = daily
        .take(8)
        .map(realTrackCollection)
        .toList(growable: false);
    final tracks = daily
        .map(
          (track) =>
              mockTrackFromReal(track, liked: _realLikedIds.contains(track.id)),
        )
        .toList(growable: false);
    return MockHomePage(
      onOpen: _openCollection,
      onPlay: _playCollection,
      onShowAll: _openMore,
      currentTrackId: current.id,
      chips: chips,
      shelves: shelves,
      shortcuts: shortcuts,
      tracks: tracks,
      emptyMessage: shelves.isEmpty && tracks.isEmpty
          ? '暂无内容，请检查网易云登录与网络连接'
          : null,
    );
  }

  ({
    List<MockTrack> tracks,
    List<MockCollection> playlists,
    List<MockCollection> artists,
    List<MockCollection> albums,
  })
  _buildRealSearchData() {
    final query = _searchQuery.trim();
    final key = (source: 'netease', query: query, limit: 20, offset: 0);
    final tracks =
        ref.watch(onlineSongSearchProvider(key)).value ??
        const <rust.UiTrack>[];
    final playlists =
        ref.watch(onlinePlaylistSearchProvider(key)).value ??
        const <rust_online.UiOnlinePlaylist>[];
    final artists =
        ref.watch(onlineArtistSearchProvider(key)).value ??
        const <OnlineArtist>[];
    final albums =
        ref.watch(onlineAlbumSearchProvider(key)).value ??
        const <rust_online.UiOnlineAlbum>[];
    return (
      tracks: tracks
          .map(
            (track) => mockTrackFromReal(
              track,
              liked: _realLikedIds.contains(track.id),
            ),
          )
          .toList(growable: false),
      playlists: playlists.map(realPlaylistCollection).toList(growable: false),
      artists: artists.map(realArtistCollection).toList(growable: false),
      albums: albums.map(realAlbumCollection).toList(growable: false),
    );
  }

  Future<void> _editRealPlaylist(MockCollection collection) async {
    final nameController = TextEditingController(text: collection.title);
    final descController = TextEditingController(
      text: collection.description ?? '',
    );
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
          title: const Text(
            '编辑详情',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: nameController,
                  autofocus: true,
                  maxLength: 40,
                  style: const TextStyle(color: SpotifyTokens.textBase),
                  decoration: const InputDecoration(
                    labelText: '名称',
                    labelStyle: TextStyle(color: SpotifyTokens.textSubdued),
                    counterStyle: TextStyle(color: SpotifyTokens.textSubdued),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descController,
                  maxLength: 1000,
                  maxLines: 4,
                  style: const TextStyle(color: SpotifyTokens.textBase),
                  decoration: const InputDecoration(
                    labelText: '简介',
                    labelStyle: TextStyle(color: SpotifyTokens.textSubdued),
                    hintText: '添加可选描述',
                    hintStyle: TextStyle(color: SpotifyTokens.textSubdued),
                    counterStyle: TextStyle(color: SpotifyTokens.textSubdued),
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(
                dialogContext,
              ).pop((nameController.text, descController.text)),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
    nameController.dispose();
    descController.dispose();
    if (result == null) return;
    final name = result.$1.trim();
    final description = result.$2.trim();
    if (name.isEmpty) {
      showMockToast('歌单名不能为空');
      return;
    }
    if (name == collection.title &&
        description == (collection.description ?? '')) {
      return;
    }
    try {
      await ref
          .read(onlineActionsProvider)
          .updateNeteasePlaylist(
            playlistId: collection.id,
            name: name,
            description: description,
          );
      if (!mounted) return;
      setState(() {
        if (_collection?.id == collection.id) {
          _collection = MockCollection(
            id: collection.id,
            title: name,
            subtitle: collection.subtitle,
            kind: collection.kind,
            color: collection.color,
            icon: collection.icon,
            tracks: collection.tracks,
            coverUrl: collection.coverUrl,
            onlineSource: collection.onlineSource,
            ownedByViewer: collection.ownedByViewer,
            description: description,
          );
        }
      });
      showMockToast('已保存歌单详情');
    } catch (error) {
      if (mounted) showMockToast('保存失败：$error');
    }
  }

  Future<void> _deleteRealPlaylist(MockCollection collection) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
          title: const Text(
            '删除播放列表',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          content: Text(
            '确定删除「${collection.title}」吗？此操作无法撤销。',
            style: const TextStyle(color: SpotifyTokens.textSubdued),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(onlineActionsProvider)
          .deleteNeteasePlaylist(playlistId: collection.id);
      if (!mounted) return;
      showMockToast('已删除播放列表');
      _back();
    } catch (error) {
      if (mounted) showMockToast('删除失败：$error');
    }
  }

  Widget _buildMainContent({
    required MockTrack current,
    required Duration position,
    required Duration duration,
  }) {
    final realSearch =
        _realMode &&
            _route == _MockRoute.search &&
            _searchQuery.trim().isNotEmpty
        ? _buildRealSearchData()
        : null;
    return switch (_route) {
      _MockRoute.home =>
        _realMode
            ? _buildRealHomePage(current)
            : MockHomePage(
                onOpen: _openCollection,
                onPlay: _playCollection,
                onShowAll: _openMore,
                currentTrackId: current.id,
              ),
      _MockRoute.search => MockSearchPage(
        query: _searchQuery,
        onOpen: (collection) {
          _rememberSearch(_searchQuery);
          _openCollection(collection);
        },
        onPlay: (collection) {
          _rememberSearch(_searchQuery);
          _playCollection(collection);
        },
        currentTrackId: current.id,
        recentSearches: _recentSearches,
        onSearch: _openSearch,
        onRemoveRecent: (value) =>
            setState(() => _recentSearches.remove(value)),
        onClearRecent: () => setState(_recentSearches.clear),
        onOpenMood: _openMood,
        filter: _searchFilters[_searchQuery] ?? 0,
        onFilterChanged: (value) =>
            setState(() => _searchFilters[_searchQuery] = value),
        realTracks: realSearch?.tracks,
        realPlaylists: realSearch?.playlists,
        realArtists: realSearch?.artists,
        realAlbums: realSearch?.albums,
      ),
      _MockRoute.collection => MockCollectionPage(
        collection: _collection ?? mockCollections.first,
        currentTrackId: current.id,
        onPlay: _playCollection,
        onOpen: _openCollection,
        onShowAll: _openMore,
        onPlayTrack: _realMode ? _playRealAt : null,
        onEditPlaylist: _realMode ? _editRealPlaylist : null,
        onDeletePlaylist: _realMode ? _deleteRealPlaylist : null,
      ),
      _MockRoute.settings =>
        _realMode
            ? SpotifySettingsPage(
                onImport: () => _navigate(_MockRoute.transfer),
                onDownloads: () => _navigate(_MockRoute.downloads),
              )
            : MockSettingsPage(
                onDownloads: () => _navigate(_MockRoute.downloads),
                onTransfer: () => _navigate(_MockRoute.transfer),
              ),
      _MockRoute.more => MockMorePage(
        title: _moreTitle ?? '全部',
        items: _moreItems,
        onOpen: _openCollection,
        onPlay: _playCollection,
      ),
      _MockRoute.mood => MockMoodPage(
        title: _moodTitle ?? '氛围',
        shelves: _moodShelves,
        onOpen: _openCollection,
        onPlay: _playCollection,
        onShowAll: _openMore,
      ),
      _MockRoute.explore => MockExplorePage(
        onOpen: _openCollection,
        onPlay: _playCollection,
        onShowAll: _openMore,
      ),
      _MockRoute.downloads => MockDownloadsPage(
        currentTrackId: current.id,
        onPlay: _playCollection,
      ),
      _MockRoute.transfer => const MockTransferPage(),
      _MockRoute.user => SpotifyUserPage(
        onOpen: _openCollection,
        onPlay: _playCollection,
      ),
      _MockRoute.lyrics => MockLyricsPage(
        track: current,
        position: position,
        duration: duration,
        onBack: _back,
        onFullscreen: () => setState(() {
          _fullscreen = true;
          _fullscreenLyrics = true;
        }),
      ),
    };
  }
}

class _MockResizer extends StatefulWidget {
  const _MockResizer({super.key, required this.onDrag, this.onDragStart});

  final ValueChanged<double> onDrag;
  final VoidCallback? onDragStart;

  @override
  State<_MockResizer> createState() => _MockResizerState();
}

class _MockResizerState extends State<_MockResizer> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => widget.onDragStart?.call(),
        onHorizontalDragUpdate: (details) => widget.onDrag(details.delta.dx),
        child: SizedBox(
          width: 8,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 1,
              height: _hovered ? 96 : 32,
              color: _hovered
                  ? SpotifyTokens.textBase
                  : SpotifyTokens.essentialSubdued.withValues(alpha: .4),
            ),
          ),
        ),
      ),
    );
  }
}

class _MockTopBar extends StatelessWidget {
  const _MockTopBar({
    required this.window,
    required this.controller,
    required this.searchFocusNode,
    required this.onBack,
    required this.onForward,
    required this.canBack,
    required this.canForward,
    required this.onHome,
    required this.homeActive,
    required this.browseActive,
    required this.onQueryChanged,
    required this.onSearch,
    required this.onSettings,
    required this.onProfile,
    required this.userAvatarUrl,
    required this.onShortcuts,
  });

  final WindowService window;
  final TextEditingController controller;
  final FocusNode searchFocusNode;
  final VoidCallback onBack;
  final VoidCallback onForward;
  final bool canBack;
  final bool canForward;
  final VoidCallback onHome;
  final bool homeActive;
  final bool browseActive;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onSearch;
  final VoidCallback onSettings;
  final VoidCallback? onProfile;
  final String? userAvatarUrl;
  final VoidCallback onShortcuts;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (_) => window.startDragging(),
            onDoubleTap: window.toggleMaximize,
          ),
        ),
        Positioned(
          left: 12,
          top: 0,
          bottom: 0,
          child: Row(
            children: <Widget>[
              _TrafficLight(
                color: const Color(0xFFFF5F57),
                onTap: window.close,
                icon: Icons.close,
              ),
              const SizedBox(width: 8),
              _TrafficLight(
                color: const Color(0xFFFFBD2E),
                onTap: window.minimize,
                icon: Icons.remove,
              ),
              const SizedBox(width: 8),
              _TrafficLight(
                color: const Color(0xFF28C840),
                onTap: window.toggleMaximize,
                icon: Icons.open_in_full,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 80),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: SpotifyTokens.topBarNavWidth,
                child: Row(
                  children: <Widget>[
                    _CircleButton(
                      icon: Icons.chevron_left,
                      tooltip: '后退',
                      onTap: onBack,
                      dimmed: !canBack,
                    ),
                    const SizedBox(width: 8),
                    _CircleButton(
                      icon: Icons.chevron_right,
                      tooltip: '前进',
                      onTap: onForward,
                      dimmed: !canForward,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: SpotifyTokens.topBarCenterMaxWidth,
                    ),
                    child: Row(
                      children: <Widget>[
                        _HomeButton(onTap: onHome, active: homeActive),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MockSearchBox(
                            controller: controller,
                            focusNode: searchFocusNode,
                            browseActive: browseActive,
                            onChanged: onQueryChanged,
                            onSubmitted: onSearch,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              _MockAvatarMenu(
                onSettings: onSettings,
                onProfile: onProfile,
                userAvatarUrl: userAvatarUrl,
                onShortcuts: onShortcuts,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MockSearchBox extends StatefulWidget {
  const _MockSearchBox({
    required this.controller,
    required this.focusNode,
    required this.browseActive,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool browseActive;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  State<_MockSearchBox> createState() => _MockSearchBoxState();
}

class _MockSearchBoxState extends State<_MockSearchBox> {
  FocusNode get _focusNode => widget.focusNode;
  bool _hovered = false;
  bool _focused = false;
  bool _browseHovered = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    if (_focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _hovered || _focused;
    final background = active
        ? SpotifyTokens.backgroundElevatedHighlight
        : SpotifyTokens.backgroundElevatedBase;
    final borderColor = _focused
        ? SpotifyTokens.textBase
        : _hovered
        ? SpotifyTokens.borderSubtle
        : Colors.transparent;
    final iconColor = _focused
        ? SpotifyTokens.textBase
        : SpotifyTokens.textSubdued;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        height: SpotifyTokens.searchBoxHeight,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(500),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(500),
          border: Border.all(color: borderColor, width: _focused ? 2 : 1),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.search, color: iconColor, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                style: const TextStyle(
                  color: SpotifyTokens.textBase,
                  fontSize: 16,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: '你想播放什么？',
                  hintStyle: TextStyle(
                    color: SpotifyTokens.textSubdued,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            if (widget.controller.text.isNotEmpty) ...<Widget>[
              const SizedBox(width: 4),
              SizedBox(
                width: 32,
                height: 32,
                child: IconButton(
                  tooltip: '清除搜索',
                  icon: const Icon(Icons.close, size: 16),
                  color: SpotifyTokens.textSubdued,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    widget.controller.clear();
                    widget.onChanged('');
                    _focusNode.requestFocus();
                  },
                ),
              ),
            ],
            const SizedBox(width: 12),
            Container(
              width: 1,
              height: 24,
              color: SpotifyTokens.essentialSubdued,
            ),
            const SizedBox(width: 12),
            MouseRegion(
              onEnter: (_) => setState(() => _browseHovered = true),
              onExit: (_) => setState(() => _browseHovered = false),
              child: SizedBox(
                width: 32,
                height: 32,
                child: IconButton(
                  tooltip: '浏览',
                  icon: Icon(
                    widget.browseActive
                        ? Icons.explore
                        : Icons.explore_outlined,
                    size: 20,
                    color: widget.browseActive || _browseHovered
                        ? SpotifyTokens.textBase
                        : iconColor,
                  ),
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    widget.controller.clear();
                    widget.onSubmitted('');
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MockAvatarMenu extends StatefulWidget {
  const _MockAvatarMenu({
    required this.onSettings,
    required this.onProfile,
    required this.userAvatarUrl,
    required this.onShortcuts,
  });

  final VoidCallback onSettings;
  final VoidCallback? onProfile;
  final String? userAvatarUrl;
  final VoidCallback onShortcuts;

  @override
  State<_MockAvatarMenu> createState() => _MockAvatarMenuState();
}

class _MockAvatarMenuState extends State<_MockAvatarMenu> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: PopupMenuButton<String>(
        tooltip: '账号',
        onSelected: (value) {
          if (value == 'profile') widget.onProfile?.call();
          if (value == 'settings') widget.onSettings();
          if (value == 'shortcuts') widget.onShortcuts();
        },
        itemBuilder: (_) => <PopupMenuEntry<String>>[
          if (widget.onProfile != null)
            const PopupMenuItem<String>(value: 'profile', child: Text('用户详情')),
          const PopupMenuItem<String>(value: 'settings', child: Text('设置')),
          const PopupMenuItem<String>(value: 'shortcuts', child: Text('键盘快捷键')),
        ],
        child: Container(
          width: SpotifyTokens.avatarSize,
          height: SpotifyTokens.avatarSize,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _hovered
                ? SpotifyTokens.backgroundElevatedHighlight
                : SpotifyTokens.backgroundElevatedBase,
            shape: BoxShape.circle,
          ),
          clipBehavior: Clip.antiAlias,
          child: (widget.userAvatarUrl?.trim().isNotEmpty ?? false)
              ? MockArtwork(
                  color: SpotifyTokens.backgroundElevatedHighlight,
                  icon: Icons.person,
                  size: SpotifyTokens.avatarSize,
                  circular: true,
                  coverUrl: widget.userAvatarUrl,
                )
              : Icon(
                  Icons.person,
                  size: 20,
                  color: _hovered
                      ? SpotifyTokens.textBase
                      : SpotifyTokens.textSubdued,
                ),
        ),
      ),
    );
  }
}

class _TrafficLight extends StatefulWidget {
  const _TrafficLight({
    required this.color,
    required this.onTap,
    required this.icon,
  });

  final Color color;
  final VoidCallback onTap;
  final IconData icon;

  @override
  State<_TrafficLight> createState() => _TrafficLightState();
}

class _TrafficLightState extends State<_TrafficLight> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
          ),
          child: _hovered
              ? Icon(widget.icon, size: 8, color: Colors.black54)
              : null,
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.dimmed = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: .7),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 32,
            child: Icon(
              icon,
              color: dimmed
                  ? SpotifyTokens.textBase.withValues(alpha: .3)
                  : SpotifyTokens.textBase,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeButton extends StatefulWidget {
  const _HomeButton({required this.onTap, required this.active});

  final VoidCallback onTap;
  final bool active;

  @override
  State<_HomeButton> createState() => _HomeButtonState();
}

class _HomeButtonState extends State<_HomeButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.04 : 1,
        duration: const Duration(milliseconds: 100),
        child: Material(
          color: _hovered
              ? SpotifyTokens.backgroundElevatedHighlight
              : SpotifyTokens.backgroundElevatedBase,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onTap,
            child: SizedBox.square(
              dimension: SpotifyTokens.homeButtonSize,
              child: Icon(
                widget.active ? Icons.home : Icons.home_outlined,
                color: _hovered || widget.active
                    ? SpotifyTokens.textBase
                    : SpotifyTokens.textSubdued,
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MockLibrary extends StatefulWidget {
  const _MockLibrary({
    super.key,
    required this.collapsed,
    required this.onToggle,
    required this.onOpen,
    required this.onImport,
    this.onCreatePlaylist,
    this.items,
  });

  final bool collapsed;
  final VoidCallback onToggle;
  final ValueChanged<MockCollection> onOpen;
  final VoidCallback onImport;
  final VoidCallback? onCreatePlaylist;
  final List<MockCollection>? items;

  @override
  State<_MockLibrary> createState() => _MockLibraryState();
}

class _MockLibraryState extends State<_MockLibrary> {
  int _filter = 0;
  bool _searchOpen = false;
  String _sort = '最近播放';
  String _view = '列表';
  String _query = '';
  bool _headerHovered = false;
  bool _searchHovered = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseItems =
        widget.items ??
        <MockCollection>[
          const MockCollection(
            id: 'downloads',
            title: '已下载',
            subtitle: '播放列表',
            kind: MockKind.downloaded,
            color: Color(0xFF105C34),
            icon: Icons.download_done,
            tracks: <MockTrack>[],
          ),
          ...mockLibrary,
        ];
    var visible = baseItems
        .where((item) {
          return switch (_filter) {
            1 => item.kind == MockKind.playlist,
            2 => item.kind == MockKind.artist,
            3 => item.kind == MockKind.album,
            _ => true,
          };
        })
        .where((item) {
          final query = _query.trim().toLowerCase();
          if (query.isEmpty) return true;
          return item.title.toLowerCase().contains(query) ||
              item.subtitle.toLowerCase().contains(query);
        })
        .toList(growable: false);
    if (_sort == '字母顺序') {
      visible = List<MockCollection>.of(visible)
        ..sort((a, b) => a.title.compareTo(b.title));
    } else if (_sort == '创建者') {
      visible = List<MockCollection>.of(visible)
        ..sort((a, b) => a.subtitle.compareTo(b.subtitle));
    }

    if (widget.collapsed) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          color: SpotifyTokens.backgroundBase,
          borderRadius: SpotifyTokens.radiusLarger2All,
        ),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: <Widget>[
                  _MockLibraryIconButton(
                    tooltip: '展开音乐库',
                    icon: Icons.library_music_outlined,
                    onTap: widget.onToggle,
                  ),
                  const SizedBox(height: 8),
                  _MockCreateButton(
                    iconOnly: true,
                    onImport: widget.onImport,
                    onCreatePlaylist: widget.onCreatePlaylist,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
                children: <Widget>[
                  for (final item in visible)
                    Tooltip(
                      message: item.title,
                      child: InkWell(
                        borderRadius: SpotifyTokens.radiusLargerAll,
                        onTap: () => widget.onOpen(item),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: MockArtwork(
                            color: item.color,
                            icon: item.icon,
                            size: SpotifyTokens.libraryItemArtworkSize,
                            circular: item.kind == MockKind.artist,
                            coverUrl: item.coverUrl,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: SpotifyTokens.libraryHeaderHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: MouseRegion(
                      onEnter: (_) => setState(() => _headerHovered = true),
                      onExit: (_) => setState(() => _headerHovered = false),
                      child: InkWell(
                        borderRadius: SpotifyTokens.radiusLargerAll,
                        onTap: widget.onToggle,
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.library_music_outlined,
                              color: _headerHovered
                                  ? SpotifyTokens.textBase
                                  : SpotifyTokens.textSubdued,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '你的音乐库',
                              style: TextStyle(
                                color: _headerHovered
                                    ? SpotifyTokens.textBase
                                    : SpotifyTokens.textSubdued,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _MockCreateButton(
                    onImport: widget.onImport,
                    onCreatePlaylist: widget.onCreatePlaylist,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  if (_filter != 0) ...<Widget>[
                    _MockChip(
                      label: '清除筛选',
                      selected: false,
                      roundClear: true,
                      onTap: () => setState(() => _filter = 0),
                    ),
                    const SizedBox(width: 8),
                  ],
                  for (var index = 1; index < 4; index++) ...<Widget>[
                    if (index > 1) const SizedBox(width: 8),
                    _MockChip(
                      label: const <String>['', '播放列表', '艺术家', '专辑'][index],
                      selected: _filter == index,
                      onTap: () => setState(
                        () => _filter = _filter == index ? 0 : index,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: <Widget>[
                if (!_searchOpen)
                  MouseRegion(
                    onEnter: (_) => setState(() => _searchHovered = true),
                    onExit: (_) => setState(() => _searchHovered = false),
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        tooltip: '搜索音乐库',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        style: IconButton.styleFrom(
                          backgroundColor: _searchHovered
                              ? SpotifyTokens.tintedBase
                              : Colors.transparent,
                        ),
                        icon: Icon(
                          Icons.search,
                          size: 24,
                          color: _searchHovered
                              ? SpotifyTokens.textBase
                              : SpotifyTokens.textSubdued,
                        ),
                        onPressed: () =>
                            setState(() => _searchOpen = !_searchOpen),
                      ),
                    ),
                  )
                else ...<Widget>[
                  Expanded(
                    child: Container(
                      height: SpotifyTokens.librarySearchHeight,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: SpotifyTokens.tintedHighlight,
                        borderRadius: SpotifyTokens.radiusBaseAll,
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.search,
                            size: 14,
                            color: SpotifyTokens.textSubdued,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              autofocus: true,
                              onChanged: (value) =>
                                  setState(() => _query = value),
                              style: const TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 14,
                              ),
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: '搜索音乐库',
                                hintStyle: TextStyle(
                                  color: SpotifyTokens.textSubdued,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          if (_query.isNotEmpty)
                            InkWell(
                              onTap: () => setState(() {
                                _searchController.clear();
                                _query = '';
                              }),
                              child: const Icon(
                                Icons.close,
                                size: 14,
                                color: SpotifyTokens.textSubdued,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (!_searchOpen) const Spacer(),
                _MockSortMenu(
                  sort: _sort,
                  view: _view,
                  onSelected: (value) {
                    const sorts = <String>['最近播放', '字母顺序', '创建者'];
                    const views = <String>['紧凑', '列表', '网格'];
                    if (sorts.contains(value)) {
                      setState(() => _sort = value);
                    } else if (views.contains(value)) {
                      setState(() => _view = value);
                    }
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: _view == '网格'
                ? LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          final inner = constraints.maxWidth - 8;
                          final columns =
                              ((inner + 8) /
                                      (SpotifyTokens.libraryGridMinTileWidth +
                                          8))
                                  .floor()
                                  .clamp(1, 8);
                          final tileWidth =
                              (inner - 8 * (columns - 1)) / columns;
                          return GridView.builder(
                            padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                  mainAxisExtent: tileWidth + 48,
                                ),
                            itemCount: visible.length,
                            itemBuilder: (BuildContext context, int index) {
                              final item = visible[index];
                              return _MockLibraryGridCard(
                                item: item,
                                onTap: () => widget.onOpen(item),
                              );
                            },
                          );
                        },
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
                    itemCount: visible.length,
                    itemBuilder: (BuildContext context, int index) {
                      final item = visible[index];
                      return _MockLibraryRow(
                        item: item,
                        active: index == 0,
                        compact: _view == '紧凑',
                        onTap: () => widget.onOpen(item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _MockLibraryIconButton extends StatefulWidget {
  const _MockLibraryIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<_MockLibraryIconButton> createState() => _MockLibraryIconButtonState();
}

class _MockLibraryIconButtonState extends State<_MockLibraryIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: SizedBox(
        width: 32,
        height: 32,
        child: IconButton(
          tooltip: widget.tooltip,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          style: IconButton.styleFrom(
            backgroundColor: _hovered
                ? SpotifyTokens.tintedBase
                : Colors.transparent,
          ),
          icon: Icon(
            widget.icon,
            size: 24,
            color: _hovered
                ? SpotifyTokens.textBase
                : SpotifyTokens.textSubdued,
          ),
          onPressed: widget.onTap,
        ),
      ),
    );
  }
}

class _MockCreateButton extends StatefulWidget {
  const _MockCreateButton({
    this.iconOnly = false,
    this.onImport,
    this.onCreatePlaylist,
  });

  final bool iconOnly;
  final VoidCallback? onImport;
  final VoidCallback? onCreatePlaylist;

  @override
  State<_MockCreateButton> createState() => _MockCreateButtonState();
}

class _MockCreateButtonState extends State<_MockCreateButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: PopupMenuButton<String>(
        tooltip: '创建',
        padding: EdgeInsets.zero,
        color: SpotifyTokens.backgroundElevatedHighlight,
        onSelected: (value) {
          if (value == 'import') {
            widget.onImport?.call();
            return;
          }
          if (value == 'playlist' && widget.onCreatePlaylist != null) {
            widget.onCreatePlaylist!.call();
            return;
          }
          showMockToast(value == 'playlist' ? '已创建播放列表' : '已创建文件夹');
        },
        itemBuilder: (_) => const <PopupMenuEntry<String>>[
          PopupMenuItem<String>(value: 'playlist', child: Text('创建播放列表')),
          PopupMenuItem<String>(value: 'folder', child: Text('创建文件夹')),
          PopupMenuDivider(),
          PopupMenuItem<String>(value: 'import', child: Text('从 Spotify 导入')),
        ],
        child: Container(
          height: 32,
          width: widget.iconOnly ? 32 : null,
          padding: widget.iconOnly
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(12, 0, 16, 0),
          decoration: BoxDecoration(
            color: _hovered
                ? SpotifyTokens.tintedHighlight
                : SpotifyTokens.tintedBase,
            borderRadius: BorderRadius.circular(500),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Icon(Icons.add, size: 16),
              if (!widget.iconOnly) ...<Widget>[
                const SizedBox(width: 6),
                const Text(
                  '创建',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MockSortMenu extends StatefulWidget {
  const _MockSortMenu({
    required this.sort,
    required this.view,
    required this.onSelected,
  });

  final String sort;
  final String view;
  final ValueChanged<String> onSelected;

  @override
  State<_MockSortMenu> createState() => _MockSortMenuState();
}

class _MockSortMenuState extends State<_MockSortMenu> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = _hovered ? SpotifyTokens.textBase : SpotifyTokens.textSubdued;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: PopupMenuButton<String>(
        tooltip: '排序和视图',
        padding: EdgeInsets.zero,
        color: SpotifyTokens.backgroundElevatedHighlight,
        onSelected: widget.onSelected,
        itemBuilder: (_) => const <PopupMenuEntry<String>>[
          PopupMenuItem<String>(value: '最近播放', child: Text('最近播放')),
          PopupMenuItem<String>(value: '字母顺序', child: Text('字母顺序')),
          PopupMenuItem<String>(value: '创建者', child: Text('创建者')),
          PopupMenuDivider(),
          PopupMenuItem<String>(value: '紧凑', child: Text('紧凑')),
          PopupMenuItem<String>(value: '列表', child: Text('列表')),
          PopupMenuItem<String>(value: '网格', child: Text('网格')),
        ],
        child: AnimatedScale(
          scale: _hovered ? 1.04 : 1,
          duration: const Duration(milliseconds: 100),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(widget.sort, style: TextStyle(color: color, fontSize: 14)),
                const SizedBox(width: 6),
                Icon(
                  widget.view == '网格'
                      ? Icons.grid_view
                      : widget.view == '紧凑'
                      ? Icons.view_list
                      : Icons.format_list_bulleted,
                  size: 16,
                  color: color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MockLibraryGridCard extends StatefulWidget {
  const _MockLibraryGridCard({required this.item, required this.onTap});

  final MockCollection item;
  final VoidCallback onTap;

  @override
  State<_MockLibraryGridCard> createState() => _MockLibraryGridCardState();
}

class _MockLibraryGridCardState extends State<_MockLibraryGridCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered ? SpotifyTokens.tintedBase : Colors.transparent,
        borderRadius: SpotifyTokens.radiusLargerAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AspectRatio(
                  aspectRatio: 1,
                  child: MockArtwork(
                    color: item.color,
                    icon: item.icon,
                    size: 100,
                    circular: item.kind == MockKind.artist,
                    coverUrl: item.coverUrl,
                    shadow: const <BoxShadow>[SpotifyTokens.cardShadow],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 20,
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 14,
                    ),
                  ),
                ),
                Text(
                  item.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SpotifyTokens.textSubdued,
                    fontSize: 13,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MockChip extends StatelessWidget {
  const _MockChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.roundClear = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool roundClear;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? SpotifyTokens.textBase : SpotifyTokens.tintedBase,
      borderRadius: BorderRadius.circular(500),
      child: InkWell(
        borderRadius: BorderRadius.circular(500),
        onTap: onTap,
        child: SizedBox(
          height: 32,
          width: roundClear ? 32 : null,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: roundClear ? 0 : 12),
            child: Center(
              child: roundClear
                  ? const Icon(
                      Icons.close,
                      size: 12,
                      color: SpotifyTokens.textBase,
                    )
                  : Text(
                      label,
                      style: TextStyle(
                        color: selected
                            ? SpotifyTokens.black
                            : SpotifyTokens.textBase,
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MockLibraryRow extends StatefulWidget {
  const _MockLibraryRow({
    required this.item,
    required this.active,
    required this.onTap,
    this.compact = false,
  });

  final MockCollection item;
  final bool active;
  final VoidCallback onTap;
  final bool compact;

  @override
  State<_MockLibraryRow> createState() => _MockLibraryRowState();
}

class _MockLibraryRowState extends State<_MockLibraryRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final compact = widget.compact;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: widget.active
            ? SpotifyTokens.tintedHighlight
            : _hovered
            ? SpotifyTokens.tintedBase
            : Colors.transparent,
        borderRadius: SpotifyTokens.radiusLargerAll,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: SpotifyTokens.radiusLargerAll,
          child: compact
              ? ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: SpotifyTokens.libraryCompactMinHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        Flexible(
                          flex: 2,
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SpotifyTokens.textBase,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          '•',
                          style: TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SpotifyTokens.textSubdued,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: <Widget>[
                      MockArtwork(
                        color: item.color,
                        icon: item.icon,
                        size: SpotifyTokens.libraryItemArtworkSize,
                        circular: item.kind == MockKind.artist,
                        coverUrl: item.coverUrl,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                color: SpotifyTokens.textBase,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                color: SpotifyTokens.textSubdued,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _MockMainPanel extends StatelessWidget {
  const _MockMainPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: ClipRRect(
        borderRadius: SpotifyTokens.radiusLarger2All,
        child: child,
      ),
    );
  }
}

class _MockRightPanel extends StatelessWidget {
  const _MockRightPanel({
    required this.panel,
    required this.current,
    required this.queue,
    required this.index,
    required this.position,
    required this.liked,
    required this.onClose,
    required this.onShowQueue,
    required this.onShowNowPlaying,
    required this.onPlayAt,
    required this.onRemoveAt,
    required this.onToggleLike,
    required this.onToggleTrackLike,
    required this.onIsLiked,
    required this.onPlayNextTrack,
    required this.onAddToQueueTrack,
    required this.onGoArtistTrack,
    required this.onGoAlbumTrack,
    required this.onSaveToPlaylist,
    required this.onOpenLyrics,
    required this.onFullscreenLyrics,
    required this.onReorder,
  });

  final _MockPanel panel;
  final MockTrack current;
  final List<MockTrack> queue;
  final int index;
  final Duration position;
  final bool liked;
  final VoidCallback onClose;
  final ValueChanged<MockTrack> onSaveToPlaylist;
  final VoidCallback onShowQueue;
  final VoidCallback onShowNowPlaying;
  final ValueChanged<int> onPlayAt;
  final ValueChanged<int> onRemoveAt;
  final VoidCallback onToggleLike;
  final ValueChanged<MockTrack> onToggleTrackLike;
  final bool Function(MockTrack) onIsLiked;
  final ValueChanged<MockTrack> onPlayNextTrack;
  final ValueChanged<MockTrack> onAddToQueueTrack;
  final ValueChanged<MockTrack> onGoArtistTrack;
  final ValueChanged<MockTrack> onGoAlbumTrack;
  final VoidCallback onOpenLyrics;
  final VoidCallback onFullscreenLyrics;
  final ReorderCallback onReorder;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: switch (panel) {
        _MockPanel.nowPlaying => _MockNowPlaying(
          current: current,
          upNext: queue.skip(index + 1).take(3).toList(growable: false),
          position: position,
          liked: liked,
          onClose: onClose,
          onSaveToPlaylist: onSaveToPlaylist,
          onShowQueue: onShowQueue,
          onToggleLike: onToggleLike,
          onPlayCurrent: () => onPlayAt(index),
          onPlayAt: (offset) => onPlayAt(index + 1 + offset),
          onRemoveAt: (offset) => onRemoveAt(index + 1 + offset),
          onToggleTrackLike: onToggleTrackLike,
          onIsLiked: onIsLiked,
          onPlayNextTrack: onPlayNextTrack,
          onAddToQueueTrack: onAddToQueueTrack,
          onGoArtistTrack: onGoArtistTrack,
          onGoAlbumTrack: onGoAlbumTrack,
          onOpenLyrics: onOpenLyrics,
          onFullscreenLyrics: onFullscreenLyrics,
        ),
        _MockPanel.queue => _MockQueue(
          queue: queue,
          index: index,
          onSaveToPlaylist: onSaveToPlaylist,
          onClose: onClose,
          onShowNowPlaying: onShowNowPlaying,
          onPlayAt: onPlayAt,
          onRemoveAt: onRemoveAt,
          onToggleTrackLike: onToggleTrackLike,
          onIsLiked: onIsLiked,
          onPlayNextTrack: onPlayNextTrack,
          onAddToQueueTrack: onAddToQueueTrack,
          onGoArtistTrack: onGoArtistTrack,
          onGoAlbumTrack: onGoAlbumTrack,
          onReorder: onReorder,
        ),
      },
    );
  }
}

class _MockNowPlaying extends StatelessWidget {
  const _MockNowPlaying({
    required this.current,
    required this.upNext,
    required this.position,
    required this.liked,
    required this.onClose,
    required this.onSaveToPlaylist,
    required this.onShowQueue,
    required this.onToggleLike,
    required this.onPlayCurrent,
    required this.onPlayAt,
    required this.onRemoveAt,
    required this.onToggleTrackLike,
    required this.onIsLiked,
    required this.onPlayNextTrack,
    required this.onAddToQueueTrack,
    required this.onGoArtistTrack,
    required this.onGoAlbumTrack,
    required this.onOpenLyrics,
    required this.onFullscreenLyrics,
  });

  final MockTrack current;
  final List<MockTrack> upNext;
  final Duration position;
  final bool liked;
  final VoidCallback onClose;
  final ValueChanged<MockTrack> onSaveToPlaylist;
  final VoidCallback onShowQueue;
  final VoidCallback onToggleLike;
  final VoidCallback onPlayCurrent;
  final ValueChanged<int> onPlayAt;
  final ValueChanged<int> onRemoveAt;
  final ValueChanged<MockTrack> onToggleTrackLike;
  final bool Function(MockTrack) onIsLiked;
  final ValueChanged<MockTrack> onPlayNextTrack;
  final ValueChanged<MockTrack> onAddToQueueTrack;
  final ValueChanged<MockTrack> onGoArtistTrack;
  final ValueChanged<MockTrack> onGoAlbumTrack;
  final VoidCallback onOpenLyrics;
  final VoidCallback onFullscreenLyrics;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: SpotifyTokens.rightPanelHeaderHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: InkWell(
                    onTap: () => onGoAlbumTrack(current),
                    child: Text(
                      current.album,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Builder(
                  builder: (BuildContext buttonContext) => IconButton(
                    tooltip: '更多',
                    icon: const Icon(Icons.more_horiz, size: 20),
                    color: SpotifyTokens.textSubdued,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: () => _showMockTrackMenu(
                      buttonContext,
                      current,
                      liked: liked,
                      onPlay: onPlayCurrent,
                      onPlayNext: () => onPlayNextTrack(current),
                      onAddQueue: () => onAddToQueueTrack(current),
                      onAddToPlaylist: () => onSaveToPlaylist(current),
                      onLike: onToggleLike,
                      onGoArtist: () => onGoArtistTrack(current),
                      onGoAlbum: () => onGoAlbumTrack(current),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  icon: const Icon(Icons.close, size: 20),
                  color: SpotifyTokens.textSubdued,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: onClose,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: <Widget>[
              AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return MockArtwork(
                      color: current.color,
                      icon: Icons.music_note,
                      size: constraints.maxWidth,
                      coverUrl: current.coverUrl,
                      radius: SpotifyTokens.radiusLarger2All,
                      shadow: const <BoxShadow>[SpotifyTokens.cardShadow],
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          current.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: SpotifyTokens.npTitleSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.24,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          current.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: '添加到播放列表',
                    icon: const Icon(Icons.add_circle_outline, size: 24),
                    color: SpotifyTokens.textSubdued,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: () => onSaveToPlaylist(current),
                  ),
                  IconButton(
                    tooltip: '喜欢',
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                      size: 24,
                      color: liked
                          ? SpotifyTokens.green
                          : SpotifyTokens.textSubdued,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: onToggleLike,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: SpotifyTokens.lyricsBackground,
                  borderRadius: SpotifyTokens.radiusLarger2All,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: InkWell(
                            onTap: onOpenLyrics,
                            child: const Text(
                              '歌词',
                              style: TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: onFullscreenLyrics,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const Text('全屏'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SpotifyNowPlayingLyrics(
                      track: current,
                      position: position,
                      onOpen: onOpenLyrics,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SpotifyAboutArtistCard(
                track: current,
                onOpen: () => onGoArtistTrack(current),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: const BoxDecoration(
                  color: SpotifyTokens.backgroundElevatedBase,
                  borderRadius: SpotifyTokens.radiusLarger2All,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                      child: Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              '接下来',
                              style: TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: onShowQueue,
                            style: TextButton.styleFrom(
                              foregroundColor: SpotifyTokens.textSubdued,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('打开队列'),
                          ),
                        ],
                      ),
                    ),
                    if (upNext.isEmpty)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          '队列里没有更多歌曲。',
                          style: TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 14,
                          ),
                        ),
                      )
                    else
                      for (var index = 0; index < upNext.length; index++)
                        _MockQueueRow(
                          track: upNext[index],
                          padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
                          liked: onIsLiked(upNext[index]),
                          onTap: () => onPlayAt(index),
                          onPlayNext: () => onPlayAt(index),
                          onAddQueue: () => onAddToQueueTrack(upNext[index]),
                          onAddToPlaylist: () =>
                              onSaveToPlaylist(upNext[index]),
                          onLike: () => onToggleTrackLike(upNext[index]),
                          onRemove: () => onRemoveAt(index),
                          onGoArtist: () => onGoArtistTrack(upNext[index]),
                          onGoAlbum: () => onGoAlbumTrack(upNext[index]),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MockQueue extends StatelessWidget {
  const _MockQueue({
    required this.queue,
    required this.index,
    required this.onSaveToPlaylist,
    required this.onClose,
    required this.onShowNowPlaying,
    required this.onPlayAt,
    required this.onRemoveAt,
    required this.onToggleTrackLike,
    required this.onIsLiked,
    required this.onPlayNextTrack,
    required this.onAddToQueueTrack,
    required this.onGoArtistTrack,
    required this.onGoAlbumTrack,
    required this.onReorder,
  });

  final List<MockTrack> queue;
  final int index;
  final ValueChanged<MockTrack> onSaveToPlaylist;
  final VoidCallback onClose;
  final VoidCallback onShowNowPlaying;
  final ValueChanged<int> onPlayAt;
  final ValueChanged<int> onRemoveAt;
  final ValueChanged<MockTrack> onToggleTrackLike;
  final bool Function(MockTrack) onIsLiked;
  final ValueChanged<MockTrack> onPlayNextTrack;
  final ValueChanged<MockTrack> onAddToQueueTrack;
  final ValueChanged<MockTrack> onGoArtistTrack;
  final ValueChanged<MockTrack> onGoAlbumTrack;
  final ReorderCallback onReorder;

  @override
  Widget build(BuildContext context) {
    final nextCount = queue.isEmpty
        ? 0
        : (queue.length - index - 1).clamp(0, queue.length);
    final current = queue.isEmpty
        ? mockPlaceholderTrack
        : queue[index.clamp(0, queue.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: SpotifyTokens.rightPanelHeaderHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    '队列',
                    style: TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  icon: const Icon(Icons.close, size: 20),
                  color: SpotifyTokens.textSubdued,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: onClose,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 4),
                  child: Text(
                    '正在播放',
                    style: TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _MockQueueRow(
                  track: current,
                  active: true,
                  liked: onIsLiked(current),
                  onTap: () => onPlayAt(index),
                  onPlayNext: () => onPlayAt(index),
                  onAddQueue: () => onAddToQueueTrack(current),
                  onAddToPlaylist: () => onSaveToPlaylist(current),
                  onLike: () => onToggleTrackLike(current),
                  onGoArtist: () => onGoArtistTrack(current),
                  onGoAlbum: () => onGoAlbumTrack(current),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 16, 8, 4),
                  child: Text(
                    '接下来',
                    style: TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            itemCount: nextCount < 0 ? 0 : nextCount,
            onReorder: (int oldIndex, int newIndex) =>
                onReorder(oldIndex + index + 1, newIndex + index + 1),
            itemBuilder: (BuildContext context, int i) {
              final track = queue[index + 1 + i];
              return _MockQueueRow(
                key: ValueKey<String>('$i-${track.id}'),
                track: track,
                liked: onIsLiked(track),
                onTap: () => onPlayAt(index + 1 + i),
                onPlayNext: () => onPlayAt(index + 1 + i),
                onAddQueue: () => onAddToQueueTrack(track),
                onAddToPlaylist: () => onSaveToPlaylist(track),
                onLike: () => onToggleTrackLike(track),
                onRemove: () => onRemoveAt(index + 1 + i),
                onGoArtist: () => onGoArtistTrack(track),
                onGoAlbum: () => onGoAlbumTrack(track),
                trailing: ReorderableDragStartListener(
                  index: i,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.drag_handle,
                      size: 18,
                      color: SpotifyTokens.textSubdued,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MockQueueRow extends StatefulWidget {
  const _MockQueueRow({
    super.key,
    required this.track,
    required this.onTap,
    this.active = false,
    this.liked = false,
    this.trailing,
    this.padding = const EdgeInsets.all(8),
    this.onPlayNext,
    this.onAddQueue,
    this.onAddToPlaylist,
    this.onLike,
    this.onRemove,
    this.onGoArtist,
    this.onGoAlbum,
  });

  final MockTrack track;
  final VoidCallback onTap;
  final bool active;
  final bool liked;
  final Widget? trailing;
  final EdgeInsets padding;
  final VoidCallback? onPlayNext;
  final VoidCallback? onAddQueue;
  final VoidCallback? onAddToPlaylist;
  final VoidCallback? onLike;
  final VoidCallback? onRemove;
  final VoidCallback? onGoArtist;
  final VoidCallback? onGoAlbum;

  @override
  State<_MockQueueRow> createState() => _MockQueueRowState();
}

class _MockQueueRowState extends State<_MockQueueRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered ? SpotifyTokens.tintedBase : Colors.transparent,
        borderRadius: SpotifyTokens.radiusBaseAll,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: SpotifyTokens.radiusBaseAll,
          child: Padding(
            padding: widget.padding,
            child: Row(
              children: <Widget>[
                MockArtwork(
                  color: track.color,
                  icon: Icons.music_note,
                  size: SpotifyTokens.queueRowArtworkSize,
                  coverUrl: track.coverUrl,
                  radius: SpotifyTokens.radiusBaseAll,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.active
                              ? SpotifyTokens.green
                              : SpotifyTokens.textBase,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SpotifyTokens.textSubdued,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.trailing != null) widget.trailing!,
                SizedBox(
                  width: 24,
                  height: 24,
                  child: AnimatedOpacity(
                    opacity: _hovered ? 1 : 0,
                    duration: const Duration(milliseconds: 120),
                    child: Builder(
                      builder: (BuildContext buttonContext) => IconButton(
                        tooltip: '更多',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 24,
                          height: 24,
                        ),
                        icon: const Icon(
                          Icons.more_horiz,
                          size: 16,
                          color: SpotifyTokens.textSubdued,
                        ),
                        onPressed: () => _showMockTrackMenu(
                          buttonContext,
                          track,
                          liked: widget.liked,
                          onPlay: widget.onTap,
                          onPlayNext: widget.onPlayNext,
                          onAddQueue: widget.onAddQueue,
                          onAddToPlaylist: widget.onAddToPlaylist,
                          onLike: widget.onLike,
                          onRemove: widget.onRemove,
                          onGoArtist: widget.onGoArtist,
                          onGoAlbum: widget.onGoAlbum,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MockPlayerBar extends StatelessWidget {
  const _MockPlayerBar({
    required this.track,
    required this.playing,
    required this.position,
    required this.duration,
    required this.shuffle,
    required this.repeat,
    required this.volume,
    required this.liked,
    required this.panel,
    required this.onTogglePlay,
    required this.onPrevious,
    required this.onNext,
    required this.onSeek,
    required this.onVolume,
    required this.onShuffle,
    required this.onRepeat,
    required this.onLike,
    required this.onPlayNext,
    required this.onAddQueue,
    required this.onGoArtist,
    required this.onGoAlbum,
    required this.onNowPlaying,
    required this.onQueue,
    required this.onLyrics,
    required this.onFullscreen,
  });

  final MockTrack track;
  final bool playing;
  final Duration position;
  final Duration duration;
  final bool shuffle;
  final bool repeat;
  final double volume;
  final bool liked;
  final _MockPanel panel;
  final VoidCallback onTogglePlay;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<double> onSeek;
  final ValueChanged<double> onVolume;
  final VoidCallback onShuffle;
  final VoidCallback onRepeat;
  final VoidCallback onLike;
  final VoidCallback onPlayNext;
  final VoidCallback onAddQueue;
  final VoidCallback onGoArtist;
  final VoidCallback onGoAlbum;
  final VoidCallback onNowPlaying;
  final VoidCallback onQueue;
  final VoidCallback onLyrics;
  final VoidCallback onFullscreen;

  String _time(Duration value) {
    final minutes = value.inMinutes;
    final seconds = value.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Widget _timeText(String value, {bool alignRight = false}) {
    return Text(
      value,
      textAlign: alignRight ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        color: SpotifyTokens.textSubdued,
        fontSize: 12,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds;
    final progress = maxMs <= 0
        ? 0.0
        : (position.inMilliseconds / maxMs).clamp(0.0, 1.0);
    final windowWidth = MediaQuery.sizeOf(context).width;
    final showVolume = windowWidth > SpotifyTokens.playerVolumeHideWidth;

    return ColoredBox(
      color: SpotifyTokens.black,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Spotify: minmax(180px, 1fr) min(40%, 722px) minmax(180px, 1fr)
          final contentWidth = constraints.maxWidth - 16;
          final centerWidth = math.min(contentWidth * .4, 722.0);
          final sideWidth = (contentWidth - centerWidth) / 2;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: sideWidth,
                  child: Row(
                    children: <Widget>[
                      MockArtwork(
                        color: track.color,
                        icon: Icons.music_note,
                        size: SpotifyTokens.playerArtworkSize,
                        coverUrl: track.coverUrl,
                        radius: SpotifyTokens.radiusBaseAll,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: SpotifyTokens.textSubdued,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: IconButton(
                          tooltip: '喜欢',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 32,
                          ),
                          icon: Icon(
                            liked ? Icons.favorite : Icons.favorite_border,
                            size: 20,
                            color: liked
                                ? SpotifyTokens.green
                                : SpotifyTokens.textSubdued,
                          ),
                          onPressed: onLike,
                        ),
                      ),
                      SizedBox(
                        width: 24,
                        height: 32,
                        child: Builder(
                          builder: (BuildContext buttonContext) => IconButton(
                            tooltip: '更多',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 24,
                              height: 32,
                            ),
                            icon: const Icon(Icons.more_horiz, size: 20),
                            color: SpotifyTokens.textSubdued,
                            onPressed: () => _showMockTrackMenu(
                              buttonContext,
                              track,
                              liked: liked,
                              onPlay: onTogglePlay,
                              onPlayNext: onPlayNext,
                              onAddQueue: onAddQueue,
                              onLike: onLike,
                              onGoArtist: onGoArtist,
                              onGoAlbum: onGoAlbum,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: centerWidth,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          _PlayerIcon(
                            icon: Icons.shuffle,
                            tooltip: shuffle ? '关闭随机播放' : '随机播放',
                            active: shuffle,
                            onTap: onShuffle,
                          ),
                          const SizedBox(width: 8),
                          _PlayerIcon(
                            icon: Icons.skip_previous,
                            tooltip: '上一首',
                            onTap: onPrevious,
                          ),
                          const SizedBox(width: 16),
                          Tooltip(
                            message: playing ? '暂停' : '播放',
                            child: Material(
                              color: SpotifyTokens.textBase,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: onTogglePlay,
                                child: SizedBox.square(
                                  dimension: 32,
                                  child: Icon(
                                    playing ? Icons.pause : Icons.play_arrow,
                                    color: SpotifyTokens.black,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          _PlayerIcon(
                            icon: Icons.skip_next,
                            tooltip: '下一首',
                            onTap: onNext,
                          ),
                          const SizedBox(width: 8),
                          _PlayerIcon(
                            icon: repeat ? Icons.repeat_one : Icons.repeat,
                            tooltip: repeat ? '关闭循环播放' : '循环播放',
                            active: repeat,
                            onTap: onRepeat,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          SizedBox(
                            width: SpotifyTokens.playerTimeWidth,
                            child: _timeText(_time(position), alignRight: true),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MockSlider(
                              value: progress,
                              onChanged: onSeek,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: SpotifyTokens.playerTimeWidth,
                            child: _timeText(_time(duration)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: sideWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        _PlayerIcon(
                          icon: Icons.now_widgets_outlined,
                          tooltip: '正在播放视图',
                          active: panel == _MockPanel.nowPlaying,
                          onTap: onNowPlaying,
                        ),
                        const SizedBox(width: 12),
                        _PlayerIcon(
                          icon: Icons.lyrics_outlined,
                          tooltip: '歌词',
                          onTap: onLyrics,
                        ),
                        const SizedBox(width: 12),
                        _PlayerIcon(
                          icon: Icons.queue_music,
                          tooltip: '队列',
                          active: panel == _MockPanel.queue,
                          onTap: onQueue,
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: IconButton(
                            tooltip: volume == 0 ? '取消静音' : '静音',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                            icon: Icon(
                              volume == 0
                                  ? Icons.volume_off_outlined
                                  : volume < .5
                                  ? Icons.volume_down_outlined
                                  : Icons.volume_up_outlined,
                              size: 20,
                              color: SpotifyTokens.textSubdued,
                            ),
                            onPressed: () => onVolume(volume == 0 ? .8 : 0),
                          ),
                        ),
                        if (showVolume) ...<Widget>[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: SpotifyTokens.playerVolumeSliderWidth,
                            child: _MockSlider(
                              value: volume,
                              onChanged: onVolume,
                            ),
                          ),
                        ],
                        const SizedBox(width: 12),
                        _PlayerIcon(
                          icon: Icons.fullscreen,
                          tooltip: '全屏',
                          onTap: onFullscreen,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MockSlider extends StatefulWidget {
  const _MockSlider({required this.value, required this.onChanged});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_MockSlider> createState() => _MockSliderState();
}

class _MockSliderState extends State<_MockSlider> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final active = _hovered || _dragging;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: SliderTheme(
        data: SliderThemeData(
          trackHeight: 4,
          activeTrackColor: active
              ? SpotifyTokens.green
              : SpotifyTokens.textBase,
          inactiveTrackColor: SpotifyTokens.sliderTrack,
          thumbColor: SpotifyTokens.textBase,
          trackShape: const RectangularSliderTrackShape(),
          thumbShape: RoundSliderThumbShape(
            enabledThumbRadius: active ? 6 : 0,
            disabledThumbRadius: 0,
          ),
          overlayShape: RoundSliderOverlayShape(overlayRadius: active ? 12 : 0),
          overlayColor: Colors.transparent,
        ),
        child: Slider(
          value: widget.value.clamp(0.0, 1.0),
          onChangeStart: (_) => setState(() => _dragging = true),
          onChangeEnd: (_) => setState(() => _dragging = false),
          onChanged: widget.onChanged,
        ),
      ),
    );
  }
}

class _PlayerIcon extends StatelessWidget {
  const _PlayerIcon({
    required this.icon,
    required this.onTap,
    this.active = false,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      icon: Icon(icon, size: 20),
      color: active ? SpotifyTokens.green : SpotifyTokens.textSubdued,
      onPressed: onTap,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      padding: EdgeInsets.zero,
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class _MockFullscreen extends StatelessWidget {
  const _MockFullscreen({
    required this.track,
    required this.playing,
    required this.position,
    required this.duration,
    required this.shuffle,
    required this.repeat,
    required this.volume,
    required this.showLyrics,
    required this.onToggleLyrics,
    required this.onClose,
    required this.onTogglePlay,
    required this.onPrevious,
    required this.onNext,
    required this.onShuffle,
    required this.onRepeat,
    required this.onToggleMute,
    required this.onSeek,
    required this.onAddToPlaylist,
  });

  final MockTrack track;
  final bool playing;
  final Duration position;
  final Duration duration;
  final bool shuffle;
  final bool repeat;
  final double volume;
  final bool showLyrics;
  final VoidCallback onToggleLyrics;
  final VoidCallback onClose;
  final VoidCallback onTogglePlay;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onShuffle;
  final VoidCallback onRepeat;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onSeek;
  final VoidCallback onAddToPlaylist;

  String _time(Duration value) {
    final minutes = value.inMinutes;
    final seconds = value.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Widget _timeText(String value, {bool alignRight = false}) {
    return Text(
      value,
      textAlign: alignRight ? TextAlign.right : TextAlign.left,
      style: const TextStyle(
        color: Color(0xB3FFFFFF),
        fontSize: 12,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds;
    final progress = maxMs <= 0
        ? 0.0
        : (position.inMilliseconds / maxMs).clamp(0.0, 1.0);
    return ColoredBox(
      color: showLyrics
          ? SpotifyTokens.lyricsBackground
          : SpotifyTokens.backgroundBase,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final height = constraints.maxHeight;
          final artSize = (height * .26).clamp(160.0, 320.0);
          final titleSize = (height * .06).clamp(32.0, 72.0);
          final artistSize = (height * .024).clamp(16.0, 24.0);
          return Stack(
            children: <Widget>[
              if (!showLyrics)
                Positioned.fill(
                  child: SpotifyBlurredCover(
                    url: track.coverUrl,
                    fallbackColor: Color.lerp(track.color, Colors.white, .18)!,
                  ),
                ),
              if (!showLyrics)
                Positioned.fill(
                  child: ColoredBox(color: Colors.black.withValues(alpha: .45)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(48, 40, 48, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                '播放自',
                                style: TextStyle(
                                  color: Color(0xB3FFFFFF),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                track.album,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: SpotifyTokens.textBase,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (showLyrics)
                          IconButton(
                            tooltip: '显示封面',
                            icon: const Icon(
                              Icons.album,
                              color: SpotifyTokens.textBase,
                            ),
                            onPressed: onToggleLyrics,
                          ),
                      ],
                    ),
                    Expanded(
                      child: showLyrics
                          ? ClipRect(
                              child: SpotifyLyricsView(
                                key: ValueKey<String>(
                                  'fullscreen-lyrics-${track.id}',
                                ),
                                track: track,
                                position: position,
                                duration: duration,
                                fontSize: 32,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                              ),
                            )
                          : Align(
                              alignment: Alignment.bottomLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 32),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: <Widget>[
                                    MockArtwork(
                                      color: track.color,
                                      icon: Icons.music_note,
                                      size: artSize,
                                      coverUrl: track.coverUrl,
                                      radius: SpotifyTokens.radiusLarger2All,
                                      shadow: const <BoxShadow>[
                                        BoxShadow(
                                          color: Color(0x80000000),
                                          blurRadius: 48,
                                          offset: Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 32),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              track.title,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: SpotifyTokens.textBase,
                                                fontSize: titleSize,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: -titleSize * .04,
                                                height: 1.05,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              track.artist,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: const Color(0xB3FFFFFF),
                                                fontSize: artistSize,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            SizedBox(
                              width: SpotifyTokens.playerTimeWidth,
                              child: _timeText(
                                _time(position),
                                alignRight: true,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _MockSlider(
                                value: progress,
                                onChanged: onSeek,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: SpotifyTokens.playerTimeWidth,
                              child: _timeText(_time(duration)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Row(
                                children: <Widget>[
                                  SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: IconButton(
                                      tooltip: '添加到播放列表',
                                      padding: EdgeInsets.zero,
                                      constraints:
                                          const BoxConstraints.tightFor(
                                            width: 40,
                                            height: 40,
                                          ),
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                        size: 24,
                                      ),
                                      color: const Color(0xB3FFFFFF),
                                      onPressed: onAddToPlaylist,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _FullscreenIcon(
                                  icon: Icons.shuffle,
                                  active: shuffle,
                                  onTap: onShuffle,
                                ),
                                const SizedBox(width: 24),
                                _FullscreenIcon(
                                  icon: Icons.skip_previous,
                                  onTap: onPrevious,
                                ),
                                const SizedBox(width: 32),
                                Material(
                                  color: SpotifyTokens.textBase,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: onTogglePlay,
                                    child: SizedBox.square(
                                      dimension: 56,
                                      child: Icon(
                                        playing
                                            ? Icons.pause
                                            : Icons.play_arrow,
                                        color: SpotifyTokens.black,
                                        size: 32,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 32),
                                _FullscreenIcon(
                                  icon: Icons.skip_next,
                                  onTap: onNext,
                                ),
                                const SizedBox(width: 24),
                                _FullscreenIcon(
                                  icon: Icons.repeat,
                                  active: repeat,
                                  onTap: onRepeat,
                                ),
                              ],
                            ),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: <Widget>[
                                  if (!showLyrics)
                                    SizedBox(
                                      width: 32,
                                      height: 40,
                                      child: IconButton(
                                        tooltip: '显示歌词',
                                        padding: EdgeInsets.zero,
                                        constraints:
                                            const BoxConstraints.tightFor(
                                              width: 32,
                                              height: 40,
                                            ),
                                        icon: const Icon(
                                          Icons.lyrics_outlined,
                                          size: 20,
                                        ),
                                        color: const Color(0xB3FFFFFF),
                                        onPressed: onToggleLyrics,
                                      ),
                                    ),
                                  const SizedBox(width: 16),
                                  SizedBox(
                                    width: 32,
                                    height: 40,
                                    child: IconButton(
                                      tooltip: volume == 0 ? '取消静音' : '静音',
                                      padding: EdgeInsets.zero,
                                      constraints:
                                          const BoxConstraints.tightFor(
                                            width: 32,
                                            height: 40,
                                          ),
                                      icon: Icon(
                                        volume == 0
                                            ? Icons.volume_off_outlined
                                            : Icons.volume_up_outlined,
                                        size: 24,
                                      ),
                                      color: const Color(0xB3FFFFFF),
                                      onPressed: onToggleMute,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  SizedBox(
                                    width: 32,
                                    height: 40,
                                    child: IconButton(
                                      tooltip: '退出全屏',
                                      padding: EdgeInsets.zero,
                                      constraints:
                                          const BoxConstraints.tightFor(
                                            width: 32,
                                            height: 40,
                                          ),
                                      icon: const Icon(
                                        Icons.fullscreen_exit,
                                        size: 24,
                                      ),
                                      color: const Color(0xB3FFFFFF),
                                      onPressed: onClose,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FullscreenIcon extends StatelessWidget {
  const _FullscreenIcon({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton(
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        icon: Icon(icon, size: 24),
        color: active ? SpotifyTokens.green : const Color(0xB3FFFFFF),
        onPressed: onTap,
      ),
    );
  }
}

class _SaveToPlaylistDialog extends ConsumerStatefulWidget {
  const _SaveToPlaylistDialog({required this.track});

  final rust.UiTrack track;

  @override
  ConsumerState<_SaveToPlaylistDialog> createState() =>
      _SaveToPlaylistDialogState();
}

class _SaveToPlaylistDialogState extends ConsumerState<_SaveToPlaylistDialog> {
  final Set<String> _addedIds = <String>{};
  final Set<String> _adding = <String>{};
  bool _creating = false;

  Future<void> _addToPlaylist(rust_online.UiOnlinePlaylist playlist) async {
    if (_addedIds.contains(playlist.id) || _adding.contains(playlist.id)) {
      return;
    }
    setState(() => _adding.add(playlist.id));
    try {
      await ref
          .read(onlineActionsProvider)
          .setNeteasePlaylistTrack(
            playlistId: playlist.id,
            trackId: widget.track.id,
            add: true,
          );
      if (!mounted) return;
      setState(() {
        _adding.remove(playlist.id);
        _addedIds.add(playlist.id);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _adding.remove(playlist.id));
      showMockToast('添加失败：$error');
    }
  }

  Future<void> _createAndAdd() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
          title: const Text(
            '创建播放列表',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          content: SizedBox(
            width: 360,
            child: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 40,
              style: const TextStyle(color: SpotifyTokens.textBase),
              decoration: const InputDecoration(
                hintText: '播放列表名称',
                hintStyle: TextStyle(color: SpotifyTokens.textSubdued),
                counterStyle: TextStyle(color: SpotifyTokens.textSubdued),
              ),
              onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: const Text('创建'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || !mounted) return;
    setState(() => _creating = true);
    try {
      final id = await ref
          .read(onlineActionsProvider)
          .createNeteasePlaylist(
            name: trimmed,
            trackIds: <String>[widget.track.id],
          );
      if (!mounted) return;
      setState(() {
        _creating = false;
        _addedIds.add(id);
      });
      showMockToast('已创建并添加到「$trimmed」');
    } catch (error) {
      if (!mounted) return;
      setState(() => _creating = false);
      showMockToast('创建失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final created =
        ref
            .watch(onlineCreatedPlaylistsPageProvider((page: 1, limit: 30)))
            .value ??
        const <rust_online.UiOnlinePlaylist>[];
    final collected =
        ref
            .watch(onlineCollectedPlaylistsPageProvider((page: 1, limit: 30)))
            .value ??
        const <rust_online.UiOnlinePlaylist>[];
    final playlists = <rust_online.UiOnlinePlaylist>[...created, ...collected];
    return Dialog(
      backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
      child: SizedBox(
        width: 480,
        height: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '添加到播放列表',
                      style: TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    icon: const Icon(Icons.close, size: 20),
                    color: SpotifyTokens.textSubdued,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                '${widget.track.title} · ${widget.track.artist}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SpotifyTokens.textSubdued,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: InkWell(
                borderRadius: SpotifyTokens.radiusBaseAll,
                onTap: _creating ? null : _createAndAdd,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: SpotifyTokens.tintedBase,
                          borderRadius: SpotifyTokens.radiusBaseAll,
                        ),
                        child: const Icon(
                          Icons.add,
                          color: SpotifyTokens.textBase,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          '新建播放列表',
                          style: TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      if (_creating)
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: SpotifyTokens.green,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: SpotifyTokens.borderSubtle),
            Expanded(
              child: playlists.isEmpty
                  ? const Center(
                      child: Text(
                        '还没有可用的播放列表',
                        style: TextStyle(
                          color: SpotifyTokens.textSubdued,
                          fontSize: 14,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      itemCount: playlists.length,
                      itemBuilder: (BuildContext context, int index) {
                        final playlist = playlists[index];
                        final added = _addedIds.contains(playlist.id);
                        final adding = _adding.contains(playlist.id);
                        return InkWell(
                          borderRadius: SpotifyTokens.radiusBaseAll,
                          onTap: added || adding
                              ? null
                              : () => _addToPlaylist(playlist),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Row(
                              children: <Widget>[
                                MockArtwork(
                                  color: mockColorForId(playlist.id),
                                  icon: Icons.queue_music,
                                  size: 40,
                                  coverUrl: playlist.coverUrl,
                                  radius: SpotifyTokens.radiusBaseAll,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        playlist.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: SpotifyTokens.textBase,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        playlist.creator == null ||
                                                playlist.creator!.isEmpty
                                            ? '播放列表'
                                            : playlist.creator!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: SpotifyTokens.textSubdued,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (adding)
                                  const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: SpotifyTokens.green,
                                    ),
                                  )
                                else
                                  Icon(
                                    added
                                        ? Icons.check_circle
                                        : Icons.add_circle_outline,
                                    size: 20,
                                    color: added
                                        ? SpotifyTokens.green
                                        : SpotifyTokens.textSubdued,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('完成'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
