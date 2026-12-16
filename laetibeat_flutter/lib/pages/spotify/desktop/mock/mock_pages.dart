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
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment(0, .55),
          colors: <Color>[Color(0x9946465A), SpotifyTokens.backgroundBase],
        ),
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: SizedBox(
              height: 32,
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
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: <Widget>[
                if (_chip == 'All')
                  MockShortcutGrid(
                    items: shortcuts,
                    onOpen: widget.onOpen,
                    onPlay: widget.onPlay,
                  ),
                for (final shelf in visibleShelves)
                  MockShelfRow(
                    shelf: shelf,
                    onOpen: widget.onOpen,
                    onPlay: widget.onPlay,
                    onShowAll: () {},
                  ),
                const SizedBox(height: 24),
                Text('为你推荐', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 12),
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? SpotifyTokens.black : SpotifyTokens.textBase,
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
    final theme = Theme.of(context);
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
          final topSection = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('最佳结果', style: theme.textTheme.titleLarge),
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
              Text('歌曲', style: theme.textTheme.titleLarge),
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
          final showSongs = _filter != 2 && _filter != 3;
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text('搜索结果', style: theme.textTheme.headlineMedium),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      child: Row(
                        children: <Widget>[
                          for (var index = 0; index < 4; index++) ...<Widget>[
                            if (index > 0) const SizedBox(width: 8),
                            _MockChip(
                              label: const <String>[
                                '全部',
                                '单曲',
                                '歌单',
                                '艺术家',
                              ][index],
                              selected: _filter == index,
                              onTap: () => setState(() => _filter = index),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (_filter != 1)
                if (stackTop)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      topSection,
                      if (showSongs) ...<Widget>[
                        const SizedBox(height: 24),
                        songsSection,
                      ],
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 2, child: topSection),
                      if (showSongs) ...<Widget>[
                        const SizedBox(width: 24),
                        Expanded(flex: 3, child: songsSection),
                      ],
                    ],
                  ),
              const SizedBox(height: 24),
              Text('歌单', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              SizedBox(
                height: 260,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: collections.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (BuildContext context, int index) {
                    final item = collections[index];
                    return SizedBox(
                      width: 180,
                      child: MockCardTile(
                        collection: item,
                        onTap: () => widget.onOpen(item),
                        onPlay: () => widget.onPlay(item),
                      ),
                    );
                  },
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
            ? SpotifyTokens.backgroundElevatedHighlight
            : SpotifyTokens.backgroundHighlight,
        borderRadius: SpotifyTokens.radiusLarger2All,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Stack(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    MockArtwork(
                      color: item.color,
                      icon: item.icon,
                      size: 92,
                      radius: SpotifyTokens.radiusBaseAll,
                      circular: item.kind == MockKind.artist,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: SpotifyTokens.tintedBase,
                            borderRadius: BorderRadius.circular(500),
                          ),
                          child: Text(
                            item.kind == MockKind.artist ? '艺术家' : '歌单',
                            style: const TextStyle(
                              color: SpotifyTokens.textBase,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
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
                  ],
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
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
      ),
    );
  }
}

class _BrowseView extends StatelessWidget {
  const _BrowseView({required this.onOpen});

  final ValueChanged<MockCollection> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      children: <Widget>[
        Text('浏览全部', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 1100
                ? 5
                : width >= 860
                ? 4
                : width >= 620
                ? 3
                : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.55,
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
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.4,
                            ),
                          ),
                        ),
                        Positioned(
                          right: -12,
                          bottom: -12,
                          child: Transform.rotate(
                            angle: .35,
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: .16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.music_note,
                                color: Colors.white54,
                                size: 28,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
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
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final width = constraints.maxWidth;
        final artSize = (128 + (width - 600) / 424 * 104).clamp(128.0, 232.0);
        final titleSize = (width * .08).clamp(32.0, 96.0);
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: const Alignment(0, .55),
              colors: <Color>[
                collection.color.withValues(alpha: .85),
                SpotifyTokens.backgroundBase,
              ],
            ),
          ),
          child: CustomScrollView(
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 64, bottom: 24),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        MockArtwork(
                          color: collection.color,
                          icon: collection.icon,
                          size: artSize,
                          radius: SpotifyTokens.radiusBaseAll,
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(switch (collection.kind) {
                                MockKind.album => '专辑',
                                MockKind.artist => '艺术家',
                                _ => '播放列表',
                              }, style: theme.textTheme.bodyMedium),
                              const SizedBox(height: 8),
                              Text(
                                collection.title,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: SpotifyTokens.textBase,
                                  fontSize: titleSize,
                                  height: 1.05,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -titleSize * .055,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${collection.subtitle} • ${collection.tracks.length} 首歌曲',
                                style: theme.textTheme.bodyMedium?.copyWith(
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
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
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
                        onPressed: () {},
                      ),
                      IconButton(
                        tooltip: '更多',
                        icon: const Icon(Icons.more_horiz, size: 28),
                        color: SpotifyTokens.textSubdued,
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _MockTrackHeaderDelegate(),
              ),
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
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: Text(
                    '${collection.tracks.length} 首歌曲',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MockTrackHeaderDelegate extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => 36;

  @override
  double get maxExtent => 36;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return const ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24),
        child: MockTrackHeader(),
      ),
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
    final theme = Theme.of(context);
    final albums = mockShelves
        .firstWhere((shelf) => shelf.title == '热门专辑')
        .items;
    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        SizedBox(
          height: 340,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              MockArtwork(
                color: collection.color,
                icon: Icons.person,
                size: 340,
                radius: BorderRadius.zero,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Colors.transparent, Color(0xCC121212)],
                    stops: <double>[.35, 1],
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
                    const SizedBox(height: 8),
                    Text(
                      collection.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 72,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Row(
            children: <Widget>[
              MockGreenPlay(size: 56, onPressed: () => onPlay(collection)),
              const SizedBox(width: 24),
              OutlinedButton(
                onPressed: () {},
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: SpotifyTokens.textSubdued),
                  foregroundColor: SpotifyTokens.textBase,
                  shape: const StadiumBorder(),
                ),
                child: const Text('关注'),
              ),
              const SizedBox(width: 16),
              IconButton(
                tooltip: '更多',
                icon: const Icon(Icons.more_horiz, size: 28),
                color: SpotifyTokens.textSubdued,
                onPressed: () {},
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
          child: Text('热门歌曲', style: theme.textTheme.headlineMedium),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: MockTrackTable(
            tracks: collection.tracks,
            currentId: currentTrackId,
            showHeader: false,
            onPlay: (_) => onPlay(collection),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: MockShelfRow(
            shelf: MockShelf(title: '专辑', items: albums, showAll: false),
            onOpen: (_) {},
            onPlay: onPlay,
          ),
        ),
        const SizedBox(height: 32),
      ],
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
          padding: EdgeInsets.fromLTRB(horizontal, 24, horizontal, 64),
          children: <Widget>[
            Text('设置', style: theme.textTheme.headlineMedium),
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
    final theme = Theme.of(context);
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
                  Text(title, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

class _MockSwitch extends StatelessWidget {
  const _MockSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 42,
        height: 24,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: value ? SpotifyTokens.green : SpotifyTokens.essentialSubdued,
          borderRadius: BorderRadius.circular(24),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 150),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              color: SpotifyTokens.textBase,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
