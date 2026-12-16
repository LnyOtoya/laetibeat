import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_mode.dart';
import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/player_provider.dart';
import '../../../../features/library/remote_browser_provider.dart';
import '../../../../features/library/music_library_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../features/settings/persistence.dart';
import '../../../../features/library/subsonic_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_media.dart';
import '../widgets/spotify_track_row.dart';
import 'spotify_collection_page.dart';

enum _SearchCategory { songs, playlists, albums, artists }

class SpotifySearchPage extends ConsumerStatefulWidget {
  const SpotifySearchPage({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  ConsumerState<SpotifySearchPage> createState() => _SpotifySearchPageState();
}

class _SpotifySearchPageState extends ConsumerState<SpotifySearchPage> {
  final TextEditingController _controller = TextEditingController();
  static const String _recentKey = 'search.recent_queries.netease';
  _SearchCategory _category = _SearchCategory.songs;
  String _query = '';
  List<String> _recentSearches = const <String>[];

  @override
  void initState() {
    super.initState();
    _recentSearches =
        ref.read(sharedPreferencesProvider).getStringList(_recentKey) ??
        const <String>[];
    final initial = widget.initialQuery.trim();
    if (initial.isNotEmpty) {
      _controller.text = initial;
      _query = initial;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit(String value) async {
    final query = value.trim();
    setState(() => _query = query);
    if (query.isEmpty) return;
    final next = <String>[
      query,
      ..._recentSearches.where((item) => item != query),
    ];
    if (next.length > 8) next.removeRange(8, next.length);
    setState(() => _recentSearches = next);
    await ref.read(sharedPreferencesProvider).setStringList(_recentKey, next);
  }

  Future<void> _clearRecent() async {
    setState(() => _recentSearches = const <String>[]);
    await ref.read(sharedPreferencesProvider).remove(_recentKey);
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(appModeProvider);
    final source = mode.hostId ?? 'netease';
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: TextField(
              controller: _controller,
              autofocus: true,
              onSubmitted: _submit,
              style: const TextStyle(
                color: SpotifyTokens.textBase,
                fontSize: 18,
              ),
              decoration: InputDecoration(
                hintText: '搜索歌曲、歌单、专辑或艺术家',
                filled: true,
                fillColor: SpotifyTokens.backgroundElevatedBase,
                prefixIcon: const Icon(
                  Icons.search,
                  color: SpotifyTokens.textSubdued,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清除',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _controller.clear();
                          _submit('');
                        },
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(500),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                for (final category in _SearchCategory.values)
                  _FilterChip(
                    label: switch (category) {
                      _SearchCategory.songs => '单曲',
                      _SearchCategory.playlists => '歌单',
                      _SearchCategory.albums => '专辑',
                      _SearchCategory.artists => '艺术家',
                    },
                    selected: category == _category,
                    onTap: () => setState(() => _category = category),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _query.isEmpty
                ? _SearchLanding(
                    recentSearches: _recentSearches,
                    onSelect: (query) {
                      _controller.text = query;
                      _submit(query);
                    },
                    onClearRecent: _clearRecent,
                  )
                : switch (mode) {
                    AppMode.local => _LocalSearchResults(query: _query),
                    AppMode.subsonic => _SubsonicSearchResults(query: _query),
                    AppMode.netease => _SearchResults(
                      source: source,
                      query: _query,
                      category: _category,
                    ),
                    AppMode.qq => const _Empty(message: 'QQ 音乐桌面端暂缓接入'),
                  },
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? SpotifyTokens.textBase
          : SpotifyTokens.backgroundElevatedBase,
      borderRadius: BorderRadius.circular(500),
      child: InkWell(
        borderRadius: BorderRadius.circular(500),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? SpotifyTokens.black : SpotifyTokens.textBase,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchResults extends ConsumerWidget {
  const _SearchResults({
    required this.source,
    required this.query,
    required this.category,
  });

  final String source;
  final String query;
  final _SearchCategory category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (source: source, query: query, limit: 50, offset: 0);
    return switch (category) {
      _SearchCategory.songs => _SongResults(
        provider: ref.watch(onlineSongSearchProvider(key)),
        query: query,
      ),
      _SearchCategory.playlists => _PlaylistResults(
        provider: ref.watch(onlinePlaylistSearchProvider(key)),
      ),
      _SearchCategory.albums => _AlbumResults(
        provider: ref.watch(onlineAlbumSearchProvider(key)),
      ),
      _SearchCategory.artists => _ArtistResults(
        provider: ref.watch(onlineArtistSearchProvider(key)),
      ),
    };
  }
}

class _LocalSearchResults extends ConsumerWidget {
  const _LocalSearchResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks =
        ref.watch(musicLibraryProvider).value?.tracks ?? const <rust.UiTrack>[];
    final q = query.toLowerCase();
    final matches = tracks
        .where(
          (track) =>
              track.title.toLowerCase().contains(q) ||
              track.artist.toLowerCase().contains(q) ||
              track.album.toLowerCase().contains(q),
        )
        .toList(growable: false);
    if (matches.isEmpty) return const _Empty(message: '没有找到本地歌曲');
    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (BuildContext context, int index) {
        return SpotifyTrackRow(
          index: index,
          track: matches[index],
          onTap: () => ref
              .read(playerProvider.notifier)
              .load(matches, index, source: '本地搜索'),
        );
      },
    );
  }
}

class _SubsonicSearchResults extends ConsumerWidget {
  const _SubsonicSearchResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servers = ref.watch(subsonicServersProvider).value ?? const [];
    if (servers.isEmpty) {
      return const _Empty(message: '请先在设置中连接 Subsonic 服务器');
    }
    final server = servers.first;
    final result = ref.watch(
      remoteSearchProvider((sourceId: server.id, query: query)),
    );
    return result.when(
      loading: () => const _Loading(),
      error: (Object error, StackTrace? stack) => _Error(message: '$error'),
      data: (value) {
        final tracks = value.tracks
            .map((track) => remoteTrackToUiTrack(track, server.id))
            .toList(growable: false);
        if (tracks.isEmpty) return const _Empty(message: '没有找到歌曲');
        return ListView.builder(
          itemCount: tracks.length,
          itemBuilder: (BuildContext context, int index) {
            return SpotifyTrackRow(
              index: index,
              track: tracks[index],
              onTap: () => ref
                  .read(playerProvider.notifier)
                  .load(tracks, index, source: server.name),
            );
          },
        );
      },
    );
  }
}

class _SongResults extends ConsumerWidget {
  const _SongResults({required this.provider, required this.query});

  final AsyncValue<List<rust.UiTrack>> provider;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return provider.when(
      loading: () => const _Loading(),
      error: (Object error, StackTrace? stack) => _Error(message: '$error'),
      data: (List<rust.UiTrack> tracks) {
        if (tracks.isEmpty) return const _Empty(message: '没有找到歌曲');
        return ListView.builder(
          itemCount: tracks.length,
          itemBuilder: (BuildContext context, int index) {
            return SpotifyTrackRow(
              index: index,
              track: tracks[index],
              onTap: () => ref
                  .read(playerProvider.notifier)
                  .load(tracks, index, source: '搜索：$query'),
            );
          },
        );
      },
    );
  }
}

class _PlaylistResults extends ConsumerWidget {
  const _PlaylistResults({required this.provider});

  final AsyncValue<List<rust_online.UiOnlinePlaylist>> provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return provider.when(
      loading: () => const _Loading(),
      error: (Object error, StackTrace? stack) => _Error(message: '$error'),
      data: (List<rust_online.UiOnlinePlaylist> playlists) {
        if (playlists.isEmpty) return const _Empty(message: '没有找到歌单');
        return _ResultGrid(
          items: playlists
              .map(
                (playlist) => SpotifyShelfItem(
                  title: playlist.name,
                  subtitle: playlist.creator ?? '播放列表',
                  coverUrl: playlist.coverUrl,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SpotifyCollectionPage(
                        kind: SpotifyCollectionKind.playlist,
                        source: playlist.source,
                        id: playlist.id,
                        title: playlist.name,
                        subtitle: playlist.creator,
                        coverUrl: playlist.coverUrl,
                      ),
                    ),
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _AlbumResults extends ConsumerWidget {
  const _AlbumResults({required this.provider});

  final AsyncValue<List<rust_online.UiOnlineAlbum>> provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return provider.when(
      loading: () => const _Loading(),
      error: (Object error, StackTrace? stack) => _Error(message: '$error'),
      data: (List<rust_online.UiOnlineAlbum> albums) {
        if (albums.isEmpty) return const _Empty(message: '没有找到专辑');
        return _ResultGrid(
          items: albums
              .map(
                (album) => SpotifyShelfItem(
                  title: album.name,
                  subtitle: album.artist ?? '专辑',
                  coverUrl: album.coverUrl,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SpotifyCollectionPage(
                        kind: SpotifyCollectionKind.album,
                        source: album.source,
                        id: album.id,
                        title: album.name,
                        subtitle: album.artist,
                        coverUrl: album.coverUrl,
                      ),
                    ),
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _ArtistResults extends ConsumerWidget {
  const _ArtistResults({required this.provider});

  final AsyncValue<List<OnlineArtist>> provider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return provider.when(
      loading: () => const _Loading(),
      error: (Object error, StackTrace? stack) => _Error(message: '$error'),
      data: (List<OnlineArtist> artists) {
        if (artists.isEmpty) return const _Empty(message: '没有找到艺术家');
        return _ResultGrid(
          items: artists
              .map(
                (artist) => SpotifyShelfItem(
                  title: artist.name,
                  subtitle: artist.trackCount > 0
                      ? '${artist.trackCount} 首歌曲'
                      : '艺术家',
                  coverUrl: artist.coverUrl,
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _ResultGrid extends StatelessWidget {
  const _ResultGrid({required this.items});

  final List<SpotifyShelfItem> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.70,
      ),
      itemCount: items.length,
      itemBuilder: (BuildContext context, int index) {
        return SpotifyMediaCard(item: items[index]);
      },
    );
  }
}

class _SearchLanding extends StatelessWidget {
  const _SearchLanding({
    required this.recentSearches,
    required this.onSelect,
    required this.onClearRecent,
  });

  static const List<String> _categories = <String>[
    '流行',
    '摇滚',
    '嘻哈',
    '电子',
    'R&B',
    '爵士',
    '古典',
    '民谣',
    '影视',
    '游戏',
    '运动',
    '旅行',
    '学习',
    '睡眠',
  ];

  final List<String> recentSearches;
  final ValueChanged<String> onSelect;
  final Future<void> Function() onClearRecent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: <Widget>[
        if (recentSearches.isNotEmpty) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text('最近搜索', style: theme.textTheme.titleLarge)),
              TextButton(onPressed: onClearRecent, child: const Text('清除')),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final query in recentSearches)
                ActionChip(
                  backgroundColor: SpotifyTokens.tintedBase,
                  side: BorderSide.none,
                  avatar: const Icon(Icons.history, size: 16),
                  label: Text(query),
                  onPressed: () => onSelect(query),
                ),
            ],
          ),
          const SizedBox(height: 28),
        ],
        Text('浏览全部', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.55,
          ),
          itemCount: _categories.length,
          itemBuilder: (BuildContext context, int index) {
            final category = _categories[index];
            return Material(
              color: SpotifyTokens.backgroundHighlight,
              borderRadius: SpotifyTokens.radiusLarger2All,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelect(category),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Stack(
                    children: <Widget>[
                      Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          category,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Icon(
                          index.isEven ? Icons.music_note : Icons.album,
                          size: 44,
                          color: SpotifyTokens.textSubdued.withValues(
                            alpha: .55,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: SpotifyTokens.green),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        message,
        style: const TextStyle(color: SpotifyTokens.textSubdued, fontSize: 16),
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '搜索失败：$message',
          textAlign: TextAlign.center,
          style: const TextStyle(color: SpotifyTokens.textSubdued),
        ),
      ),
    );
  }
}
