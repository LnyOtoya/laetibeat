import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../widgets/online_cover.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../features/settings/persistence.dart';
import 'desktop_online_tracks_page.dart';

enum _SearchCategory { songs, playlists, albums, artists }

/// 网易云桌面搜索页。
class DesktopNeteaseSearchPage extends ConsumerStatefulWidget {
  const DesktopNeteaseSearchPage({super.key});

  @override
  ConsumerState<DesktopNeteaseSearchPage> createState() =>
      _DesktopNeteaseSearchPageState();
}

class _DesktopNeteaseSearchPageState
    extends ConsumerState<DesktopNeteaseSearchPage> {
  static const String _source = 'netease';
  static const String _recentKey = 'search.recent_queries.netease';
  static const int _recentLimit = 20;

  final TextEditingController _controller = TextEditingController();
  _SearchCategory _category = _SearchCategory.songs;
  List<String> _recentSearches = const <String>[];
  String _query = '';

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    _recentSearches = prefs.getStringList(_recentKey) ?? const <String>[];
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit(String value) async {
    final query = value.trim();
    if (query.isEmpty) return;
    if (mounted) {
      setState(() => _query = query);
    }
    final next = <String>[
      query,
      ..._recentSearches.where((item) => item != query),
    ];
    if (next.length > _recentLimit) {
      next.removeRange(_recentLimit, next.length);
    }
    if (mounted) {
      setState(() => _recentSearches = next);
    }
    await ref.read(sharedPreferencesProvider).setStringList(_recentKey, next);
  }

  void _applyRecent(String query) {
    _controller.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    unawaited(_submit(query));
  }

  Future<void> _clearRecent() async {
    if (!mounted) return;
    setState(() => _recentSearches = const <String>[]);
    await ref.read(sharedPreferencesProvider).remove(_recentKey);
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return ColoredBox(
      color: scheme.surface,
      child: Padding(
        padding: EdgeInsets.all(theme.spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            M3ESearchBar(
              controller: _controller,
              hintText: '搜索歌曲、歌单、专辑或艺术家',
              leading: const Icon(M3EIcons.search),
              showClearButton: true,
              autoFocus: true,
              margin: 0,
              focusedMargin: 0,
              onSubmitted: (value) => unawaited(_submit(value)),
            ),
            SizedBox(height: theme.spacing.md),
            M3ESegmentedButton<_SearchCategory>(
              segments: const <M3ESegment<_SearchCategory>>[
                M3ESegment(value: _SearchCategory.songs, label: '单曲'),
                M3ESegment(value: _SearchCategory.playlists, label: '歌单'),
                M3ESegment(value: _SearchCategory.albums, label: '专辑'),
                M3ESegment(value: _SearchCategory.artists, label: '艺术家'),
              ],
              selected: <_SearchCategory>{_category},
              onSelectionChanged: (values) {
                if (values.isEmpty) return;
                setState(() => _category = values.first);
              },
            ),
            SizedBox(height: theme.spacing.md),
            Expanded(
              child: _query.isEmpty
                  ? _RecentSearches(
                      searches: _recentSearches,
                      onSelect: _applyRecent,
                      onClear: _clearRecent,
                    )
                  : _SearchResults(
                      source: _source,
                      query: _query,
                      category: _category,
                    ),
            ),
          ],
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
      _SearchCategory.songs => _AsyncSongResults(
        provider: ref.watch(onlineSongSearchProvider(key)),
        query: query,
      ),
      _SearchCategory.playlists => _AsyncPlaylistResults(
        provider: ref.watch(onlinePlaylistSearchProvider(key)),
      ),
      _SearchCategory.albums => _AsyncAlbumResults(
        provider: ref.watch(onlineAlbumSearchProvider(key)),
      ),
      _SearchCategory.artists => _AsyncArtistResults(
        provider: ref.watch(onlineArtistSearchProvider(key)),
      ),
    };
  }
}

class _AsyncSongResults extends ConsumerWidget {
  const _AsyncSongResults({required this.provider, required this.query});

  final AsyncValue<List<rust.UiTrack>> provider;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return provider.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (Object error, StackTrace? stack) =>
          _SearchMessage(message: '搜索失败：$error'),
      data: (List<rust.UiTrack> tracks) {
        if (tracks.isEmpty) return const _SearchMessage(message: '没有找到歌曲');
        return ListView.builder(
          itemCount: tracks.length,
          itemBuilder: (BuildContext context, int index) {
            final track = tracks[index];
            return M3EListItem(
              onTap: () => ref
                  .read(playerProvider.notifier)
                  .load(tracks, index, source: '搜索：$query'),
              leading: OnlineCover(url: track.coverId, size: 44),
              headline: track.title,
              supportingText: track.artist,
              trailingText: track.duration,
            );
          },
        );
      },
    );
  }
}

class _AsyncPlaylistResults extends StatelessWidget {
  const _AsyncPlaylistResults({required this.provider});

  final AsyncValue<List<rust_online.UiOnlinePlaylist>> provider;

  @override
  Widget build(BuildContext context) {
    return provider.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (Object error, StackTrace? stack) =>
          _SearchMessage(message: '搜索失败：$error'),
      data: (List<rust_online.UiOnlinePlaylist> playlists) {
        if (playlists.isEmpty) return const _SearchMessage(message: '没有找到歌单');
        return ListView.builder(
          itemCount: playlists.length,
          itemBuilder: (BuildContext context, int index) {
            final playlist = playlists[index];
            return M3EListItem(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DesktopOnlineTracksPage(
                    kind: DesktopOnlineCollectionKind.playlist,
                    source: playlist.source,
                    id: playlist.id,
                    title: playlist.name,
                    subtitle: playlist.creator,
                    coverUrl: playlist.coverUrl,
                  ),
                ),
              ),
              leading: OnlineCover(url: playlist.coverUrl, size: 52),
              headline: playlist.name,
              supportingText: [
                if (playlist.trackCount > 0) '${playlist.trackCount} 首',
                if (playlist.creator?.trim().isNotEmpty ?? false)
                  playlist.creator!.trim(),
              ].join(' · '),
            );
          },
        );
      },
    );
  }
}

class _AsyncAlbumResults extends StatelessWidget {
  const _AsyncAlbumResults({required this.provider});

  final AsyncValue<List<rust_online.UiOnlineAlbum>> provider;

  @override
  Widget build(BuildContext context) {
    return provider.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (Object error, StackTrace? stack) =>
          _SearchMessage(message: '搜索失败：$error'),
      data: (List<rust_online.UiOnlineAlbum> albums) {
        if (albums.isEmpty) return const _SearchMessage(message: '没有找到专辑');
        return ListView.builder(
          itemCount: albums.length,
          itemBuilder: (BuildContext context, int index) {
            final album = albums[index];
            return M3EListItem(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DesktopOnlineTracksPage(
                    kind: DesktopOnlineCollectionKind.album,
                    source: album.source,
                    id: album.id,
                    title: album.name,
                    subtitle: album.artist,
                    coverUrl: album.coverUrl,
                  ),
                ),
              ),
              leading: OnlineCover(url: album.coverUrl, size: 52),
              headline: album.name,
              supportingText: [
                if (album.artist?.trim().isNotEmpty ?? false)
                  album.artist!.trim(),
                if (album.trackCount > 0) '${album.trackCount} 首',
              ].join(' · '),
            );
          },
        );
      },
    );
  }
}

class _AsyncArtistResults extends StatelessWidget {
  const _AsyncArtistResults({required this.provider});

  final AsyncValue<List<OnlineArtist>> provider;

  @override
  Widget build(BuildContext context) {
    return provider.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (Object error, StackTrace? stack) =>
          _SearchMessage(message: '搜索失败：$error'),
      data: (List<OnlineArtist> artists) {
        if (artists.isEmpty) return const _SearchMessage(message: '没有找到艺术家');
        return ListView.builder(
          itemCount: artists.length,
          itemBuilder: (BuildContext context, int index) {
            final artist = artists[index];
            return M3EListItem(
              onTap: () => M3ESnackbar.show(context, message: '艺术家详情桌面对接中'),
              leading: OnlineCover(
                url: artist.coverUrl,
                size: 48,
                borderRadius: BorderRadius.circular(24),
              ),
              headline: artist.name,
              supportingText: [
                if (artist.trackCount > 0) '${artist.trackCount} 首歌曲',
                if (artist.albumCount > 0) '${artist.albumCount} 张专辑',
              ].join(' · '),
            );
          },
        );
      },
    );
  }
}

class _RecentSearches extends StatelessWidget {
  const _RecentSearches({
    required this.searches,
    required this.onSelect,
    required this.onClear,
  });

  final List<String> searches;
  final ValueChanged<String> onSelect;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text('最近搜索', style: theme.typeScale.titleMedium)),
            if (searches.isNotEmpty)
              M3EButton(
                label: const Text('清除'),
                style: M3EButtonStyle.text,
                size: M3EButtonSize.sm,
                onPressed: onClear,
              ),
          ],
        ),
        SizedBox(height: theme.spacing.sm),
        if (searches.isEmpty)
          Text(
            '暂无最近搜索',
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          )
        else
          Wrap(
            spacing: theme.spacing.sm,
            runSpacing: theme.spacing.sm,
            children: <Widget>[
              for (final query in searches)
                M3EChip(
                  label: query,
                  type: M3EChipType.suggestion,
                  leading: const Icon(M3EIcons.history, size: 18),
                  onPressed: () => onSelect(query),
                ),
            ],
          ),
      ],
    );
  }
}

class _SearchMessage extends StatelessWidget {
  const _SearchMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return Center(
      child: Text(
        message,
        style: theme.typeScale.bodyMedium.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}
