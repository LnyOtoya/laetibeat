import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../features/online/online_provider.dart';
import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';
import 'mock_data.dart';
import 'mock_real_adapter.dart';
import 'mock_widgets.dart';

class SpotifyUserPage extends ConsumerWidget {
  const SpotifyUserPage({
    super.key,
    required this.onOpen,
    required this.onPlay,
  });

  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(onlineUserProfileProvider);
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: profileAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: SpotifyTokens.green),
        ),
        error: (Object error, StackTrace? stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  '用户信息加载失败',
                  style: TextStyle(
                    color: SpotifyTokens.textBase,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => ref.invalidate(onlineUserProfileProvider),
                  style: TextButton.styleFrom(
                    foregroundColor: SpotifyTokens.textBase,
                  ),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        ),
        data: (OnlineUserProfile profile) {
          final liked = ref.watch(onlineLikedPlaylistProvider).value;
          final created =
              ref
                  .watch(
                    onlineCreatedPlaylistsPageProvider((page: 1, limit: 30)),
                  )
                  .value ??
              const <rust_online.UiOnlinePlaylist>[];
          final collected =
              ref
                  .watch(
                    onlineCollectedPlaylistsPageProvider((page: 1, limit: 30)),
                  )
                  .value ??
              const <rust_online.UiOnlinePlaylist>[];
          final albums =
              ref
                  .watch(
                    onlineCollectedAlbumsPageProvider((page: 1, limit: 25)),
                  )
                  .value ??
              const <rust_online.UiOnlineAlbum>[];

          final likedItems = <MockCollection>[
            if (liked != null)
              realPlaylistCollection(
                liked,
                title: '我喜欢的音乐',
                icon: Icons.favorite,
              )
            else
              const MockCollection(
                id: 'liked',
                title: '我喜欢的音乐',
                subtitle: '播放列表',
                kind: MockKind.playlist,
                color: Color(0xFF533B6B),
                icon: Icons.favorite,
                tracks: <MockTrack>[],
                onlineSource: 'netease',
              ),
          ];
          return ListView(
            key: PageStorageKey<String>('spotify-user-${profile.uid}'),
            padding: const EdgeInsets.only(bottom: 48),
            children: <Widget>[
              _UserHero(profile: profile),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: _UserMeta(profile: profile),
              ),
              _UserCollectionSection(
                title: '用户喜欢的音乐',
                items: likedItems,
                emptyText: '暂无喜欢的音乐',
                onOpen: onOpen,
                onPlay: onPlay,
              ),
              _UserCollectionSection(
                title: '创建的歌单',
                items: created
                    .map(
                      (playlist) =>
                          realPlaylistCollection(playlist, ownedByViewer: true),
                    )
                    .toList(growable: false),
                emptyText: '暂无创建的歌单',
                onOpen: onOpen,
                onPlay: onPlay,
              ),
              _UserCollectionSection(
                title: '收藏的歌单',
                items: collected
                    .map(realPlaylistCollection)
                    .toList(growable: false),
                emptyText: '暂无收藏的歌单',
                onOpen: onOpen,
                onPlay: onPlay,
              ),
              _UserCollectionSection(
                title: '收藏的专辑',
                items: albums.map(realAlbumCollection).toList(growable: false),
                emptyText: '暂无收藏的专辑',
                onOpen: onOpen,
                onPlay: onPlay,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _UserHero extends StatelessWidget {
  const _UserHero({required this.profile});

  final OnlineUserProfile profile;

  String get _roleLabel {
    final active = profile.activeMemberships;
    if (active.isNotEmpty) {
      final label = active.first.label.trim();
      if (label.isNotEmpty) return label;
    }
    if (profile.vipType > 0) return 'VIP 用户';
    return '普通用户';
  }

  @override
  Widget build(BuildContext context) {
    final heroHeight = (MediaQuery.sizeOf(context).height * .4).clamp(
      280.0,
      double.infinity,
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final titleSize = (constraints.maxWidth * .08).clamp(32.0, 96.0);
        return SizedBox(
          height: heroHeight,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              MockArtwork(
                color: mockColorForId(profile.uid.toString()),
                icon: Icons.person,
                size: constraints.maxWidth,
                coverUrl: profile.avatarUrl.trim().isEmpty
                    ? null
                    : profile.avatarUrl,
                radius: BorderRadius.zero,
              ),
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
                    Text(
                      _roleLabel,
                      style: const TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      profile.nickname.trim().isEmpty
                          ? '网易云用户'
                          : profile.nickname,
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
                    if (profile.signature.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        profile.signature.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xCCFFFFFF),
                          fontSize: 14,
                          height: 1.4,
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
    );
  }
}

class _UserMeta extends StatelessWidget {
  const _UserMeta({required this.profile});

  final OnlineUserProfile profile;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: <Widget>[
        _MetaChip(label: 'Lv.${profile.level}'),
        _MetaChip(label: '${profile.follows} 关注'),
        _MetaChip(label: '${profile.followeds} 粉丝'),
        if (profile.listenSongs > 0)
          _MetaChip(label: '听过 ${profile.listenSongs} 首歌'),
      ],
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: SpotifyTokens.tintedBase,
        borderRadius: BorderRadius.circular(500),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: SpotifyTokens.textSubdued,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _UserCollectionSection extends StatelessWidget {
  const _UserCollectionSection({
    required this.title,
    required this.items,
    required this.emptyText,
    required this.onOpen,
    required this.onPlay,
  });

  final String title;
  final List<MockCollection> items;
  final String emptyText;
  final ValueChanged<MockCollection> onOpen;
  final ValueChanged<MockCollection> onPlay;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -.24,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              emptyText,
              style: const TextStyle(
                color: SpotifyTokens.textSubdued,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: MockShelfRow(
        shelf: MockShelf(title: title, items: items, showAll: false),
        onOpen: onOpen,
        onPlay: onPlay,
      ),
    );
  }
}
