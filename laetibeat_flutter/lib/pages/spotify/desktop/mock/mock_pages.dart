import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/skin/app_skin.dart';
import '../../../../app/skin/app_skin_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_shortcuts_dialog.dart';
import 'mock_data.dart';
import 'mock_widgets.dart';

class MockHomePage extends StatefulWidget {
  const MockHomePage({
    super.key,
    required this.onOpen,
    required this.onPlay,
    required this.currentTrackId,
  });

  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;
  final String currentTrackId;

  @override
  State<MockHomePage> createState() => _MockHomePageState();
}

class _MockHomePageState extends State<MockHomePage> {
  String _chip = 'All';
  bool _scrolled = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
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
    final shortcuts = mockCollections.take(8).toList(growable: false);
    final shelves = _chip == 'All'
        ? mockShelves
        : mockShelves
              .where((shelf) => shelf.title.contains(_chip) || _chip == 'All')
              .toList(growable: false);
    final visibleShelves = shelves.isEmpty ? mockShelves : shelves;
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
                    itemCount: mockHomeChips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final chip = mockHomeChips[index];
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
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    SpotifyTokens.pageHorizontalPadding,
                    SpotifyTokens.panelGap,
                    SpotifyTokens.pageHorizontalPadding,
                    SpotifyTokens.pagePaddingBottom,
                  ),
                  children: <Widget>[
                    if (_chip == 'All')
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
                        onShowAll: () {},
                      ),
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
                    MockTrackTable(
                      tracks: mockTracks,
                      currentId: widget.currentTrackId,
                      onPlay: (index) => widget.onPlay(
                        MockCollection(
                          id: 'home-tracks',
                          title: '为你推荐',
                          subtitle: '',
                          kind: MockKind.playlist,
                          color: SpotifyTokens.backgroundHighlight,
                          icon: Icons.music_note,
                          tracks: mockTracks,
                        ),
                      ),
                    ),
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

class MockSearchPage extends StatefulWidget {
  const MockSearchPage({
    super.key,
    required this.query,
    required this.onOpen,
    required this.onPlay,
    required this.currentTrackId,
  });

  final String query;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;
  final String currentTrackId;

  @override
  State<MockSearchPage> createState() => _MockSearchPageState();
}

class _MockSearchPageState extends State<MockSearchPage> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.query.trim().isEmpty) {
      return _BrowseView(onOpen: widget.onOpen);
    }
    final query = widget.query.toLowerCase();
    final matches = mockCollections
        .where(
          (item) =>
              item.title.toLowerCase().contains(query) ||
              item.subtitle.toLowerCase().contains(query) ||
              item.kind.name.contains(query),
        )
        .toList(growable: false);
    final collections = matches.isEmpty
        ? mockCollections.take(8).toList(growable: false)
        : matches;
    final tracks = mockTracks
        .where(
          (track) =>
              track.title.toLowerCase().contains(query) ||
              track.artist.toLowerCase().contains(query),
        )
        .toList(growable: false);
    final resultTracks = tracks.isEmpty ? mockTracks.take(6).toList() : tracks;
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
              _MockTopResult(
                item: collections.first,
                onTap: () => widget.onOpen(collections.first),
                onPlay: () => widget.onPlay(collections.first),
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
                currentId: widget.currentTrackId,
                showHeader: false,
                showAlbum: false,
                onPlay: (index) {},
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
                          selected: _filter == index,
                          onTap: () => setState(() => _filter = index),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                  children: <Widget>[
                    if (_filter == 0) ...<Widget>[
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
                        onOpen: widget.onOpen,
                        onPlay: widget.onPlay,
                      ),
                    ] else if (_filter == 1)
                      MockTrackTable(
                        tracks: resultTracks,
                        currentId: widget.currentTrackId,
                        showAlbum: true,
                        onPlay: (index) {},
                      )
                    else
                      _MockCardGrid(
                        items: _filter == 2
                            ? collections
                            : collections
                                  .where((c) => c.kind == MockKind.artist)
                                  .toList(growable: false),
                        onOpen: widget.onOpen,
                        onPlay: widget.onPlay,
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
                    child: IconButton(
                      tooltip: '更多',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 32,
                        height: 32,
                      ),
                      icon: const Icon(Icons.more_horiz, size: 24),
                      color: SpotifyTokens.textSubdued,
                      onPressed: () {},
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
  const _BrowseView({required this.onOpen});

  final ValueChanged<MockCollection> onOpen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // .tile-grid: repeat(auto-fill, minmax(180px, 1fr)), gap 16.
        final width = constraints.maxWidth - 48;
        final columns = ((width + 16) / 196).floor().clamp(1, 8);
        final tileWidth = (width - 16 * (columns - 1)) / columns;
        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: <Widget>[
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
                    onTap: () => onOpen(
                      MockCollection(
                        id: 'genre-$index',
                        title: genre,
                        subtitle: '分类',
                        kind: MockKind.playlist,
                        color: color,
                        icon: Icons.music_note,
                        tracks: mockTracks.take(6).toList(growable: false),
                      ),
                    ),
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

class MockCollectionPage extends StatelessWidget {
  const MockCollectionPage({
    super.key,
    required this.collection,
    required this.currentTrackId,
    required this.onPlay,
  });

  final MockCollection collection;
  final String currentTrackId;
  final ValueChanged<MockCollection> onPlay;

  @override
  Widget build(BuildContext context) {
    if (collection.kind == MockKind.artist) {
      return _MockArtistPage(
        collection: collection,
        currentTrackId: currentTrackId,
        onPlay: onPlay,
      );
    }
    final meta = '${collection.subtitle} • ${collection.tracks.length} 首歌曲';
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: CustomScrollView(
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
                      IconButton(
                        tooltip: '喜欢',
                        icon: const Icon(Icons.favorite_border, size: 28),
                        color: SpotifyTokens.textSubdued,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        onPressed: () {},
                      ),
                      const SizedBox(width: 24),
                      IconButton(
                        tooltip: '更多',
                        icon: const Icon(Icons.more_horiz, size: 28),
                        color: SpotifyTokens.textSubdued,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SliverPersistentHeader(
            pinned: true,
            delegate: _MockTrackHeaderDelegate(),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverList.builder(
              itemCount: collection.tracks.length,
              itemBuilder: (BuildContext context, int index) {
                final track = collection.tracks[index];
                return MockTrackRow(
                  index: index,
                  track: track,
                  current: track.id == currentTrackId,
                  showAlbum: true,
                  onTap: () => onPlay(collection),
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

class _MockArtistPage extends StatelessWidget {
  const _MockArtistPage({
    required this.collection,
    required this.currentTrackId,
    required this.onPlay,
  });

  final MockCollection collection;
  final String currentTrackId;
  final ValueChanged<MockCollection> onPlay;

  @override
  Widget build(BuildContext context) {
    final albums = mockShelves
        .firstWhere((shelf) => shelf.title == '热门专辑')
        .items;
    final heroHeight = (MediaQuery.sizeOf(context).height * .4).clamp(
      280.0,
      double.infinity,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final titleSize = (constraints.maxWidth * .08).clamp(32.0, 96.0);
        return ListView(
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
                    size: heroHeight,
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
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0x80FFFFFF)),
                      foregroundColor: SpotifyTokens.textBase,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: const StadiumBorder(),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('关注'),
                  ),
                  const SizedBox(width: 24),
                  IconButton(
                    tooltip: '更多',
                    icon: const Icon(Icons.more_horiz, size: 28),
                    color: SpotifyTokens.textSubdued,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: () {},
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
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: MockShelfRow(
                shelf: MockShelf(title: '专辑', items: albums, showAll: false),
                onOpen: (_) {},
                onPlay: onPlay,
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
  const MockSettingsPage({super.key});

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
                ),
                _SettingsRow(
                  title: '语言',
                  subtitle: '简体中文',
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: SpotifyTokens.textSubdued,
                  ),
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
                ),
              ],
            ),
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
