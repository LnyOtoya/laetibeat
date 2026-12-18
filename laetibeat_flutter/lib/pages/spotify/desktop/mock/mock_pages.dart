import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/skin/app_skin.dart';
import '../../../../app/skin/app_skin_provider.dart';
import '../../../../features/library/favorites_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../features/settings/spotify_preview_settings.dart';
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_shortcuts_dialog.dart';
import 'mock_data.dart';
import 'mock_real_adapter.dart';
import 'mock_widgets.dart';
import 'spotify_lyrics.dart';

class MockHomePage extends StatefulWidget {
  const MockHomePage({
    super.key,
    required this.onOpen,
    required this.onPlay,
    required this.currentTrackId,
    this.onShowAll,
    this.chips,
    this.shelves,
    this.shortcuts,
    this.tracks,
    this.emptyMessage,
  });

  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;
  final String currentTrackId;
  final ValueChanged<MockShelf>? onShowAll;
  final List<String>? chips;
  final List<MockShelf>? shelves;
  final List<MockCollection>? shortcuts;
  final List<MockTrack>? tracks;
  final String? emptyMessage;

  @override
  State<MockHomePage> createState() => _MockHomePageState();
}

class _MockHomePageState extends State<MockHomePage> {
  String _chip = 'All';
  bool _scrolled = false;
  final ScrollController _scrollController = ScrollController();

  String get _allChip => widget.chips != null && widget.chips!.isNotEmpty
      ? widget.chips!.first
      : 'All';

  bool get _isAllChip => _chip == _allChip;

  @override
  void initState() {
    super.initState();
    _chip = _allChip;
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final scrolled =
        _scrollController.hasClients && _scrollController.offset > 0;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = widget.shelves != null;
    final chipList = widget.chips ?? mockHomeChips;
    final shortcuts =
        widget.shortcuts ?? mockCollections.take(8).toList(growable: false);
    final bottomTracks = widget.tracks ?? mockTracks;
    final allShelves = widget.shelves ?? mockShelves;
    final shelves = _isAllChip
        ? allShelves
        : custom && _chip == '为你推荐'
        ? allShelves
              .where((shelf) => shelf.title != '新发行')
              .toList(growable: false)
        : allShelves
              .where((shelf) => shelf.title.contains(_chip))
              .toList(growable: false);
    final stylePlaceholder = custom && !_isAllChip && shelves.isEmpty;
    final visibleShelves = !custom && shelves.isEmpty ? allShelves : shelves;
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: Stack(
        children: <Widget>[
          // --tint wash: linear-gradient(rgba(70,70,90,.6) 0, base 240px).
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 240,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0x9946465A),
                    SpotifyTokens.backgroundBase,
                  ],
                ),
              ),
            ),
          ),
          Column(
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                color: _scrolled
                    ? SpotifyTokens.homeChipsScrolled
                    : Colors.transparent,
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: SizedBox(
                  height: SpotifyTokens.chipHeight,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: chipList.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final chip = chipList[index];
                      final selected = chip == _chip;
                      return _MockChip(
                        label: chip,
                        selected: selected,
                        onTap: () => setState(() => _chip = chip),
                      );
                    },
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  key: const PageStorageKey<String>('mock-home'),
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    SpotifyTokens.pageHorizontalPadding,
                    SpotifyTokens.panelGap,
                    SpotifyTokens.pageHorizontalPadding,
                    SpotifyTokens.pagePaddingBottom,
                  ),
                  children: <Widget>[
                    if (stylePlaceholder)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 64),
                        child: Column(
                          children: <Widget>[
                            const Icon(
                              Icons.explore_outlined,
                              size: 40,
                              color: SpotifyTokens.textSubdued,
                            ),
                            const SizedBox(height: 12),
                            Text(_chip, style: theme.textTheme.headlineMedium),
                            const SizedBox(height: 8),
                            const Text(
                              '曲风详情页暂未开放',
                              style: TextStyle(
                                color: SpotifyTokens.textSubdued,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...<Widget>[
                      if (_isAllChip && shortcuts.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: MockShortcutGrid(
                            items: shortcuts,
                            onOpen: widget.onOpen,
                            onPlay: widget.onPlay,
                          ),
                        ),
                      for (final shelf in visibleShelves)
                        MockShelfRow(
                          shelf: shelf,
                          onOpen: widget.onOpen,
                          onPlay: widget.onPlay,
                          onShowAll: widget.onShowAll == null
                              ? null
                              : () => widget.onShowAll!(shelf),
                        ),
                      if (visibleShelves.isEmpty && widget.emptyMessage != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 48),
                          child: Center(
                            child: Text(
                              widget.emptyMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: SpotifyTokens.textSubdued,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      if (!custom || _isAllChip) ...<Widget>[
                        const SizedBox(height: 24),
                        Text(
                          '为你推荐',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.24,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (bottomTracks.isNotEmpty)
                          MockTrackTable(
                            tracks: bottomTracks,
                            currentId: widget.currentTrackId,
                            onPlay: (index) => widget.onPlay(
                              MockCollection(
                                id: 'home-tracks',
                                title: '为你推荐',
                                subtitle: '',
                                kind: MockKind.playlist,
                                color: SpotifyTokens.backgroundHighlight,
                                icon: Icons.music_note,
                                tracks: bottomTracks,
                              ),
                            ),
                          ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MockChip extends StatelessWidget {
  const _MockChip({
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
      color: selected ? SpotifyTokens.textBase : SpotifyTokens.tintedBase,
      borderRadius: BorderRadius.circular(500),
      child: InkWell(
        borderRadius: BorderRadius.circular(500),
        onTap: onTap,
        child: SizedBox(
          height: SpotifyTokens.chipHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: selected
                      ? SpotifyTokens.black
                      : SpotifyTokens.textBase,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MockSearchPage extends StatelessWidget {
  const MockSearchPage({
    super.key,
    required this.query,
    required this.onOpen,
    required this.onPlay,
    required this.currentTrackId,
    this.recentSearches = const <String>[],
    this.onSearch,
    this.onRemoveRecent,
    this.onClearRecent,
    this.onOpenMood,
    this.filter = 0,
    this.onFilterChanged,
    this.realTracks,
    this.realPlaylists,
    this.realArtists,
    this.realAlbums,
  });

  final String query;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;
  final String currentTrackId;
  final List<String> recentSearches;
  final ValueChanged<String>? onSearch;
  final ValueChanged<String>? onRemoveRecent;
  final VoidCallback? onClearRecent;
  final void Function(String title, int index)? onOpenMood;
  final int filter;
  final ValueChanged<int>? onFilterChanged;
  final List<MockTrack>? realTracks;
  final List<MockCollection>? realPlaylists;
  final List<MockCollection>? realArtists;
  final List<MockCollection>? realAlbums;

  @override
  Widget build(BuildContext context) {
    if (query.trim().isEmpty) {
      return _BrowseView(
        onOpenMood: onOpenMood,
        recentSearches: recentSearches,
        onSearch: onSearch,
        onRemoveRecent: onRemoveRecent,
        onClearRecent: onClearRecent,
      );
    }
    final realMode =
        realTracks != null ||
        realPlaylists != null ||
        realArtists != null ||
        realAlbums != null;
    final lowerQuery = query.toLowerCase();
    final matches = realMode
        ? <MockCollection>[...?realPlaylists, ...?realAlbums, ...?realArtists]
        : mockCollections
              .where(
                (item) =>
                    item.title.toLowerCase().contains(lowerQuery) ||
                    item.subtitle.toLowerCase().contains(lowerQuery) ||
                    item.kind.name.contains(lowerQuery),
              )
              .toList(growable: false);
    final tracks = realMode
        ? (realTracks ?? const <MockTrack>[])
        : mockTracks
              .where(
                (track) =>
                    track.title.toLowerCase().contains(lowerQuery) ||
                    track.artist.toLowerCase().contains(lowerQuery),
              )
              .toList(growable: false);
    final playlists = realMode
        ? (realPlaylists ?? const <MockCollection>[])
        : matches
              .where((item) => item.kind == MockKind.playlist)
              .toList(growable: false);
    final artists = realMode
        ? (realArtists ?? const <MockCollection>[])
        : matches
              .where((item) => item.kind == MockKind.artist)
              .toList(growable: false);
    final noResults = matches.isEmpty && tracks.isEmpty;
    final emptyForFilter = noResults
        ? true
        : switch (filter) {
            1 => tracks.isEmpty,
            2 => playlists.isEmpty,
            3 => artists.isEmpty,
            _ => false,
          };
    final collections = realMode
        ? matches
        : (matches.isEmpty
              ? mockCollections.take(8).toList(growable: false)
              : matches);
    final resultTracks = realMode
        ? tracks
        : (tracks.isEmpty ? mockTracks.take(6).toList() : tracks);
    final topCollection = collections.isNotEmpty
        ? collections.first
        : (resultTracks.isNotEmpty
              ? MockCollection(
                  id: 'search-$query',
                  title: resultTracks.first.title,
                  subtitle: resultTracks.first.artist,
                  kind: MockKind.playlist,
                  color: resultTracks.first.color,
                  icon: Icons.music_note,
                  tracks: resultTracks.take(4).toList(growable: false),
                )
              : null);
    void playTracks(int _) {
      onPlay(
        MockCollection(
          id: 'search-$query',
          title: '搜索：$query',
          subtitle: '',
          kind: MockKind.playlist,
          color: SpotifyTokens.backgroundHighlight,
          icon: Icons.music_note,
          tracks: tracks.isEmpty ? resultTracks : tracks,
        ),
      );
    }

    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Match ytspot: a narrow main view stacks the top result above the
          // songs instead of squeezing track titles to a few letters.
          final stackTop = constraints.maxWidth < 760;
          const heading = TextStyle(
            color: SpotifyTokens.textBase,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: -.24,
          );
          final topSection = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text('最佳结果', style: heading),
              const SizedBox(height: 8),
              if (topCollection != null)
                _MockTopResult(
                  item: topCollection,
                  onTap: () => onOpen(topCollection),
                  onPlay: () => onPlay(topCollection),
                ),
            ],
          );
          final songsSection = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text('歌曲', style: heading),
              const SizedBox(height: 8),
              MockTrackTable(
                tracks: resultTracks.take(4).toList(growable: false),
                currentId: currentTrackId,
                showHeader: false,
                showAlbum: false,
                onPlay: playTracks,
              ),
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // .search-chips: sticky, full-width, 8/24 padding.
              Container(
                width: double.infinity,
                color: SpotifyTokens.backgroundBase,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      for (var index = 0; index < 4; index++) ...<Widget>[
                        if (index > 0) const SizedBox(width: 8),
                        _MockChip(
                          label: const <String>['全部', '单曲', '歌单', '艺术家'][index],
                          selected: filter == index,
                          onTap: () => onFilterChanged?.call(index),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  key: PageStorageKey<String>('mock-search-$query'),
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                  children: <Widget>[
                    if (emptyForFilter)
                      _MockEmptySearch(query: query, filterIndex: filter)
                    else if (filter == 0) ...<Widget>[
                      if (stackTop)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            topSection,
                            const SizedBox(height: 24),
                            songsSection,
                          ],
                        )
                      else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(flex: 2, child: topSection),
                            const SizedBox(width: 24),
                            Expanded(flex: 3, child: songsSection),
                          ],
                        ),
                      const SizedBox(height: 24),
                      const Text('歌单', style: heading),
                      const SizedBox(height: 16),
                      _MockCardGrid(
                        items: collections,
                        onOpen: onOpen,
                        onPlay: onPlay,
                      ),
                    ] else if (filter == 1)
                      MockTrackTable(
                        tracks: resultTracks,
                        currentId: currentTrackId,
                        showAlbum: true,
                        onPlay: playTracks,
                      )
                    else
                      _MockCardGrid(
                        items: filter == 2 ? playlists : artists,
                        onOpen: onOpen,
                        onPlay: onPlay,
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

class _MockEmptySearch extends StatelessWidget {
  const _MockEmptySearch({required this.query, required this.filterIndex});

  final String query;
  final int filterIndex;

  @override
  Widget build(BuildContext context) {
    final label = switch (filterIndex) {
      1 => '单曲',
      2 => '歌单',
      3 => '艺术家',
      _ => '',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Text(
            label.isEmpty ? '未找到“$query”' : '未找到$label“$query”',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SpotifyTokens.textBase,
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: -.64,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '请检查拼写，或尝试更少、不同的关键词。',
            textAlign: TextAlign.center,
            style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _MockTopResult extends StatefulWidget {
  const _MockTopResult({
    required this.item,
    required this.onTap,
    required this.onPlay,
  });

  final MockCollection item;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  @override
  State<_MockTopResult> createState() => _MockTopResultState();
}

class _MockTopResultState extends State<_MockTopResult> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered
            ? SpotifyTokens.backgroundCardHover
            : SpotifyTokens.backgroundCard,
        borderRadius: SpotifyTokens.radiusLarger2All,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Stack(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    MockArtwork(
                      color: item.color,
                      icon: item.icon,
                      size: 92,
                      radius: SpotifyTokens.radiusBaseAll,
                      circular: item.kind == MockKind.artist,
                      coverUrl: item.coverUrl,
                      shadow: const <BoxShadow>[SpotifyTokens.cardShadow],
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.only(right: 24),
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.64,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(right: 64),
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
              Positioned(
                right: 16,
                top: 16,
                child: AnimatedOpacity(
                  opacity: _hovered ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: Builder(
                      builder: (BuildContext buttonContext) => IconButton(
                        tooltip: '更多',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        icon: const Icon(Icons.more_horiz, size: 24),
                        color: SpotifyTokens.textSubdued,
                        onPressed: () => showMockCollectionMenu(
                          buttonContext,
                          item,
                          onPlay: widget.onPlay,
                          onOpen: widget.onTap,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 20,
                bottom: 20,
                child: AnimatedOpacity(
                  opacity: _hovered ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: MockGreenPlay(size: 48, onPressed: widget.onPlay),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `grid-template-columns: repeat(auto-fill, minmax(180px, 1fr))`.
class _MockCardGrid extends StatelessWidget {
  const _MockCardGrid({
    required this.items,
    required this.onOpen,
    required this.onPlay,
  });

  final List<MockCollection> items;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final width = constraints.maxWidth;
        final columns = ((width + 16) / 196).floor().clamp(2, 8);
        final tileWidth = (width - 16 * (columns - 1)) / columns;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            mainAxisExtent: tileWidth + SpotifyTokens.shelfCardExtraHeight,
          ),
          itemCount: items.length,
          itemBuilder: (BuildContext context, int index) {
            final item = items[index];
            return MockCardTile(
              collection: item,
              onTap: () => onOpen(item),
              onPlay: () => onPlay(item),
            );
          },
        );
      },
    );
  }
}

class _BrowseView extends StatelessWidget {
  const _BrowseView({
    this.onOpenMood,
    this.recentSearches = const <String>[],
    this.onSearch,
    this.onRemoveRecent,
    this.onClearRecent,
  });

  final void Function(String title, int index)? onOpenMood;
  final List<String> recentSearches;
  final ValueChanged<String>? onSearch;
  final ValueChanged<String>? onRemoveRecent;
  final VoidCallback? onClearRecent;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // .tile-grid: repeat(auto-fill, minmax(180px, 1fr)), gap 16.
        final width = constraints.maxWidth - 48;
        final columns = ((width + 16) / 196).floor().clamp(1, 8);
        final tileWidth = (width - 16 * (columns - 1)) / columns;
        return ListView(
          key: const PageStorageKey<String>('mock-browse'),
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: <Widget>[
            if (recentSearches.isNotEmpty) ...<Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '最近搜索',
                        style: TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.24,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onClearRecent,
                      style: TextButton.styleFrom(
                        foregroundColor: SpotifyTokens.textSubdued,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('清除'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final query in recentSearches)
                    _MockRecentChip(
                      query: query,
                      onTap: () => onSearch?.call(query),
                      onRemove: () => onRemoveRecent?.call(query),
                    ),
                ],
              ),
              const SizedBox(height: 24),
            ],
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                mainAxisExtent: tileWidth * 9 / 16,
              ),
              itemCount: mockGenres.length,
              itemBuilder: (BuildContext context, int index) {
                final genre = mockGenres[index];
                final color = _genreColor(index);
                return Material(
                  color: color,
                  borderRadius: SpotifyTokens.radiusLarger2All,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onOpenMood?.call(genre, index),
                    child: Stack(
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            genre,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.2,
                            ),
                          ),
                        ),
                        Positioned(
                          right: -14,
                          bottom: -6,
                          child: Transform.rotate(
                            angle: .4363323, // 25deg
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: SpotifyTokens.tileDecoration,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _MockRecentChip extends StatefulWidget {
  const _MockRecentChip({
    required this.query,
    required this.onTap,
    required this.onRemove,
  });

  final String query;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  State<_MockRecentChip> createState() => _MockRecentChipState();
}

class _MockRecentChipState extends State<_MockRecentChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: _hovered
            ? SpotifyTokens.tintedHighlight
            : SpotifyTokens.tintedBase,
        borderRadius: BorderRadius.circular(500),
        child: SizedBox(
          height: 32,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              InkWell(
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(500),
                ),
                onTap: widget.onTap,
                child: Padding(
                  padding: const EdgeInsets.only(left: 14, right: 8),
                  child: Center(
                    child: Text(
                      widget.query,
                      style: const TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
              InkWell(
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(500),
                ),
                onTap: widget.onRemove,
                child: const Padding(
                  padding: EdgeInsets.only(
                    left: 4,
                    right: 10,
                    top: 8,
                    bottom: 8,
                  ),
                  child: Icon(
                    Icons.close,
                    size: 10,
                    color: SpotifyTokens.textSubdued,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _genreColor(int index) {
  const colors = <Color>[
    Color(0xFF8D67AB),
    Color(0xFFE13300),
    Color(0xFFBA5D07),
    Color(0xFFE8115B),
    Color(0xFF27856A),
    Color(0xFF503750),
    Color(0xFF608108),
    Color(0xFF8C1932),
    Color(0xFF148A08),
    Color(0xFF477D95),
    Color(0xFFB49BC8),
    Color(0xFFDC148C),
    Color(0xFFE91429),
    Color(0xFF0D73EC),
    Color(0xFF777777),
    Color(0xFF1E3264),
  ];
  return colors[index % colors.length];
}

final Map<String, String> _mockCollectionSortOrders = <String, String>{};

class MockCollectionPage extends ConsumerStatefulWidget {
  const MockCollectionPage({
    super.key,
    required this.collection,
    required this.currentTrackId,
    required this.onPlay,
    required this.onOpen,
    this.onShowAll,
    this.onPlayTrack,
    this.onEditPlaylist,
    this.onDeletePlaylist,
  });

  final MockCollection collection;
  final String currentTrackId;
  final ValueChanged<MockCollection> onPlay;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockShelf>? onShowAll;
  final void Function(MockCollection collection, int index)? onPlayTrack;
  final ValueChanged<MockCollection>? onEditPlaylist;
  final ValueChanged<MockCollection>? onDeletePlaylist;

  @override
  ConsumerState<MockCollectionPage> createState() => _MockCollectionPageState();
}

class _MockCollectionPageState extends ConsumerState<MockCollectionPage> {
  static const List<String> _sortOrders = <String>[
    '自定义顺序',
    '标题',
    '艺术家',
    '专辑',
    '时长',
  ];

  bool _saved = false;
  bool _findOpen = false;
  String _findQuery = '';
  String _sortOrder = '自定义顺序';
  final TextEditingController _findController = TextEditingController();
  late List<MockTrack> _tracks;

  String get _sortKey =>
      '${widget.collection.kind.name}:${widget.collection.id}';

  @override
  void initState() {
    super.initState();
    _tracks = List<MockTrack>.of(widget.collection.tracks);
    _sortOrder = _mockCollectionSortOrders[_sortKey] ?? '自定义顺序';
    _findController.addListener(() {
      if (_findController.text != _findQuery) {
        setState(() => _findQuery = _findController.text);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MockCollectionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.collection.id != widget.collection.id) {
      _saved = false;
      _findOpen = false;
      _findQuery = '';
      _findController.clear();
      _tracks = List<MockTrack>.of(widget.collection.tracks);
      _sortOrder = _mockCollectionSortOrders[_sortKey] ?? '自定义顺序';
    } else if (oldWidget.collection.tracks != widget.collection.tracks) {
      _tracks = List<MockTrack>.of(widget.collection.tracks);
    }
  }

  @override
  void dispose() {
    _findController.dispose();
    super.dispose();
  }

  int _durationSeconds(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }

  List<(int, MockTrack)> _visibleTrackRows() {
    final query = _findQuery.trim().toLowerCase();
    final rows = <(int, MockTrack)>[];
    for (var index = 0; index < _tracks.length; index++) {
      final track = _tracks[index];
      if (query.isNotEmpty &&
          !'${track.title} ${track.artist} ${track.album}'
              .toLowerCase()
              .contains(query)) {
        continue;
      }
      rows.add((index, track));
    }
    if (_sortOrder != '自定义顺序') {
      rows.sort((a, b) {
        final left = a.$2;
        final right = b.$2;
        return switch (_sortOrder) {
          '标题' => left.title.toLowerCase().compareTo(right.title.toLowerCase()),
          '艺术家' => left.artist.toLowerCase().compareTo(
            right.artist.toLowerCase(),
          ),
          '专辑' => left.album.toLowerCase().compareTo(right.album.toLowerCase()),
          '时长' => _durationSeconds(
            left.duration,
          ).compareTo(_durationSeconds(right.duration)),
          _ => 0,
        };
      });
    }
    return rows;
  }

  Future<void> _removeTrack(MockTrack track) async {
    try {
      await ref
          .read(onlineActionsProvider)
          .setNeteasePlaylistTrack(
            playlistId: widget.collection.id,
            trackId: track.realTrack?.id ?? track.id,
            add: false,
          );
      if (!mounted) return;
      setState(() => _tracks.removeWhere((item) => item.id == track.id));
      showMockToast('已从歌单移除《${track.title}》');
    } catch (error) {
      if (mounted) showMockToast('移除失败：$error');
    }
  }

  Future<void> _showAddSongsDialog() async {
    final added = await showDialog<List<MockTrack>>(
      context: context,
      builder: (BuildContext dialogContext) {
        return _PlaylistAddSongsDialog(
          playlistId: widget.collection.id,
          source: widget.collection.onlineSource ?? 'netease',
          existingIds: _tracks.map((track) => track.id).toSet(),
        );
      },
    );
    if (added == null || added.isEmpty || !mounted) return;
    setState(() {
      for (final track in added) {
        if (!_tracks.any((item) => item.id == track.id)) {
          _tracks.add(track);
        }
      }
    });
    showMockToast('已添加 ${added.length} 首歌曲');
  }

  Future<void> _toggleRealFavorite({
    required Future<void> Function() action,
    required bool wasSaved,
  }) async {
    try {
      await action();
      if (mounted) {
        showMockToast(wasSaved ? '已从音乐库移除' : '已添加到音乐库');
      }
    } catch (error) {
      if (mounted) showMockToast('操作失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final collection = widget.collection;
    final currentTrackId = widget.currentTrackId;
    final onPlay = widget.onPlay;
    final onShowAll = widget.onShowAll;
    if (collection.kind == MockKind.artist) {
      return _MockArtistPage(
        collection: collection,
        currentTrackId: currentTrackId,
        onPlay: onPlay,
        onOpen: widget.onOpen,
        onShowAll: onShowAll,
      );
    }
    final isReal = collection.onlineSource == 'netease';
    final isRealPlaylist = isReal && collection.kind == MockKind.playlist;
    final isRealAlbum = isReal && collection.kind == MockKind.album;
    final owned = collection.ownedByViewer;
    final favoriteAsync = isRealPlaylist && !owned
        ? ref.watch(onlineNeteasePlaylistFavoriteProvider(collection.id))
        : isRealAlbum
        ? ref.watch(onlineNeteaseAlbumFavoriteProvider(collection.id))
        : null;
    final saved = favoriteAsync != null
        ? (favoriteAsync.value ?? false)
        : _saved;
    final playlistMeta = isRealPlaylist
        ? ref.watch(onlinePlaylistMetaProvider(collection.id)).value
        : null;
    final description = (playlistMeta?.description.trim().isNotEmpty ?? false)
        ? playlistMeta!.description.trim()
        : (collection.description?.trim() ?? '');
    final meta = '${collection.subtitle} • ${_tracks.length} 首歌曲';
    final rows = _visibleTrackRows();
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: CustomScrollView(
        key: PageStorageKey<String>('mock-collection-${collection.id}'),
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final width = constraints.maxWidth;
                final artSize = (128 + (width - 600) / 424 * 104).clamp(
                  128.0,
                  232.0,
                );
                final titleSize = (width * .08).clamp(32.0, 96.0);
                return Container(
                  // .collection .hero: margin 0 -24px, padding 64px 24px 24px,
                  // background linear-gradient(transparent, #00000080), tint.
                  padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        collection.color,
                        Color.alphaBlend(
                          Colors.black.withValues(alpha: .5),
                          collection.color,
                        ),
                      ],
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      MockArtwork(
                        color: collection.color,
                        icon: collection.icon,
                        size: artSize,
                        coverUrl: collection.coverUrl,
                        radius: SpotifyTokens.radiusBaseAll,
                        shadow: const <BoxShadow>[SpotifyTokens.heroShadow],
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              switch (collection.kind) {
                                MockKind.album => '专辑',
                                MockKind.artist => '艺术家',
                                _ => '播放列表',
                              },
                              style: const TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              collection.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: SpotifyTokens.textBase,
                                fontSize: titleSize,
                                height: 1.05,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -titleSize * .04,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: SpotifyTokens.textSubdued,
                                fontSize: 14,
                              ),
                            ),
                            if (description.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 8),
                              Text(
                                description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xB3FFFFFF),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SliverToBoxAdapter(
            // .collection .action-bar::before: 232px gradient over the tint.
            child: Container(
              height: 232,
              padding: const EdgeInsets.only(top: 24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color.alphaBlend(
                      Colors.black.withValues(alpha: .6),
                      collection.color,
                    ),
                    SpotifyTokens.backgroundBase,
                  ],
                ),
              ),
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: <Widget>[
                      MockGreenPlay(
                        size: 56,
                        onPressed: () => onPlay(collection),
                      ),
                      const SizedBox(width: 24),
                      if (!owned)
                        IconButton(
                          tooltip: '喜欢',
                          icon: Icon(
                            saved ? Icons.favorite : Icons.favorite_border,
                            size: 28,
                          ),
                          color: saved
                              ? SpotifyTokens.green
                              : SpotifyTokens.textSubdued,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 32,
                          ),
                          onPressed: () {
                            if (isRealPlaylist) {
                              unawaited(
                                _toggleRealFavorite(
                                  wasSaved: saved,
                                  action: () => ref
                                      .read(libraryFavoriteActionsProvider)
                                      .toggleNeteasePlaylist(collection.id),
                                ),
                              );
                              return;
                            }
                            if (isRealAlbum) {
                              unawaited(
                                _toggleRealFavorite(
                                  wasSaved: saved,
                                  action: () => ref
                                      .read(libraryFavoriteActionsProvider)
                                      .toggleNeteaseAlbum(collection.id),
                                ),
                              );
                              return;
                            }
                            setState(() => _saved = !_saved);
                            showMockToast(_saved ? '已添加到音乐库' : '已从音乐库移除');
                          },
                        ),
                      const SizedBox(width: 24),
                      Builder(
                        builder: (BuildContext buttonContext) => IconButton(
                          tooltip: '更多',
                          icon: const Icon(Icons.more_horiz, size: 28),
                          color: SpotifyTokens.textSubdued,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 32,
                          ),
                          onPressed: () => showMockCollectionMenu(
                            buttonContext,
                            collection,
                            onPlay: () => onPlay(collection),
                            canOpen: false,
                            onEdit: collection.ownedByViewer
                                ? () => widget.onEditPlaylist?.call(collection)
                                : null,
                            onDelete: collection.ownedByViewer
                                ? () =>
                                      widget.onDeletePlaylist?.call(collection)
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Row(
                children: <Widget>[
                  if (isRealPlaylist && owned)
                    IconButton(
                      tooltip: '添加歌曲',
                      icon: const Icon(Icons.add_circle_outline, size: 24),
                      color: SpotifyTokens.textSubdued,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 32,
                        height: 32,
                      ),
                      onPressed: _showAddSongsDialog,
                    ),
                  if (isRealPlaylist && owned) const SizedBox(width: 8),
                  if (_findOpen)
                    Expanded(
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: SpotifyTokens.tintedHighlight,
                          borderRadius: SpotifyTokens.radiusBaseAll,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.search,
                              size: 16,
                              color: SpotifyTokens.textSubdued,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _findController,
                                autofocus: true,
                                style: const TextStyle(
                                  color: SpotifyTokens.textBase,
                                  fontSize: 14,
                                ),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  hintText: '搜索歌单',
                                  hintStyle: TextStyle(
                                    color: SpotifyTokens.textSubdued,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                            if (_findQuery.isNotEmpty)
                              InkWell(
                                onTap: () => _findController.clear(),
                                child: const Icon(
                                  Icons.close,
                                  size: 16,
                                  color: SpotifyTokens.textSubdued,
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: _findOpen ? '关闭搜索' : '搜索歌单',
                    icon: Icon(
                      _findOpen ? Icons.close : Icons.search,
                      size: 24,
                    ),
                    color: SpotifyTokens.textSubdued,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: () => setState(() {
                      _findOpen = !_findOpen;
                      if (!_findOpen) _findController.clear();
                    }),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: '排序',
                    color: SpotifyTokens.backgroundElevatedHighlight,
                    padding: EdgeInsets.zero,
                    onSelected: (value) => setState(() {
                      _sortOrder = value;
                      _mockCollectionSortOrders[_sortKey] = value;
                    }),
                    itemBuilder: (_) => <PopupMenuEntry<String>>[
                      for (final order in _sortOrders)
                        PopupMenuItem<String>(
                          value: order,
                          height: 40,
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  order,
                                  style: const TextStyle(
                                    color: SpotifyTokens.textBase,
                                  ),
                                ),
                              ),
                              if (_sortOrder == order)
                                const Icon(
                                  Icons.check,
                                  size: 18,
                                  color: SpotifyTokens.green,
                                ),
                            ],
                          ),
                        ),
                    ],
                    child: const SizedBox(
                      width: 32,
                      height: 32,
                      child: Icon(
                        Icons.sort,
                        size: 24,
                        color: SpotifyTokens.textSubdued,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SliverPersistentHeader(
            pinned: true,
            delegate: _MockTrackHeaderDelegate(),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          if (rows.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 48,
                ),
                child: Center(
                  child: Column(
                    children: <Widget>[
                      Text(
                        _findQuery.trim().isNotEmpty
                            ? '未能找到“${_findQuery.trim()}”'
                            : '还没有歌曲',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _findQuery.trim().isNotEmpty
                            ? '请检查拼写，或尝试更少、不同的关键词。'
                            : '在歌曲菜单中添加到这个歌单。',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: SpotifyTokens.textSubdued,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (BuildContext context, int index) {
                  final originalIndex = rows[index].$1;
                  final track = rows[index].$2;
                  return MockTrackRow(
                    index: index,
                    track: track,
                    current: track.id == currentTrackId,
                    showAlbum: true,
                    onTap: () => widget.onPlayTrack == null
                        ? onPlay(collection)
                        : widget.onPlayTrack!(collection, originalIndex),
                    onRemoveFromPlaylist: isRealPlaylist && owned
                        ? () => _removeTrack(track)
                        : null,
                  );
                },
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}

class _MockTrackHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _MockTrackHeaderDelegate();

  @override
  double get minExtent => SpotifyTokens.trackHeaderHeight;

  @override
  double get maxExtent => SpotifyTokens.trackHeaderHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    // .track-row.head.stuck paints the elevated background; otherwise the
    // header is transparent over the collection hero / action bar.
    return MockTrackHeader(
      color: overlapsContent
          ? SpotifyTokens.backgroundElevatedBase
          : Colors.transparent,
    );
  }

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return false;
  }
}

class _MockArtistPage extends ConsumerStatefulWidget {
  const _MockArtistPage({
    required this.collection,
    required this.currentTrackId,
    required this.onPlay,
    required this.onOpen,
    this.onShowAll,
  });

  final MockCollection collection;
  final String currentTrackId;
  final ValueChanged<MockCollection> onPlay;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockShelf>? onShowAll;

  @override
  ConsumerState<_MockArtistPage> createState() => _MockArtistPageState();
}

class _MockArtistPageState extends ConsumerState<_MockArtistPage> {
  bool _following = false;
  bool _followBusy = false;

  @override
  void didUpdateWidget(covariant _MockArtistPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.collection.id != widget.collection.id) {
      _following = false;
      _followBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final collection = widget.collection;
    final currentTrackId = widget.currentTrackId;
    final onPlay = widget.onPlay;
    final onOpen = widget.onOpen;
    final onShowAll = widget.onShowAll;
    final isReal = collection.onlineSource == 'netease';
    final followInfo = isReal
        ? ref.watch(onlineArtistFollowInfoProvider(collection.id)).value
        : null;
    final following = isReal ? (followInfo?.followed ?? false) : _following;
    final albums = isReal
        ? (ref
                      .watch(
                        onlineArtistAlbumsPageProvider((
                          id: collection.id,
                          page: 1,
                          limit: 20,
                        )),
                      )
                      .value
                      ?.albums ??
                  const <OnlineArtistAlbum>[])
              .map(
                (album) => realArtistAlbumCollection(
                  album,
                  artistName: collection.title,
                ),
              )
              .toList(growable: false)
        : mockShelves.firstWhere((shelf) => shelf.title == '热门专辑').items;
    final heroHeight = (MediaQuery.sizeOf(context).height * .4).clamp(
      280.0,
      double.infinity,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final titleSize = (constraints.maxWidth * .08).clamp(32.0, 96.0);
        return ListView(
          key: PageStorageKey<String>('mock-artist-${collection.id}'),
          padding: EdgeInsets.zero,
          children: <Widget>[
            SizedBox(
              height: heroHeight,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  MockArtwork(
                    color: collection.color,
                    icon: Icons.person,
                    // 用 Hero 实际宽度作为解码尺寸，桌面宽屏下避免按 hero 高度
                    // 解码小图后横向拉伸导致模糊。
                    size: constraints.maxWidth,
                    coverUrl: collection.coverUrl,
                    radius: BorderRadius.zero,
                  ),
                  // .artist-hero inset shadow: inset 0 -120px 120px -40px #000a.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[Colors.transparent, Color(0xAA000000)],
                        stops: <double>[.55, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          '已验证艺术家',
                          style: TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          collection.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: titleSize,
                            height: 1.05,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -titleSize * .04,
                            shadows: const <Shadow>[
                              Shadow(
                                color: Color(0x66000000),
                                blurRadius: 20,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Row(
                children: <Widget>[
                  MockGreenPlay(size: 56, onPressed: () => onPlay(collection)),
                  const SizedBox(width: 24),
                  OutlinedButton(
                    onPressed: _followBusy
                        ? null
                        : () async {
                            if (!isReal) {
                              setState(() => _following = !_following);
                              showMockToast(
                                _following
                                    ? '已关注 ${collection.title}'
                                    : '已取消关注 ${collection.title}',
                              );
                              return;
                            }
                            final next = !following;
                            setState(() => _followBusy = true);
                            try {
                              await ref
                                  .read(onlineActionsProvider)
                                  .setArtistFollow(
                                    artistId: collection.id,
                                    followed: next,
                                  );
                              if (!mounted) return;
                              showMockToast(
                                next
                                    ? '已关注 ${collection.title}'
                                    : '已取消关注 ${collection.title}',
                              );
                            } catch (error) {
                              if (mounted) showMockToast('操作失败：$error');
                            } finally {
                              if (mounted) setState(() => _followBusy = false);
                            }
                          },
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: following
                            ? SpotifyTokens.green
                            : const Color(0x80FFFFFF),
                      ),
                      foregroundColor: following
                          ? SpotifyTokens.green
                          : SpotifyTokens.textBase,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: const StadiumBorder(),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(following ? '已关注' : '关注'),
                  ),
                  const SizedBox(width: 24),
                  Builder(
                    builder: (BuildContext buttonContext) => IconButton(
                      tooltip: '更多',
                      icon: const Icon(Icons.more_horiz, size: 28),
                      color: SpotifyTokens.textSubdued,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 32,
                        height: 32,
                      ),
                      onPressed: () => showMockCollectionMenu(
                        buttonContext,
                        collection,
                        onPlay: () => onPlay(collection),
                        canOpen: false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Text(
                '热门歌曲',
                style: TextStyle(
                  color: SpotifyTokens.textBase,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.24,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: MockTrackTable(
                tracks: collection.tracks,
                currentId: currentTrackId,
                showHeader: false,
                onPlay: (_) => onPlay(collection),
              ),
            ),
            if (albums.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: MockShelfRow(
                  shelf: MockShelf(title: '专辑', items: albums, showAll: false),
                  onOpen: onOpen,
                  onPlay: onPlay,
                  onShowAll: onShowAll == null
                      ? null
                      : () => onShowAll(
                          MockShelf(title: '专辑', items: albums, showAll: false),
                        ),
                ),
              ),
            const SizedBox(height: 32),
          ],
        );
      },
    );
  }
}

class MockSettingsPage extends StatefulWidget {
  const MockSettingsPage({super.key, this.onDownloads, this.onTransfer});

  final VoidCallback? onDownloads;
  final VoidCallback? onTransfer;

  @override
  State<MockSettingsPage> createState() => _MockSettingsPageState();
}

class _MockSettingsPageState extends State<MockSettingsPage> {
  int _mode = 2;
  bool _fade = true;
  bool _autoplay = true;
  bool _normalize = false;
  bool _explicit = true;
  String _quality = '极高';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final horizontal = constraints.maxWidth > 964
            ? (constraints.maxWidth - 900) / 2
            : 32.0;
        return ListView(
          key: const PageStorageKey<String>('mock-settings'),
          padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 64),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text('设置', style: theme.textTheme.headlineMedium),
            ),
            const SizedBox(height: 32),
            const _MockSkinSection(),
            const SizedBox(height: 32),
            _SettingsSection(
              title: '音源与账号',
              children: <Widget>[
                for (var index = 0; index < 4; index++)
                  _SettingsRow(
                    title: const <String>[
                      '网易云音乐',
                      '本地音乐',
                      'Subsonic',
                      'QQ 音乐',
                    ][index],
                    subtitle: const <String>[
                      '已登录 • 会员',
                      '音乐库',
                      '服务器',
                      '暂缓接入',
                    ][index],
                    trailing: _mode == index
                        ? const Icon(Icons.check, color: SpotifyTokens.green)
                        : null,
                    onTap: () => setState(() => _mode = index),
                  ),
              ],
            ),
            const SizedBox(height: 32),
            _SettingsSection(
              title: '播放',
              children: <Widget>[
                _SettingsRow(
                  title: '淡入淡出',
                  subtitle: '切歌和暂停时平滑调整音量',
                  trailing: _MockSwitch(
                    value: _fade,
                    onChanged: (value) => setState(() => _fade = value),
                  ),
                ),
                _SettingsRow(
                  title: '自动播放',
                  subtitle: '在当前播放内容结束后继续播放相似歌曲',
                  trailing: _MockSwitch(
                    value: _autoplay,
                    onChanged: (value) => setState(() => _autoplay = value),
                  ),
                ),
                _SettingsRow(
                  title: '音量标准化',
                  subtitle: '让不同歌曲的音量保持一致',
                  trailing: _MockSwitch(
                    value: _normalize,
                    onChanged: (value) => setState(() => _normalize = value),
                  ),
                ),
                _SettingsRow(
                  title: '允许露骨内容',
                  subtitle: '在播放和搜索中显示露骨内容',
                  trailing: _MockSwitch(
                    value: _explicit,
                    onChanged: (value) => setState(() => _explicit = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            _SettingsSection(
              title: '音质',
              children: <Widget>[
                _SettingsRow(
                  title: '流媒体音质',
                  subtitle: _quality,
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: SpotifyTokens.textSubdued,
                  ),
                  onTap: () =>
                      setState(() => _quality = _quality == '极高' ? '高' : '极高'),
                ),
                _SettingsRow(
                  title: '下载音质',
                  subtitle: '极高',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: SpotifyTokens.textSubdued,
                  ),
                  onTap: () => showMockToast('下载音质：极高'),
                ),
              ],
            ),
            const SizedBox(height: 32),
            _SettingsSection(
              title: '显示',
              children: <Widget>[
                _SettingsRow(
                  title: '字体大小',
                  subtitle: '默认',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: SpotifyTokens.textSubdued,
                  ),
                  onTap: () => showMockToast('字体大小：默认'),
                ),
                _SettingsRow(
                  title: '语言',
                  subtitle: '简体中文',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: SpotifyTokens.textSubdued,
                  ),
                  onTap: () => showMockToast('语言：简体中文'),
                ),
              ],
            ),
            const SizedBox(height: 32),
            _SettingsSection(
              title: '存储',
              children: <Widget>[
                _SettingsRow(
                  title: '缓存占用',
                  subtitle: '1.2 GB',
                  trailing: TextButton(
                    onPressed: () => showMockToast('缓存已清除'),
                    child: const Text('清除缓存'),
                  ),
                ),
                _SettingsRow(
                  title: '下载',
                  subtitle: '仅 Wi-Fi',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: SpotifyTokens.textSubdued,
                  ),
                  onTap: widget.onDownloads,
                ),
              ],
            ),
            const SizedBox(height: 32),
            _SettingsSection(
              title: '导入',
              children: <Widget>[
                _SettingsRow(
                  title: '从 Spotify 导入',
                  subtitle: '导入喜欢的歌曲、歌单、专辑和艺术家',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: SpotifyTokens.textSubdued,
                  ),
                  onTap: widget.onTransfer,
                ),
              ],
            ),
            const SizedBox(height: 32),
            const _MockPreviewSection(),
            const SizedBox(height: 32),
            _SettingsSection(
              title: '关于',
              children: <Widget>[
                const _SettingsRow(
                  title: 'Laetibeat',
                  subtitle: 'Spotify Desktop Skin',
                ),
                const _SettingsRow(title: '版本', subtitle: 'UI Prototype'),
                _SettingsRow(
                  title: '键盘快捷键',
                  subtitle: '查看所有快捷键',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: SpotifyTokens.textSubdued,
                  ),
                  onTap: () => showSpotifyShortcutsDialog(context),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _MockSkinSection extends ConsumerWidget {
  const _MockSkinSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appSkinProvider);
    return _SettingsSection(
      title: '主题',
      children: <Widget>[
        for (final option in AppSkinId.values)
          _SettingsRow(
            title: option.label,
            subtitle: current == option ? '当前主题' : option.description,
            trailing: current == option
                ? const Icon(Icons.check, color: SpotifyTokens.green)
                : null,
            onTap: () => ref.read(appSkinProvider.notifier).setSkin(option),
          ),
      ],
    );
  }
}

class _MockPreviewSection extends ConsumerWidget {
  const _MockPreviewSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final useMock = ref.watch(spotifyMockPreviewProvider);
    return _SettingsSection(
      title: '预览',
      children: <Widget>[
        _SettingsRow(
          title: 'Mock 预览',
          subtitle: useMock ? '桌面端当前显示假数据 Mock 页面' : '桌面端当前显示真实数据页面',
          trailing: _MockSwitch(
            value: useMock,
            onChanged: ref.read(spotifyMockPreviewProvider.notifier).setEnabled,
          ),
        ),
      ],
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      color: SpotifyTokens.textBase,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: SpotifyTokens.textSubdued,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 24),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class _MockSwitch extends StatefulWidget {
  const _MockSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<_MockSwitch> createState() => _MockSwitchState();
}

class _MockSwitchState extends State<_MockSwitch> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final background = widget.value
        ? (_hovered ? SpotifyTokens.toggleOnHover : SpotifyTokens.toggleOn)
        : (_hovered ? SpotifyTokens.toggleOffHover : SpotifyTokens.toggleOff);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => widget.onChanged(!widget.value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 42,
          height: 24,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(24),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 150),
            alignment: widget.value
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: SpotifyTokens.textBase,
                shape: BoxShape.circle,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(0x4D000000),
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MockMorePage extends StatelessWidget {
  const MockMorePage({
    super.key,
    required this.title,
    required this.items,
    required this.onOpen,
    required this.onPlay,
  });

  final String title;
  final List<MockCollection> items;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: ListView(
        key: PageStorageKey<String>('mock-more-$title'),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 16),
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: SpotifyTokens.textBase,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -.24,
              ),
            ),
          ),
          _MockCardGrid(items: items, onOpen: onOpen, onPlay: onPlay),
        ],
      ),
    );
  }
}

class MockMoodPage extends StatelessWidget {
  const MockMoodPage({
    super.key,
    required this.title,
    required this.shelves,
    required this.onOpen,
    required this.onPlay,
    this.onShowAll,
  });

  final String title;
  final List<MockShelf> shelves;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;
  final ValueChanged<MockShelf>? onShowAll;

  @override
  Widget build(BuildContext context) {
    final tint = shelves.isNotEmpty && shelves.first.items.isNotEmpty
        ? shelves.first.items.first.color
        : SpotifyTokens.green;
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final titleSize = (constraints.maxWidth * .08).clamp(32.0, 80.0);
          return Stack(
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 332,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        tint.withValues(alpha: .85),
                        SpotifyTokens.backgroundBase,
                      ],
                    ),
                  ),
                ),
              ),
              ListView(
                key: PageStorageKey<String>('mock-mood-$title'),
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 48, 0, 16),
                    child: Text(
                      title,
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
                  ),
                  for (final shelf in shelves)
                    MockShelfRow(
                      shelf: shelf,
                      onOpen: onOpen,
                      onPlay: onPlay,
                      onShowAll: onShowAll == null
                          ? null
                          : () => onShowAll!(shelf),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class MockExplorePage extends StatelessWidget {
  const MockExplorePage({
    super.key,
    required this.onOpen,
    required this.onPlay,
    this.onShowAll,
  });

  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;
  final ValueChanged<MockShelf>? onShowAll;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 240,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0x9946465A),
                    SpotifyTokens.backgroundBase,
                  ],
                ),
              ),
            ),
          ),
          ListView(
            key: const PageStorageKey<String>('mock-explore'),
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 24, bottom: 8),
                child: Text(
                  'Explore',
                  style: TextStyle(
                    color: SpotifyTokens.textBase,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.24,
                  ),
                ),
              ),
              for (final shelf in mockShelves)
                MockShelfRow(
                  shelf: shelf,
                  onOpen: onOpen,
                  onPlay: onPlay,
                  onShowAll: onShowAll == null ? null : () => onShowAll!(shelf),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class MockDownloadsPage extends StatelessWidget {
  const MockDownloadsPage({
    super.key,
    required this.currentTrackId,
    required this.onPlay,
  });

  final String currentTrackId;
  final ValueChanged<MockCollection> onPlay;

  @override
  Widget build(BuildContext context) {
    const tint = Color(0xFF105C34);
    final tracks = mockTracks.take(8).toList(growable: false);
    final collection = MockCollection(
      id: 'downloads',
      title: '已下载',
      subtitle: 'ytspot',
      kind: MockKind.downloaded,
      color: tint,
      icon: Icons.download_done,
      tracks: tracks,
    );
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: ListView(
        key: const PageStorageKey<String>('mock-downloads'),
        padding: EdgeInsets.zero,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  tint,
                  Color.alphaBlend(Colors.black.withValues(alpha: .5), tint),
                ],
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                const MockArtwork(
                  color: Color(0xFF137A44),
                  icon: Icons.download_done,
                  size: 180,
                  radius: SpotifyTokens.radiusBaseAll,
                  shadow: <BoxShadow>[SpotifyTokens.heroShadow],
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        '播放列表',
                        style: TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '已下载',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 64,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -2.56,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '${tracks.length} 首歌曲 • 已保存到本地',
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
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Row(
              children: <Widget>[
                MockGreenPlay(size: 56, onPressed: () => onPlay(collection)),
                const SizedBox(width: 24),
                IconButton(
                  tooltip: '随机播放',
                  icon: const Icon(Icons.shuffle, size: 28),
                  color: SpotifyTokens.textSubdued,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: () {
                    onPlay(collection);
                    showMockToast('随机播放已下载歌曲');
                  },
                ),
                const SizedBox(width: 24),
                Builder(
                  builder: (BuildContext buttonContext) => IconButton(
                    tooltip: '更多',
                    icon: const Icon(Icons.more_horiz, size: 28),
                    color: SpotifyTokens.textSubdued,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: () => showMockCollectionMenu(
                      buttonContext,
                      collection,
                      onPlay: () => onPlay(collection),
                      canOpen: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: MockTrackTable(
              tracks: tracks,
              currentId: currentTrackId,
              onPlay: (_) => onPlay(collection),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class MockTransferPage extends StatefulWidget {
  const MockTransferPage({super.key});

  @override
  State<MockTransferPage> createState() => _MockTransferPageState();
}

class _MockTransferPageState extends State<MockTransferPage> {
  int _step = 0;
  bool _liked = true;
  bool _albums = true;
  bool _artists = true;
  Timer? _timer;
  double _progress = 0;
  bool _paused = false;
  final Set<String> _resolvedMissing = <String>{};
  final Set<String> _keptUnsure = <String>{};

  late final Set<String> _selectedPlaylists = mockCollections
      .where((item) => item.kind == MockKind.playlist)
      .map((item) => item.id)
      .toSet();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<(IconData, String, int)> _transferItems() {
    final playlists = mockCollections.where(
      (item) =>
          item.kind == MockKind.playlist &&
          _selectedPlaylists.contains(item.id),
    );
    return <(IconData, String, int)>[
      if (_liked)
        (
          Icons.favorite,
          '喜欢的歌曲',
          mockTracks.where((track) => track.liked).length,
        ),
      for (final playlist in playlists)
        (Icons.queue_music, playlist.title, playlist.tracks.length),
      if (_albums) (Icons.album, '已保存的专辑', 2),
      if (_artists) (Icons.person, '关注的艺术家', 4),
    ];
  }

  void _startImport() {
    _timer?.cancel();
    setState(() {
      _step = 2;
      _paused = false;
      _progress = 0;
    });
    _startTicker();
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 70), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _progress = (_progress + .06).clamp(0, 1);
        if (_progress >= 1) {
          timer.cancel();
          _paused = false;
          _step = 3;
          showMockToast('导入完成（模拟）');
        }
      });
    });
  }

  void _stopImport() {
    _timer?.cancel();
    setState(() {
      _paused = true;
      _step = 3;
    });
  }

  void _resumeImport() {
    setState(() {
      _step = 2;
      _paused = false;
    });
    _startTicker();
  }

  void _resetImport() {
    _timer?.cancel();
    setState(() {
      _step = 0;
      _progress = 0;
      _paused = false;
    });
  }

  static const List<(IconData, String, String)> _moves =
      <(IconData, String, String)>[
        (Icons.favorite, '喜欢的歌曲', '按相同顺序添加到喜欢的歌曲'),
        (Icons.library_music, '歌单', '复制为音乐库中的私密歌单'),
        (Icons.album, '已保存的专辑', '保存到你的音乐库'),
        (Icons.person, '关注的艺术家', '订阅到 Laetibeat'),
      ];

  @override
  Widget build(BuildContext context) {
    const tint = Color(0xFF185C38);
    final playlists = mockCollections
        .where((item) => item.kind == MockKind.playlist)
        .toList(growable: false);
    final selectedTracks =
        (_liked ? mockTracks.where((t) => t.liked).length : 0) +
        playlists
            .where((p) => _selectedPlaylists.contains(p.id))
            .fold<int>(0, (sum, p) => sum + p.tracks.length);
    final parts = <String>[
      if (selectedTracks > 0) '$selectedTracks 首歌曲',
      if (_selectedPlaylists.isNotEmpty) '${_selectedPlaylists.length} 个歌单',
      if (_albums) '已保存的专辑',
      if (_artists) '关注的艺术家',
    ];
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 332,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[tint, SpotifyTokens.backgroundBase],
                ),
              ),
            ),
          ),
          ListView(
            key: const PageStorageKey<String>('mock-transfer'),
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 64, bottom: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    _MockTransferArt(),
                    SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '导入',
                            style: TextStyle(
                              color: SpotifyTokens.textBase,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            '从 Spotify 导入',
                            style: TextStyle(
                              color: SpotifyTokens.textBase,
                              fontSize: 40,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.6,
                              height: 1.05,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            '把你喜欢的歌曲、歌单、专辑和艺人带到 Laetibeat。免费，且没有数量限制。',
                            style: TextStyle(
                              color: Color(0xB3FFFFFF),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_step == 0) ..._buildStart(context),
              if (_step == 1)
                ..._buildChoose(context, playlists, selectedTracks, parts),
              if (_step == 2) ..._buildMoving(context),
              if (_step == 3) ..._buildResults(context),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStart(BuildContext context) {
    return <Widget>[
      LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final columns = ((constraints.maxWidth + 12) / 222).floor().clamp(
            1,
            4,
          );
          final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              for (final (icon, title, desc) in _moves)
                SizedBox(
                  width: width,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      color: SpotifyTokens.tintedBase,
                      borderRadius: SpotifyTokens.radiusLarger2All,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                            color: Color(0x1FFFFFFF),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            icon,
                            size: 16,
                            color: SpotifyTokens.green,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                title,
                                style: const TextStyle(
                                  color: SpotifyTokens.textBase,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                desc,
                                style: const TextStyle(
                                  color: SpotifyTokens.textSubdued,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: <Widget>[
          _MockPillButton(
            label: '连接 Spotify',
            primary: true,
            onTap: () => setState(() => _step = 1),
          ),
        ],
      ),
      const SizedBox(height: 16),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: const Text(
          '你会在窗口中登录 Spotify。Laetibeat 只会读取你的音乐库并添加到本地账号，不会经过任何第三方服务器；导入前你可以选择要带入的内容。',
          style: TextStyle(
            color: SpotifyTokens.textSubdued,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ),
    ];
  }

  List<Widget> _buildChoose(
    BuildContext context,
    List<MockCollection> playlists,
    int selectedTracks,
    List<String> parts,
  ) {
    final likedCount = mockTracks.where((track) => track.liked).length;
    return <Widget>[
      Row(
        children: <Widget>[
          const Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    '已登录 Spotify',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: SpotifyTokens.textSubdued,
                      fontSize: 14,
                    ),
                  ),
                ),
                SizedBox(width: 6),
                Text(
                  'Mock User',
                  style: TextStyle(
                    color: SpotifyTokens.textBase,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _step = 0),
            style: TextButton.styleFrom(
              foregroundColor: SpotifyTokens.textSubdued,
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('不是我？'),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Container(
        decoration: const BoxDecoration(
          color: SpotifyTokens.tintedBase,
          borderRadius: SpotifyTokens.radiusLargerAll,
        ),
        child: _TransferPickRow(
          selected: _liked,
          icon: Icons.favorite,
          color: const Color(0xFF533B6B),
          title: '喜欢的歌曲',
          subtitle: '$likedCount 首歌曲 • 按相同顺序添加到喜欢的歌曲',
          onTap: () => setState(() => _liked = !_liked),
        ),
      ),
      const SizedBox(height: 24),
      Row(
        children: <Widget>[
          const Expanded(
            child: Text(
              '歌单',
              style: TextStyle(
                color: SpotifyTokens.textBase,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '已选 ${_selectedPlaylists.length} / ${playlists.length}',
            style: const TextStyle(
              color: SpotifyTokens.textSubdued,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 12),
          _MockPillButton(
            label: _selectedPlaylists.isEmpty ? '全选' : '清除选择',
            onTap: () => setState(() {
              if (_selectedPlaylists.isEmpty) {
                _selectedPlaylists.addAll(playlists.map((p) => p.id));
              } else {
                _selectedPlaylists.clear();
              }
            }),
          ),
        ],
      ),
      const SizedBox(height: 8),
      for (final playlist in playlists)
        _TransferPickRow(
          selected: _selectedPlaylists.contains(playlist.id),
          color: playlist.color,
          icon: playlist.icon,
          title: playlist.title,
          subtitle: '${playlist.subtitle} • ${playlist.tracks.length} 首歌曲',
          onTap: () => setState(() {
            if (!_selectedPlaylists.add(playlist.id)) {
              _selectedPlaylists.remove(playlist.id);
            }
          }),
        ),
      const SizedBox(height: 16),
      Container(
        decoration: const BoxDecoration(
          color: SpotifyTokens.tintedBase,
          borderRadius: SpotifyTokens.radiusLargerAll,
        ),
        child: Column(
          children: <Widget>[
            _TransferPickRow(
              selected: _albums,
              icon: Icons.album,
              color: const Color(0xFF2D4B63),
              title: '已保存的专辑',
              subtitle: '保存到你的音乐库',
              onTap: () => setState(() => _albums = !_albums),
            ),
            const Divider(height: 1, color: SpotifyTokens.borderSubtle),
            _TransferPickRow(
              selected: _artists,
              icon: Icons.person,
              color: const Color(0xFF315C4A),
              title: '关注的艺术家',
              subtitle: '订阅到 Laetibeat',
              onTap: () => setState(() => _artists = !_artists),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 16, 16),
        decoration: const BoxDecoration(
          color: SpotifyTokens.backgroundElevatedHighlight,
          borderRadius: SpotifyTokens.radiusLarger2All,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Color(0x80000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  parts.isEmpty ? '尚未选择内容' : '已选择 ${parts.join('、')}',
                  style: const TextStyle(
                    color: SpotifyTokens.textBase,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  '导入过程可以随时取消，不会修改你的 Spotify 资料。',
                  style: TextStyle(
                    color: SpotifyTokens.textSubdued,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            _MockPillButton(
              label: '开始导入',
              primary: true,
              onTap: () {
                if (parts.isEmpty) {
                  showMockToast('请选择要导入的内容');
                  return;
                }
                _startImport();
              },
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildMoving(BuildContext context) {
    final items = _transferItems();
    final percent = (_progress * 100).floor();
    final currentIndex = items.isEmpty
        ? 0
        : (_progress * items.length).floor().clamp(0, items.length - 1);
    final currentTitle = items.isEmpty ? '正在导入' : items[currentIndex].$2;
    return <Widget>[
      Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: SpotifyTokens.backgroundElevatedBase,
          borderRadius: SpotifyTokens.radiusLarger2All,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: Color(0x1FFFFFFF),
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: SpotifyTokens.green,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '$percent% · 正在导入 $currentTitle',
                        style: const TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '导入在后台继续，可以离开此页面。',
                        style: TextStyle(
                          color: SpotifyTokens.textSubdued,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: _stopImport,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SpotifyTokens.textBase,
                    side: const BorderSide(color: Color(0x4DFFFFFF)),
                  ),
                  child: const Text('停止'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _progress,
                minHeight: 6,
                backgroundColor: SpotifyTokens.sliderTrack,
                color: SpotifyTokens.green,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '正在处理 ${items.length} 项内容',
              style: const TextStyle(
                color: SpotifyTokens.textSubdued,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Container(
        decoration: const BoxDecoration(
          color: SpotifyTokens.backgroundElevatedBase,
          borderRadius: SpotifyTokens.radiusLarger2All,
        ),
        child: Column(
          children: <Widget>[
            for (var index = 0; index < items.length; index++) ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: <Widget>[
                    MockArtwork(
                      color: SpotifyTokens.backgroundHighlight,
                      icon: items[index].$1,
                      size: 40,
                      radius: SpotifyTokens.radiusBaseAll,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            items[index].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SpotifyTokens.textBase,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            index < currentIndex
                                ? '已导入 ${items[index].$3} 首'
                                : index == currentIndex
                                ? '正在导入…'
                                : '等待中 · ${items[index].$3} 首',
                            style: const TextStyle(
                              color: SpotifyTokens.textSubdued,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (index < currentIndex)
                      const Icon(
                        Icons.check_circle,
                        color: SpotifyTokens.green,
                        size: 20,
                      )
                    else if (index == currentIndex)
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
              if (index < items.length - 1)
                const Divider(height: 1, color: SpotifyTokens.borderSubtle),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildResults(BuildContext context) {
    final playlistCount = _selectedPlaylists.length;
    final tiles = <(String, String)>[
      if (_liked) ('喜欢的歌曲', '${mockTracks.where((t) => t.liked).length}'),
      if (playlistCount > 0) ('歌单', '$playlistCount'),
      if (_albums) ('专辑', '2'),
      if (_artists) ('艺术家', '4'),
    ];
    return <Widget>[
      Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: SpotifyTokens.backgroundElevatedBase,
          borderRadius: SpotifyTokens.radiusLarger2All,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _paused ? '导入已暂停' : '导入完成（模拟）',
              style: const TextStyle(
                color: SpotifyTokens.textBase,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '以下内容已添加到你的 Laetibeat 音乐库。',
              style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 14),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                for (final (label, count) in tiles)
                  Container(
                    constraints: const BoxConstraints(minWidth: 140),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    decoration: const BoxDecoration(
                      color: SpotifyTokens.tintedBase,
                      borderRadius: SpotifyTokens.radiusLarger2All,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          count,
                          style: const TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.64,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          style: const TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                if (_paused)
                  _MockPillButton(
                    label: '继续导入',
                    primary: true,
                    onTap: _resumeImport,
                  )
                else
                  _MockPillButton(
                    label: '再次导入',
                    primary: true,
                    onTap: _resetImport,
                  ),
                _MockPillButton(label: '重新开始', onTap: _resetImport),
              ],
            ),
          ],
        ),
      ),
      if (!_paused) ...<Widget>[
        const SizedBox(height: 16),
        _buildMissingSection(),
        const SizedBox(height: 16),
        _buildUnsureSection(),
      ],
    ];
  }

  Widget _buildMissingSection() {
    const missing = <(String, String, String)>[
      ('Midnight City Lights (Remix)', 'Song · 未找到', 'm1'),
      ('Hidden Track', 'Song · 未找到', 'm2'),
    ];
    final open = _resolvedMissing.length;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundElevatedBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  '未找到的内容',
                  style: TextStyle(
                    color: SpotifyTokens.textBase,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${missing.length - open} 项 · 可搜索替代版本或留在外面',
                style: const TextStyle(
                  color: SpotifyTokens.textSubdued,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final (title, subtitle, id) in missing)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: 14,
                            decoration: _resolvedMissing.contains(id)
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        Text(
                          _resolvedMissing.contains(id) ? '已处理' : subtitle,
                          style: const TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => setState(() {
                      if (!_resolvedMissing.add(id)) {
                        _resolvedMissing.remove(id);
                      }
                      showMockToast(
                        _resolvedMissing.contains(id) ? '已标记为已处理' : '已取消',
                      );
                    }),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SpotifyTokens.textBase,
                      side: const BorderSide(color: Color(0x4DFFFFFF)),
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(_resolvedMissing.contains(id) ? '关闭' : '查找'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUnsureSection() {
    const unsure = <(String, String, String)>[
      ('Golden', 'Golden · Marlow · 3:05', 'u1'),
      ('Blue Hour', 'Quiet Places · Sora · 4:21', 'u2'),
    ];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: SpotifyTokens.backgroundElevatedBase,
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '值得确认的匹配',
            style: TextStyle(
              color: SpotifyTokens.textBase,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '这些歌曲以近似匹配加入，可以试听后决定保留或更改。',
            style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 12),
          ),
          const SizedBox(height: 12),
          for (final (title, subtitle, id) in unsure)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: const TextStyle(
                            color: SpotifyTokens.textBase,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => setState(() {
                      if (!_keptUnsure.add(id)) _keptUnsure.remove(id);
                      showMockToast(
                        _keptUnsure.contains(id) ? '已保留此匹配' : '已取消保留',
                      );
                    }),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SpotifyTokens.textBase,
                      side: const BorderSide(color: Color(0x4DFFFFFF)),
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(_keptUnsure.contains(id) ? '已保留' : '保留'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => showMockToast('已打开匹配选项（模拟）'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SpotifyTokens.textBase,
                      side: const BorderSide(color: Color(0x4DFFFFFF)),
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('更改'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MockTransferArt extends StatelessWidget {
  const _MockTransferArt();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 128,
      height: 128,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF0D5D36),
            SpotifyTokens.green,
            Color(0xFFFF4E45),
          ],
        ),
        borderRadius: SpotifyTokens.radiusLarger2All,
        boxShadow: <BoxShadow>[SpotifyTokens.heroShadow],
      ),
      child: const Icon(Icons.upload_file, color: Colors.white, size: 56),
    );
  }
}

class _TransferPickRow extends StatelessWidget {
  const _TransferPickRow({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.icon,
    this.color,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: SpotifyTokens.radiusLargerAll,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: <Widget>[
            Icon(
              selected ? Icons.check_box : Icons.check_box_outline_blank,
              size: 20,
              color: selected ? SpotifyTokens.green : const Color(0x80FFFFFF),
            ),
            const SizedBox(width: 12),
            if (icon != null) ...<Widget>[
              MockArtwork(
                color: color ?? SpotifyTokens.backgroundHighlight,
                icon: icon!,
                size: 48,
                radius: SpotifyTokens.radiusBaseAll,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Opacity(
                opacity: selected ? 1 : .7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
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
            ),
          ],
        ),
      ),
    );
  }
}

class _MockPillButton extends StatelessWidget {
  const _MockPillButton({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: primary ? SpotifyTokens.green : Colors.transparent,
      shape: StadiumBorder(
        side: primary
            ? BorderSide.none
            : const BorderSide(color: Color(0x80FFFFFF)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: primary ? SpotifyTokens.black : SpotifyTokens.textBase,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class MockLyricsPage extends StatelessWidget {
  const MockLyricsPage({
    super.key,
    required this.track,
    required this.position,
    required this.duration,
    required this.onBack,
    required this.onFullscreen,
  });

  final MockTrack track;
  final Duration position;
  final Duration duration;
  final VoidCallback onBack;
  final VoidCallback onFullscreen;

  static String _format(Duration value) {
    final minutes = value.inMinutes;
    final seconds = (value.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds;
    final progress = maxMs <= 0
        ? 0.0
        : (position.inMilliseconds / maxMs).clamp(0.0, 1.0);
    return ColoredBox(
      color: SpotifyTokens.lyricsBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: <Widget>[
                IconButton(
                  tooltip: '返回',
                  icon: const Icon(
                    Icons.arrow_back,
                    color: SpotifyTokens.textBase,
                  ),
                  onPressed: onBack,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xB3FFFFFF),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '全屏歌词',
                  icon: const Icon(
                    Icons.fullscreen,
                    color: SpotifyTokens.textBase,
                  ),
                  onPressed: onFullscreen,
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(48, 24, 48, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        track.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        track.artist,
                        style: const TextStyle(
                          color: Color(0xB3FFFFFF),
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SpotifyLyricsView(
                    key: ValueKey<String>('mock-lyrics-${track.id}'),
                    track: track,
                    position: position,
                    duration: duration,
                    padding: const EdgeInsets.fromLTRB(48, 16, 48, 48),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Row(
              children: <Widget>[
                Text(
                  _format(position),
                  style: const TextStyle(
                    color: Color(0xB3FFFFFF),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 4,
                    color: SpotifyTokens.sliderTrack,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress,
                      child: const ColoredBox(color: SpotifyTokens.textBase),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _format(duration),
                  style: const TextStyle(
                    color: Color(0xB3FFFFFF),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaylistAddSongsDialog extends ConsumerStatefulWidget {
  const _PlaylistAddSongsDialog({
    required this.playlistId,
    required this.source,
    required this.existingIds,
  });

  final String playlistId;
  final String source;
  final Set<String> existingIds;

  @override
  ConsumerState<_PlaylistAddSongsDialog> createState() =>
      _PlaylistAddSongsDialogState();
}

class _PlaylistAddSongsDialogState
    extends ConsumerState<_PlaylistAddSongsDialog> {
  final TextEditingController _controller = TextEditingController();
  final List<MockTrack> _added = <MockTrack>[];
  final Set<String> _adding = <String>{};
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _isAdded(String id) =>
      widget.existingIds.contains(id) || _added.any((track) => track.id == id);

  Future<void> _add(rust.UiTrack track) async {
    if (_isAdded(track.id) || _adding.contains(track.id)) return;
    setState(() => _adding.add(track.id));
    try {
      await ref
          .read(onlineActionsProvider)
          .setNeteasePlaylistTrack(
            playlistId: widget.playlistId,
            trackId: track.id,
            add: true,
          );
      if (!mounted) return;
      setState(() {
        _adding.remove(track.id);
        _added.add(mockTrackFromReal(track));
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _adding.remove(track.id));
      showMockToast('添加失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim();
    return Dialog(
      backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
      child: SizedBox(
        width: 560,
        height: 560,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '添加歌曲',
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
                    onPressed: () => Navigator.of(context).pop(_added),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: SpotifyTokens.tintedHighlight,
                  borderRadius: SpotifyTokens.radiusBaseAll,
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.search,
                      size: 18,
                      color: SpotifyTokens.textSubdued,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        autofocus: true,
                        onChanged: (value) => setState(() => _query = value),
                        style: const TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 14,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: '搜索歌曲',
                          hintStyle: TextStyle(
                            color: SpotifyTokens.textSubdued,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    if (_query.isNotEmpty)
                      InkWell(
                        onTap: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: SpotifyTokens.textSubdued,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: query.isEmpty
                  ? const Center(
                      child: Text(
                        '输入关键词搜索要添加的歌曲',
                        style: TextStyle(
                          color: SpotifyTokens.textSubdued,
                          fontSize: 14,
                        ),
                      ),
                    )
                  : ref
                        .watch(
                          onlineSongSearchProvider((
                            source: widget.source,
                            query: query,
                            limit: 20,
                            offset: 0,
                          )),
                        )
                        .when(
                          loading: () => const Center(
                            child: CircularProgressIndicator(
                              color: SpotifyTokens.green,
                            ),
                          ),
                          error: (Object error, StackTrace? stack) => Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Text(
                                '搜索失败：$error',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: SpotifyTokens.textSubdued,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          data: (List<rust.UiTrack> tracks) {
                            if (tracks.isEmpty) {
                              return const Center(
                                child: Text(
                                  '没有找到歌曲',
                                  style: TextStyle(
                                    color: SpotifyTokens.textSubdued,
                                    fontSize: 14,
                                  ),
                                ),
                              );
                            }
                            return ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              itemCount: tracks.length,
                              itemBuilder: (BuildContext context, int index) {
                                final track = tracks[index];
                                final added = _isAdded(track.id);
                                final adding = _adding.contains(track.id);
                                return InkWell(
                                  borderRadius: SpotifyTokens.radiusBaseAll,
                                  onTap: added || adding
                                      ? null
                                      : () => _add(track),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        MockArtwork(
                                          color: mockColorForId(track.id),
                                          icon: Icons.music_note,
                                          size: 40,
                                          coverUrl: track.coverId,
                                          radius: SpotifyTokens.radiusBaseAll,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                              Text(
                                                track.artist,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color:
                                                      SpotifyTokens.textSubdued,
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
                            );
                          },
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(_added),
                  child: Text(_added.isEmpty ? '关闭' : '完成（${_added.length}）'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
