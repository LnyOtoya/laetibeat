import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../features/online/online_provider.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import '../widgets/spotify_media.dart';
import 'spotify_collection_page.dart';

const List<(String, String)> _newReleaseAreas = <(String, String)>[
  ('ALL', '全部'),
  ('ZH', '华语'),
  ('EA', '欧美'),
  ('KR', '韩国'),
  ('JP', '日本'),
];

class SpotifyNewReleasesPage extends ConsumerStatefulWidget {
  const SpotifyNewReleasesPage({super.key});

  @override
  ConsumerState<SpotifyNewReleasesPage> createState() =>
      _SpotifyNewReleasesPageState();
}

class _SpotifyNewReleasesPageState
    extends ConsumerState<SpotifyNewReleasesPage> {
  static const int _pageSize = 30;

  String _area = 'ALL';
  final List<rust_online.UiOnlineAlbum> _albums = <rust_online.UiOnlineAlbum>[];
  int _nextOffset = 0;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (!reset && _loadingMore) return;
    final area = _area;
    final offset = reset ? 0 : _nextOffset;
    setState(() {
      if (reset) {
        _albums.clear();
        _nextOffset = 0;
        _total = 0;
        _loading = true;
        _loadingMore = false;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    try {
      final page = await ref.read(
        onlineAlbumNewProvider((
          area: area,
          limit: _pageSize,
          offset: offset,
        )).future,
      );
      if (!mounted || area != _area) return;
      setState(() {
        if (reset) {
          _albums
            ..clear()
            ..addAll(page.albums);
        } else {
          _albums.addAll(page.albums);
        }
        _nextOffset = offset + page.albums.length;
        _total = page.albums.isEmpty ? _albums.length : page.total;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || area != _area) return;
      setState(() {
        _error = error;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMore = _albums.length < _total;
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        children: <Widget>[
          Text(
            '全部新碟',
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final (value, label) in _newReleaseAreas)
                _AreaChip(
                  label: label,
                  selected: _area == value,
                  onTap: () {
                    if (_area == value) return;
                    setState(() => _area = value);
                    _load(reset: true);
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: CircularProgressIndicator(color: SpotifyTokens.green),
              ),
            )
          else if (_albums.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Column(
                  children: <Widget>[
                    Text(
                      _error == null ? '暂无新碟' : '加载失败：$_error',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: SpotifyTokens.textSubdued,
                        fontSize: 14,
                      ),
                    ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => _load(reset: true),
                        style: TextButton.styleFrom(
                          foregroundColor: SpotifyTokens.textBase,
                        ),
                        child: const Text('重试'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else ...<Widget>[
            Text(
              '共 $_total 张专辑',
              style: const TextStyle(
                color: SpotifyTokens.textSubdued,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final width = constraints.maxWidth;
                final columns = width >= 1200
                    ? 6
                    : width >= 900
                    ? 5
                    : width >= 700
                    ? 4
                    : width >= 500
                    ? 3
                    : 2;
                const gap = 12.0;
                final cardWidth = (width - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: <Widget>[
                    for (final album in _albums)
                      SizedBox(
                        width: cardWidth,
                        height: cardWidth + 78,
                        child: SpotifyMediaCard(
                          item: SpotifyShelfItem(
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
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '加载更多失败：$_error',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: SpotifyTokens.textSubdued,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            if (_loadingMore)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(color: SpotifyTokens.green),
                ),
              )
            else if (hasMore || _error != null)
              Center(
                child: TextButton(
                  onPressed: () => _load(reset: false),
                  style: TextButton.styleFrom(
                    foregroundColor: SpotifyTokens.textBase,
                  ),
                  child: Text(_error == null ? '加载更多' : '重试'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AreaChip extends StatelessWidget {
  const _AreaChip({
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
        child: Container(
          height: SpotifyTokens.chipHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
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
    );
  }
}
