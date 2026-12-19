import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_mode.dart';
import '../../../../skins/expressive/design/design.dart';
import '../../../../shared/layout/app_bottom_inset.dart';
import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../features/player/player_provider.dart';
import '../../../../features/library/favorites_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../features/online/online_settings.dart';
import '../library/online/online_detail_pages.dart';
import '../library/online/online_widgets.dart';
import '../mobile_navigation.dart';
import '../routes.dart';
import '../settings/online/mobile_online_login_page.dart';
import 'online_daily_page.dart';
import '../../../../features/online/online_image.dart';

/// 在线模式首页：今日推荐、推荐歌单、私人 FM、雷达歌单、
/// 为你推荐、个性化推荐、排行榜。
class OnlineHomeContent extends ConsumerStatefulWidget {
  const OnlineHomeContent({super.key});

  @override
  ConsumerState<OnlineHomeContent> createState() => _OnlineHomeContentState();
}

class _OnlineHomeContentState extends ConsumerState<OnlineHomeContent> {
  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(appModeProvider);
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    if (!mode.usesOnlineHost) return const SizedBox.shrink();

    final source = mode.hostId ?? 'netease';
    final statuses = ref.watch(onlinePlatformStatusesProvider);

    return statuses.when(
      loading: () => const Center(
        child: M3ELoadingIndicator(
          variant: M3ELoadingIndicatorVariant.contained,
        ),
      ),
      error: (Object error, StackTrace? stack) => _Unavailable(
        bottomInset: bottomInset,
        message: '无法获取登录状态：$error',
        onRetry: () => ref.invalidate(onlinePlatformStatusesProvider),
      ),
      data: (List<rust_online.UiOnlinePlatformStatus> list) {
        if (!onlineHasCookie(list, source)) {
          return _LoginRequired(bottomInset: bottomInset, source: source);
        }

        final nickname = source == 'qq'
            ? null
            : ref
                  .watch(
                    onlineUserPlaylistsProvider((
                      source: source,
                      page: 1,
                      limit: 10,
                    )),
                  )
                  .value
                  ?.firstOrNull
                  ?.creator;
        final feed = ref.watch(onlineHomeFeedProvider((source: source)));

        return feed.when(
          loading: () => const Center(
            child: M3ELoadingIndicator(
              variant: M3ELoadingIndicatorVariant.contained,
            ),
          ),
          error: (Object error, StackTrace? stack) {
            // Cookie 过期时 host 会返回 401；直接回到登录提示，不展示错误页。
            if (error.toString().contains('需要登录在线音源') ||
                error.toString().contains('HTTP 401')) {
              return _LoginRequired(bottomInset: bottomInset, source: source);
            }
            return _Unavailable(
              bottomInset: bottomInset,
              message: '首页加载失败：$error',
              onRetry: () => _refresh(),
            );
          },
          data: (rust_online.UiOnlineHomeFeed value) {
            final sections = _visibleSections(value.blocks);
            final isQq = source == 'qq';
            final dailyBlock = isQq
                ? sections
                      .where(
                        (block) =>
                            block.items.any((item) => item.kind == 'daily'),
                      )
                      .firstOrNull
                : null;
            final millionBlock = isQq
                ? sections
                      .where((block) => block.title.contains('百万收藏'))
                      .firstOrNull
                : null;
            final roamBlock = isQq
                ? sections
                      .where((block) => block.title.contains('歌手漫游'))
                      .firstOrNull
                : null;
            final curatedBlockCodes = <String?>{
              millionBlock?.code,
              roamBlock?.code,
            };
            final qqFeedBlocks = isQq
                ? sections
                      .where(
                        (block) =>
                            block.code != dailyBlock?.code &&
                            !curatedBlockCodes.contains(block.code),
                      )
                      .toList(growable: false)
                : const <rust_online.UiOnlineHomeBlock>[];
            final qqSongShelfBlocks = qqFeedBlocks
                .where(_isSongShelfBlock)
                .toList(growable: false);
            final qqNewSongBlocks = qqFeedBlocks
                .where(_isNewSongRecommendBlock)
                .toList(growable: false);
            final qqExclusiveBlocks = qqFeedBlocks
                .where(_isExclusiveStreamBlock)
                .toList(growable: false);
            final qqOtherBlocks = qqFeedBlocks
                .where(
                  (block) =>
                      !_isSongShelfBlock(block) &&
                      !_isNewSongRecommendBlock(block) &&
                      !_isExclusiveStreamBlock(block),
                )
                .toList(growable: false);
            final playlistBlocks = sections
                .where(_isRecommendedPlaylistBlock)
                .toList(growable: false);
            final recommendedPlaylistBlock = playlistBlocks.isEmpty
                ? null
                : playlistBlocks.reduce(
                    (a, b) => a.items.length >= b.items.length ? a : b,
                  );
            return m3e_core.M3EPullToRefreshIndicator(
              onRefresh: _refreshFeed,
              onError: (Object error, StackTrace stack) {
                _showMessage('刷新失败：$error');
              },
              style: m3e_core.M3EPullToRefreshStyle(
                containerColor: M3ETheme.of(
                  context,
                ).colorScheme.surfaceContainerHigh,
                indicatorColor: M3ETheme.of(context).colorScheme.primary,
              ),
              child: ListView(
                controller: ref.watch(mobileHomeScrollControllerProvider),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  top: AppSpacing.xl,
                  bottom: AppSpacing.xxl + bottomInset,
                ),
                children: <Widget>[
                  if (isQq) ...<Widget>[
                    const _DailyRecommendationGrid(),
                    for (final block in qqSongShelfBlocks.take(1)) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      _QqSongShelfSection(block: block),
                    ],
                    for (final block in qqNewSongBlocks) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      _QqNewSongRowSection(
                        block: block,
                        onOpenAll: () =>
                            _openHomeCard(context, block.items.first),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    _QqCuratedRecommendationSection(
                      millionPlaylistId:
                          millionBlock?.items.firstOrNull?.id ?? '211111',
                      roamPlaylistId:
                          roamBlock?.items.firstOrNull?.id ?? '211192',
                    ),
                    for (final block in qqSongShelfBlocks.skip(1)) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      _QqSongShelfSection(block: block),
                    ],
                    for (final block in qqExclusiveBlocks) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      _RecommendedPlaylistSection(
                        block: block,
                        subtitle: null,
                        showAction: block.items.length > 1,
                        onOpen: () => _openBlock(
                          context,
                          title: block.title,
                          block: block,
                        ),
                      ),
                    ],
                    for (final block in qqOtherBlocks) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      _RecommendedPlaylistSection(
                        block: block,
                        subtitle: null,
                        showAction: block.items.length > 1,
                        onOpen: () => _openBlock(
                          context,
                          title: block.title,
                          block: block,
                        ),
                      ),
                    ],
                  ] else ...<Widget>[
                    const _DailyRecommendationGrid(),
                    if (recommendedPlaylistBlock != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      _RecommendedPlaylistSection(
                        block: recommendedPlaylistBlock,
                        onOpen: () => _openBlock(
                          context,
                          title: recommendedPlaylistBlock.title,
                          block: recommendedPlaylistBlock,
                        ),
                      ),
                    ],
                  ],
                  if (!isQq) ...<Widget>[
                    const SizedBox(height: AppSpacing.xl),
                    source == 'netease' && _usePrivateFmRadio
                        ? const _PrivateFmRadioSection()
                        : const _PrivateFmSection(),
                    const SizedBox(height: AppSpacing.xl),
                    _RadarHomeSection(nickname: nickname, onOpen: _openRadar),
                    const SizedBox(height: AppSpacing.xl),
                    const _SeedRecommendationSection(),
                    const SizedBox(height: AppSpacing.xl),
                    _PersonalizedRecommendSection(source: source),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  _TopListsSection(source: source),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// 1.0.1 发现页明确跳过的 block；这些入口已由其他页面承接。
  static const Set<String> _hiddenBlockCodes = <String>{
    'HOMEPAGE_BANNER',
    'HOMEPAGE_BLOCK_OLD_DRAGON_BALL',
    'HOMEPAGE_PODCAST24',
    'HOMEPAGE_BLOCK_STYLE_RCMD',
    'HOMEPAGE_BLOCK_MGC_PLAYLIST',
    'HOMEPAGE_MUSIC_PODCAST_RCMD_BLOCK',
    'HOMPAGE_BLOCK_VIP_RCMD',
    'HOMEPAGE_BLOCK_OFFICIAL_PLAYLIST',
    'HOMEPAGE_BLOCK_YUNCUN_PRODUCED',
    'HOMEPAGE_BLOCK_VIDEO_PLAYLIST',
    'HOMEPAGE_BLOCK_NEW_HOT_COMMENT',
    'HOMEPAGE_BLOCK_NEW_ALBUM_NEW_SONG',
    'HOMEPAGE_BLOCK_HOT_TOPIC',
  };

  List<rust_online.UiOnlineHomeBlock> _visibleSections(
    List<rust_online.UiOnlineHomeBlock> blocks,
  ) {
    return blocks
        .where(
          (block) =>
              !_hiddenBlockCodes.contains(block.code) &&
              block.title.trim().isNotEmpty &&
              block.items.isNotEmpty &&
              block.code != 'HOMEPAGE_BLOCK_TAILORED_SONG' &&
              !block.title.contains('根据你喜爱的歌曲推荐'),
        )
        .toList(growable: false);
  }

  static bool _isRecommendedPlaylistBlock(rust_online.UiOnlineHomeBlock block) {
    return block.code == 'HOMEPAGE_BLOCK_PLAYLIST_RCMD' ||
        block.title.contains('推荐歌单') ||
        (block.code.startsWith('qq_home_') &&
            block.items.any((item) => item.kind != 'song'));
  }

  Future<void> _refresh() async {
    await ref.read(onlineActionsProvider).clearCache();
    ref.invalidate(onlineHomeFeedProvider);
    ref.invalidate(onlineRadarPlaylistsProvider);
    ref.invalidate(onlinePersonalFmPreviewProvider);
    ref.invalidate(_privateFmModeSongsProvider);
    ref.invalidate(onlineUserPlaylistsProvider);
    ref.invalidate(onlineDailySongsProvider);
    ref.invalidate(_seedRecommendationProvider);
  }

  Future<void> _refreshFeed() async {
    await ref.read(onlineActionsProvider).clearCache();
    ref.invalidate(onlineHomeFeedProvider);
    ref.invalidate(onlineRadarPlaylistsProvider);
    ref.invalidate(onlinePersonalFmPreviewProvider);
    ref.invalidate(_privateFmModeSongsProvider);
    ref.invalidate(onlineUserPlaylistsProvider);
    ref.invalidate(onlineDailySongsProvider);
    ref.invalidate(_seedRecommendationProvider);
    final source = ref.read(appModeProvider).hostId ?? 'netease';
    final refreshes = <Future<Object?>>[
      ref.read(onlineHomeFeedProvider((source: source)).future),
      ref.read(onlineRadarPlaylistsProvider.future),
      ref.read(onlinePersonalFmPreviewProvider.future),
      ref.read(
        onlineUserPlaylistsProvider((
          source: source,
          page: 1,
          limit: 10,
        )).future,
      ),
      ref.read(onlineDailySongsProvider.future),
    ];
    for (final future in refreshes) {
      try {
        await future;
      } catch (_) {
        // 错误由对应 provider 状态展示。
      }
    }
  }

  void _openRadar() {
    final playlists =
        ref.read(onlineRadarPlaylistsProvider).value ??
        const <rust_online.UiOnlinePlaylist>[];
    if (playlists.isEmpty) {
      _showMessage('雷达歌单暂时没有内容');
      return;
    }
    pushMobileRootPage(
      context,
      OnlineHomeBlockPage(
        title: '雷达歌单',
        items: <rust_online.UiOnlineHomeItem>[
          for (final playlist in playlists) _radarItemFromPlaylist(playlist),
        ],
      ),
      name: MobileRoutes.libraryPlaylists,
    );
  }

  void _openBlock(
    BuildContext context, {
    required String title,
    required rust_online.UiOnlineHomeBlock? block,
  }) {
    if (block == null || block.items.isEmpty) {
      _showMessage('$title 暂时没有内容');
      return;
    }
    pushMobileRootPage(
      context,
      OnlineHomeBlockPage(title: title, items: block.items),
      name: MobileRoutes.libraryPlaylists,
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    M3ESnackbar.show(context, message: message);
  }
}

const double _dailyGridGap = AppSpacing.md;

/// Temporary switch: render the new swipeable private FM radio while keeping
/// the previous private FM section available in code.
const bool _usePrivateFmRadio = true;

enum _SeedRecommendationMode {
  heart('心动模式'),
  similar('相似歌曲');

  const _SeedRecommendationMode(this.label);

  final String label;
}

class _SeedRecommendationPreview {
  const _SeedRecommendationPreview({required this.seed, required this.tracks});

  final rust.UiTrack seed;
  final List<rust.UiTrack> tracks;
}

/// 基于当前歌曲生成心动模式或相似歌曲。
final _seedRecommendationProvider =
    FutureProvider.family<_SeedRecommendationPreview, _SeedRecommendationMode>((
      ref,
      mode,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('当前模式 sidecar 未启动');
      }
      final token = await ref.watch(onlineTokenProvider.future);

      final source = ref.watch(appModeProvider).hostId ?? 'netease';
      final current = ref.read(playerProvider).current;
      rust.UiTrack? seed;
      if (current != null && current.source == source) {
        seed = current;
      } else {
        final daily = await ref.watch(onlineDailySongsProvider.future);
        seed = daily.firstOrNull;
      }
      if (seed == null) {
        throw StateError('需要先播放一首在线歌曲或登录后使用');
      }

      final List<rust.UiTrack> tracks;
      switch (mode) {
        case _SeedRecommendationMode.heart when source == 'netease':
          String? playlistId;
          try {
            final playlists = await ref.watch(
              onlineUserPlaylistsProvider((
                source: source,
                page: 1,
                limit: 10,
              )).future,
            );
            playlistId = playlists.firstOrNull?.id;
          } catch (_) {
            // 未登录或歌单不可用时，退回种子歌曲所属专辑。
          }
          playlistId ??= seed.albumId.isEmpty ? null : seed.albumId;
          tracks = await rust_online.onlineIntelligence(
            baseUrl: baseUrl,
            token: token,
            source: source,
            trackId: onlinePlatformId(seed),
            playlistId: playlistId,
            count: 10,
          );
        case _SeedRecommendationMode.heart:
        case _SeedRecommendationMode.similar:
          tracks = await rust_online.onlineSimilarSongs(
            baseUrl: baseUrl,
            token: token,
            source: source,
            trackId: onlinePlatformId(seed),
            limit: 30,
          );
      }
      return _SeedRecommendationPreview(seed: seed, tracks: tracks);
    });

enum _FmMode {
  defaultMode('DEFAULT', '默认'),
  familiar('FAMILIAR', '熟悉'),
  explore('EXPLORE', '探索'),
  scene('SCENE_RCMD', '场景');

  const _FmMode(this.id, this.label);

  final String id;
  final String label;
}

enum _FmScene {
  exercise('EXERCISE', '运动'),
  focus('FOCUS', '专注'),
  nightEmo('NIGHT_EMO', '伤感'),
  sleepHelp('SLEEP_HELP', '助眠'),
  relax('RELAX', '放松'),
  cheerful('CHEERFUL', '欢快'),
  lyrical('LYRICAL', '抒情'),
  cure('CURE', '治愈'),
  sweet('SWEET', '情歌'),
  rhythmBlues('RHYTHM_BLUES', 'R&B'),
  rainy('RAINY', '雨天'),
  games('GAMES', '游戏'),
  rap('RAP', '说唱'),
  kPop('K_POP', 'K-Pop'),
  originalMusical('ORIGINAL_MUSICIAL', '宝藏原创'),
  electronic('ELECTRONIC', '电音'),
  commute('COMMUTE', '出行'),
  takeShower('TAKE_SHOWER', '洗澡'),
  coffeeShop('COFFEE_SHOP', '咖啡馆'),
  rock('ROCK', '摇滚'),
  inspirational('INSPIRATIONAL', '励志'),
  chinese('CHINESE', '华语'),
  english('ENGLISH', '欧美'),
  yueyu('YUEYU', '粤语'),
  manyao('MANYAO', '慢摇DJ'),
  jingdian('JINGDIAN', '经典'),
  light('LIGHT', '轻音乐'),
  guofeng('GUOFENG', '国风'),
  folk('FOLK', '民谣'),
  acg('ACG', '二次元'),
  gudian('GUDIAN', '古典'),
  jazz('JAZZ', '爵士'),
  japanese('JAPANESE', '日语'),
  global('GLOBAL', '全球'),
  franch('FRANCH', '法语'),
  blue('BLUE', '蓝调'),
  dance('DANCE', '舞蹈'),
  latin('LATIN', '拉丁'),
  punk('PUNK', '放克'),
  country('COUNTRY', '乡村乐'),
  musical('MUSICAL', '音乐剧'),
  yingshi('YINGSHI', '影视');

  const _FmScene(this.id, this.label);

  final String id;
  final String label;
}

class _FmSceneGroup {
  const _FmSceneGroup(this.title, this.scenes);

  final String title;
  final List<_FmScene> scenes;
}

const List<_FmSceneGroup> _fmSceneGroups = <_FmSceneGroup>[
  _FmSceneGroup('情绪 / 生活', <_FmScene>[
    _FmScene.exercise,
    _FmScene.focus,
    _FmScene.nightEmo,
    _FmScene.sleepHelp,
    _FmScene.relax,
    _FmScene.cheerful,
    _FmScene.lyrical,
    _FmScene.cure,
    _FmScene.sweet,
    _FmScene.rainy,
    _FmScene.games,
    _FmScene.commute,
    _FmScene.takeShower,
    _FmScene.coffeeShop,
    _FmScene.inspirational,
  ]),
  _FmSceneGroup('曲风', <_FmScene>[
    _FmScene.rhythmBlues,
    _FmScene.rap,
    _FmScene.electronic,
    _FmScene.rock,
    _FmScene.manyao,
    _FmScene.jingdian,
    _FmScene.light,
    _FmScene.guofeng,
    _FmScene.folk,
    _FmScene.gudian,
    _FmScene.jazz,
    _FmScene.blue,
    _FmScene.dance,
    _FmScene.latin,
    _FmScene.punk,
    _FmScene.country,
  ]),
  _FmSceneGroup('语言 / 地区', <_FmScene>[
    _FmScene.kPop,
    _FmScene.chinese,
    _FmScene.english,
    _FmScene.yueyu,
    _FmScene.acg,
    _FmScene.japanese,
    _FmScene.global,
    _FmScene.franch,
  ]),
  _FmSceneGroup('其他', <_FmScene>[
    _FmScene.originalMusical,
    _FmScene.musical,
    _FmScene.yingshi,
  ]),
];

typedef _FmSelection = ({String mode, String? submode});

/// 私人 FM 按 mode / submode 拉取；limit 10 用于本地队列，卡片只展示当前一首。
final _privateFmModeSongsProvider =
    FutureProvider.family<List<rust.UiTrack>, _FmSelection>((
      ref,
      selection,
    ) async {
      final baseUrl = ref.watch(onlineBaseUrlProvider);
      if (baseUrl.isEmpty) {
        throw StateError('当前模式 sidecar 未启动');
      }
      final token = await ref.watch(onlineTokenProvider.future);
      final source = ref.watch(appModeProvider).hostId ?? 'netease';
      return rust_online.onlinePersonalFm(
        baseUrl: baseUrl,
        token: token,
        source: source,
        mode: selection.mode,
        submode: selection.submode,
        limit: 10,
      );
    });

/// 今日推荐：3×3 分页网格。
///
/// 第一页左上角固定为“随机播放”，其余格子展示每日推荐歌曲。
/// 每页 9 个格子；第一页 8 首歌，后续页 9 首。超过一页时在网格下方显示页码点。
class _DailyRecommendationGrid extends ConsumerStatefulWidget {
  const _DailyRecommendationGrid();

  @override
  ConsumerState<_DailyRecommendationGrid> createState() =>
      _DailyRecommendationGridState();
}

class _DailyRecommendationGridState
    extends ConsumerState<_DailyRecommendationGrid> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    final daily = ref.watch(onlineDailySongsProvider);
    final isQq = ref.watch(appModeProvider).hostId == 'qq';

    return daily.when(
      loading: () => _DailyGridSkeleton(gutter: gutter),
      error: (Object error, StackTrace? stack) => _DailyGridMessage(
        gutter: gutter,
        icon: M3EIcons.cloud_off,
        title: '今日推荐加载失败',
        message: '检查网络或登录状态后重试',
        onRetry: () => ref.invalidate(onlineDailySongsProvider),
      ),
      data: (List<rust.UiTrack> tracks) {
        if (tracks.isEmpty) {
          return _DailyGridMessage(
            gutter: gutter,
            icon: M3EIcons.music_off,
            title: '今天还没有推荐',
            message: '稍后再来看看',
            onRetry: () => ref.invalidate(onlineDailySongsProvider),
          );
        }

        final pageCount = _pageCount(tracks.length);
        final currentPage = _page.clamp(0, pageCount - 1);
        if (currentPage != _page) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_controller.hasClients) return;
            _controller.jumpToPage(currentPage);
            setState(() => _page = currentPage);
          });
        }

        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final pageWidth = math.max(0.0, constraints.maxWidth - gutter * 2);
            final cellWidth = math.max(
              0.0,
              (pageWidth - _dailyGridGap * 2) / 3,
            );
            final gridHeight = cellWidth * 3 + _dailyGridGap * 2;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                  child: AppSectionHeader(
                    title: '今日推荐',
                    subtitle: isQq ? '每日30首' : '您可能会喜欢的歌曲',
                    titleColorRole: AppColorRole.primary,
                    trailing: _SectionAction(
                      label: '全部',
                      onPressed: () => pushMobileRootPage(
                        context,
                        const OnlineDailyPage(),
                        name: MobileRoutes.onlineDaily,
                      ),
                    ),
                    padding: AppInsets.sectionHeader,
                  ),
                ),
                SizedBox(
                  height: gridHeight,
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: pageCount,
                    onPageChanged: (int page) => setState(() => _page = page),
                    itemBuilder: (BuildContext context, int page) {
                      final entries = _entriesForPage(page, tracks.length);
                      return Padding(
                        padding: EdgeInsets.symmetric(horizontal: gutter),
                        child: GridView.builder(
                          padding: EdgeInsets.zero,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: _dailyGridGap,
                                crossAxisSpacing: _dailyGridGap,
                                childAspectRatio: 1,
                              ),
                          itemCount: entries.length,
                          itemBuilder: (BuildContext context, int index) {
                            final entry = entries[index];
                            if (entry.isRandom) {
                              return _RandomPlayTile(
                                size: cellWidth,
                                onTap: () => ref
                                    .read(playerProvider.notifier)
                                    .playShuffled(tracks, source: '今日推荐'),
                              );
                            }
                            final trackIndex = entry.trackIndex;
                            if (trackIndex == null) {
                              return const SizedBox.shrink();
                            }
                            return _DailySongTile(
                              track: tracks[trackIndex],
                              size: cellWidth,
                              onTap: () => ref
                                  .read(playerProvider.notifier)
                                  .load(tracks, trackIndex, source: '今日推荐'),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
                if (pageCount > 1) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  _DailyPageIndicator(
                    pageCount: pageCount,
                    currentPage: currentPage,
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  static int _pageCount(int trackCount) {
    if (trackCount <= 0) return 0;
    if (trackCount <= 8) return 1;
    return 1 + ((trackCount - 8 + 8) ~/ 9);
  }

  static List<_DailyGridEntry> _entriesForPage(int page, int trackCount) {
    final entries = <_DailyGridEntry>[];
    if (page == 0) {
      entries.add(const _DailyGridEntry.random());
      for (var index = 0; index < 8 && index < trackCount; index++) {
        entries.add(_DailyGridEntry.song(index));
      }
    } else {
      final start = 8 + (page - 1) * 9;
      for (var offset = 0; offset < 9; offset++) {
        final index = start + offset;
        if (index >= trackCount) break;
        entries.add(_DailyGridEntry.song(index));
      }
    }
    while (entries.length < 9) {
      entries.add(const _DailyGridEntry.empty());
    }
    return entries;
  }
}

class _DailyGridEntry {
  const _DailyGridEntry.random() : isRandom = true, trackIndex = null;

  const _DailyGridEntry.song(this.trackIndex) : isRandom = false;

  const _DailyGridEntry.empty() : isRandom = false, trackIndex = null;

  final bool isRandom;
  final int? trackIndex;
}

class _RandomPlayTile extends StatelessWidget {
  const _RandomPlayTile({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      label: '随机播放今日推荐',
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: AppRadii.smAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              children: <Widget>[
                Center(
                  child: Icon(
                    M3EIcons.shuffle,
                    size: 32,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                Positioned(
                  left: AppSpacing.sm,
                  right: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                  child: Text(
                    '随机播放',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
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

class _DailySongTile extends StatelessWidget {
  const _DailySongTile({
    required this.track,
    required this.size,
    required this.onTap,
  });

  final rust.UiTrack track;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);

    return Semantics(
      button: true,
      label: '${track.title} · ${track.artist}',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadii.smAll,
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: ClipRRect(
              borderRadius: AppRadii.smAll,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  OnlineCover(url: track.coverId, size: size),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.72),
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.sm,
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.sm,
                        ),
                        child: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.typeScale.bodySmall.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            shadows: const <Shadow>[
                              Shadow(color: Colors.black54, blurRadius: 4),
                            ],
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
      ),
    );
  }
}

class _DailyPageIndicator extends StatelessWidget {
  const _DailyPageIndicator({
    required this.pageCount,
    required this.currentPage,
  });

  final int pageCount;
  final int currentPage;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Semantics(
      label: '第 ${currentPage + 1} 页，共 $pageCount 页',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          for (var index = 0; index < pageCount; index++)
            AnimatedContainer(
              duration: reduceMotion ? Duration.zero : AppMotion.fast,
              curve: AppMotion.standardCurve,
              width: index == currentPage ? 18 : 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: index == currentPage
                    ? scheme.primary
                    : scheme.onSurfaceVariant.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }
}

class _DailyGridSkeleton extends StatelessWidget {
  const _DailyGridSkeleton({required this.gutter});

  final double gutter;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final pageWidth = math.max(0.0, constraints.maxWidth - gutter * 2);
        final cellWidth = math.max(0.0, (pageWidth - _dailyGridGap * 2) / 3);
        final gridHeight = cellWidth * 3 + _dailyGridGap * 2;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: AppSectionHeader(
                title: '今日推荐',
                subtitle: '您可能会喜欢的歌曲',
                titleColorRole: AppColorRole.primary,
                padding: AppInsets.sectionHeader,
              ),
            ),
            SizedBox(
              height: gridHeight,
              child: GridView.builder(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: _dailyGridGap,
                  crossAxisSpacing: _dailyGridGap,
                  childAspectRatio: 1,
                ),
                itemCount: 9,
                itemBuilder: (BuildContext context, int index) {
                  return ClipRRect(
                    borderRadius: AppRadii.smAll,
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: ColoredBox(color: scheme.surfaceContainerHigh),
                        ),
                        Positioned(
                          left: AppSpacing.sm,
                          right: AppSpacing.sm,
                          bottom: AppSpacing.sm,
                          child: Container(
                            height: 10,
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DailyGridMessage extends StatelessWidget {
  const _DailyGridMessage({
    required this.gutter,
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  final double gutter;
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppSectionHeader(
            title: '今日推荐',
            subtitle: '您可能会喜欢的歌曲',
            titleColorRole: AppColorRole.primary,
            padding: AppInsets.sectionHeader,
          ),
          AppSurface(
            level: AppSurfaceLevel.container,
            borderRadius: AppRadii.xlAll,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  Icon(icon, color: scheme.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(title, style: theme.typeScale.titleSmall),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          message,
                          style: theme.typeScale.bodySmall.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onRetry != null) ...<Widget>[
                    const SizedBox(width: AppSpacing.sm),
                    M3EButton(
                      style: M3EButtonStyle.tonal,
                      size: M3EButtonSize.sm,
                      label: const Text('重试'),
                      onPressed: onRetry,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

rust_online.UiOnlineHomeItem _radarItemFromPlaylist(
  rust_online.UiOnlinePlaylist playlist,
) {
  return rust_online.UiOnlineHomeItem(
    kind: 'list',
    id: playlist.id,
    title: playlist.name,
    subtitle: playlist.creator ?? '',
    coverUrl: playlist.coverUrl,
    section: '',
    artists: playlist.creator ?? '',
    album: '',
    albumId: '',
    durationSeconds: BigInt.zero,
    playCount: playlist.playCount,
    trackCount: playlist.trackCount,
    action: '',
    source: playlist.source,
  );
}

rust.UiTrack _trackFromHomeItem(rust_online.UiOnlineHomeItem item) {
  final seconds = item.durationSeconds.toInt();
  final source = item.source.isEmpty ? 'netease' : item.source;
  return rust.UiTrack(
    id: '$source:${item.id}',
    title: item.title,
    artist: item.artists,
    album: item.album,
    albumArtist: item.artists,
    albumId: item.albumId,
    artistId: '',
    duration: '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
    durationSeconds: item.durationSeconds,
    path: '',
    source: source,
    sourceId: source,
    coverId: item.coverUrl,
    sourceExtraJson: jsonEncode(<String, String>{
      'platformId': item.id,
      'source': source,
    }),
  );
}

void _openHomeCard(BuildContext context, rust_online.UiOnlineHomeItem item) {
  if (item.id.isEmpty) return;
  switch (item.kind) {
    case 'daily':
      pushMobileRootPage(
        context,
        const OnlineDailyPage(),
        name: MobileRoutes.onlineDaily,
      );
    case 'list':
      pushMobileRootPage(
        context,
        OnlinePlaylistDetailPage(
          playlist: rust_online.UiOnlinePlaylist(
            source: item.source,
            id: item.id,
            name: item.title,
            coverUrl: item.coverUrl,
            trackCount: item.trackCount,
            playCount: item.playCount,
            creator: item.artists,
            description: item.subtitle,
            link: null,
          ),
        ),
        name: MobileRoutes.libraryPlaylists,
      );
    case 'album':
    case 'digitalAlbum':
      pushMobileRootPage(
        context,
        OnlineAlbumDetailPage(
          album: rust_online.UiOnlineAlbum(
            source: item.source,
            id: item.id,
            name: item.title,
            coverUrl: item.coverUrl,
            trackCount: item.trackCount,
            artist: item.artists,
          ),
        ),
        name: MobileRoutes.albumDetail,
      );
  }
}

class _PrivateFmRadioSection extends ConsumerStatefulWidget {
  const _PrivateFmRadioSection();

  @override
  ConsumerState<_PrivateFmRadioSection> createState() =>
      _PrivateFmRadioSectionState();
}

class _PrivateFmRadioSectionState
    extends ConsumerState<_PrivateFmRadioSection> {
  _FmMode _mode = _FmMode.defaultMode;
  _FmScene? _scene;
  int _previewIndex = 0;

  _FmSelection get _selection => (
    mode: _mode.id,
    submode: _mode == _FmMode.scene ? (_scene ?? _FmScene.exercise).id : null,
  );

  Future<void> _selectMode(_FmMode mode) async {
    if (mode == _FmMode.scene) {
      await _chooseScene();
      return;
    }
    if (mode == _mode) {
      await _refresh();
      return;
    }
    setState(() {
      _mode = mode;
      _previewIndex = 0;
    });
  }

  Future<void> _chooseScene() async {
    final selected = await showModalBottomSheet<_FmScene>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => _FmSceneSheet(selected: _scene),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _scene = selected;
      _mode = _FmMode.scene;
      _previewIndex = 0;
    });
  }

  Future<void> _refresh() async {
    await ref.read(onlineActionsProvider).clearCache();
    ref.invalidate(_privateFmModeSongsProvider(_selection));
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    final tracksAsync = ref.watch(_privateFmModeSongsProvider(_selection));
    final player = ref.watch(playerProvider);
    final notifier = ref.read(playerProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: const AppSectionHeader(
            title: '私人 FM',
            subtitle: '选择不同模式的电台',
            titleColorRole: AppColorRole.primary,
            padding: AppInsets.sectionHeader,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: AppSurface(
            level: AppSurfaceLevel.container,
            borderRadius: AppRadii.xlAll,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Align(
                  alignment: Alignment.centerLeft,
                  child: m3e_core.M3EToggleButtonGroup(
                    type: m3e_core.M3EButtonGroupType.connected,
                    shape: m3e_core.M3EButtonShape.square,
                    size: m3e_core.M3EButtonSize.sm,
                    style: m3e_core.M3EButtonStyle.tonal,
                    selectedIndex: _mode.index,
                    semanticLabel: '私人 FM 模式',
                    onSelectedIndexChanged: (int? index) {
                      _selectMode(
                        index == null ? _mode : _FmMode.values[index],
                      );
                    },
                    actions: <m3e_core.M3EToggleButtonGroupAction>[
                      for (final mode in _FmMode.values)
                        m3e_core.M3EToggleButtonGroupAction(
                          label: Text(mode.label),
                        ),
                    ],
                  ),
                ),
                if (_mode == _FmMode.scene) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '当前场景：${_scene?.label ?? '未选择'}',
                    style: theme.typeScale.labelMedium.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                tracksAsync.when(
                  loading: () => SizedBox(
                    height: 180,
                    child: Center(
                      child: M3ELoadingIndicator(
                        variant: M3ELoadingIndicatorVariant.contained,
                        color: scheme.primary,
                        containerColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  error: (_, _) => _PrivateFmRadioMessage(
                    icon: M3EIcons.cloud_off,
                    title: '暂时无法获取私人 FM',
                    message: '检查网络或登录状态后重试',
                    onRetry: _refresh,
                  ),
                  data: (List<rust.UiTrack> tracks) {
                    if (tracks.isEmpty) {
                      return _PrivateFmRadioMessage(
                        icon: M3EIcons.auto_awesome,
                        title: '还没有私人 FM 内容',
                        message: '播放一些歌曲后再试',
                        onRetry: _refresh,
                      );
                    }

                    final current = player.current;
                    final isCurrentFm =
                        current != null &&
                        player.source == '私人 FM' &&
                        tracks.any((track) => track.id == current.id);
                    final matchedIndex = isCurrentFm
                        ? tracks.indexWhere((track) => track.id == current.id)
                        : -1;
                    final displayIndex = isCurrentFm
                        ? matchedIndex.clamp(0, tracks.length - 1).toInt()
                        : _previewIndex.clamp(0, tracks.length - 1).toInt();
                    final displayTrack = isCurrentFm
                        ? current
                        : tracks[displayIndex];
                    final totalMs = isCurrentFm
                        ? player.duration.inMilliseconds
                        : displayTrack.durationSeconds.toInt() * 1000;
                    final positionMs = isCurrentFm
                        ? player.position.inMilliseconds
                        : 0;
                    final progress = totalMs > 0
                        ? (positionMs / totalMs).clamp(0.0, 1.0)
                        : 0.0;
                    final isPlaying = isCurrentFm && player.isPlaying;
                    final artistAlbum = displayTrack.album.trim().isEmpty
                        ? displayTrack.artist
                        : '${displayTrack.artist} - ${displayTrack.album}';
                    final positionLabel = _formatDurationMs(positionMs);
                    final totalLabel = totalMs > 0
                        ? _formatDurationMs(totalMs)
                        : displayTrack.duration;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            OnlineCover(url: displayTrack.coverId, size: 112),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    displayTrack.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typeScale.headlineSmall
                                        .copyWith(
                                          color: scheme.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    artistAlbum,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typeScale.bodyLarge.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    '$positionLabel / $totalLabel',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.typeScale.labelMedium.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        if (isPlaying)
                          m3e_core.M3ELinearWavyProgressIndicator(
                            value: progress,
                            color: scheme.primary,
                            backgroundColor: scheme.surfaceContainerHighest,
                            height: 16,
                            strokeWidth: 6,
                            trackStrokeWidth: 4,
                            wavelength: 24,
                            waveSpeed: 20,
                          )
                        else
                          m3e_core.M3ELinearProgressIndicator(
                            value: progress,
                            color: scheme.primary,
                            backgroundColor: scheme.surfaceContainerHighest,
                            minHeight: 6,
                          ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            M3EButton(
                              style: M3EButtonStyle.filled,
                              size: M3EButtonSize.sm,
                              shape: M3EButtonShape.square,
                              icon: Icon(
                                isPlaying
                                    ? M3EIcons.pause
                                    : M3EIcons.play_arrow,
                              ),
                              label: Text(isPlaying ? '暂停' : '播放'),
                              onPressed: () {
                                if (isCurrentFm) {
                                  notifier.toggle();
                                } else {
                                  notifier.load(
                                    tracks,
                                    displayIndex,
                                    source: '私人 FM',
                                  );
                                }
                              },
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            M3EButton(
                              style: M3EButtonStyle.tonal,
                              size: M3EButtonSize.sm,
                              shape: M3EButtonShape.square,
                              icon: const Icon(M3EIcons.skip_next),
                              label: const Text('下一首'),
                              onPressed: () {
                                final nextIndex =
                                    (displayIndex + 1) % tracks.length;
                                setState(() => _previewIndex = nextIndex);
                                notifier.load(
                                  tracks,
                                  nextIndex,
                                  source: '私人 FM',
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _formatDurationMs(int milliseconds) {
    final totalSeconds = math.max(0, milliseconds) ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final minuteText = minutes.toString().padLeft(2, '0');
    final secondText = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minuteText:$secondText';
    }
    return '$minuteText:$secondText';
  }
}

class _FmSceneSheet extends StatelessWidget {
  const _FmSceneSheet({this.selected});

  final _FmScene? selected;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return FractionallySizedBox(
      heightFactor: 0.86,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '选择场景',
                  style: theme.typeScale.titleLarge.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '根据情绪、曲风和生活场景推荐歌曲',
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: <Widget>[
                for (final group in _fmSceneGroups) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      group.title,
                      style: theme.typeScale.titleSmall.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      for (final scene in group.scenes)
                        M3EChip(
                          label: scene.label,
                          type: M3EChipType.filter,
                          selected: scene == selected,
                          onPressed: () => Navigator.of(context).pop(scene),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RadioSongCard extends StatelessWidget {
  const _RadioSongCard({
    required this.quoteLabel,
    required this.quoteTitle,
    required this.track,
    required this.onPlay,
    this.wrapQuoteTitle = true,
  });

  final String quoteLabel;
  final String quoteTitle;
  final rust.UiTrack track;
  final VoidCallback onPlay;
  final bool wrapQuoteTitle;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final meta = <String>[
      if (track.artist.trim().isNotEmpty) track.artist,
      if (track.album.trim().isNotEmpty) track.album,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            // 推荐引文使用 Material You 的三级容器色，跟随种子色变化，
            // 同时避免 error 语义。
            color: scheme.tertiaryContainer,
            borderRadius: AppRadii.lgAll,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    M3EIcons.format_quote,
                    size: 18,
                    color: scheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    quoteLabel,
                    style: theme.typeScale.labelMedium.copyWith(
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                wrapQuoteTitle ? '《$quoteTitle》' : quoteTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.titleMedium.copyWith(
                  color: scheme.onTertiaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            OnlineCover(url: track.coverId, size: 56),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.titleSmall.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    meta.isEmpty ? track.artist : meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            M3EButton(
              style: M3EButtonStyle.filled,
              size: M3EButtonSize.sm,
              shape: M3EButtonShape.square,
              icon: const Icon(M3EIcons.play_arrow),
              label: const Text('播放'),
              onPressed: onPlay,
            ),
          ],
        ),
      ],
    );
  }
}

enum _QqCuratedTab {
  million('百万收藏', '平台用户常听的人气好歌都在这里'),
  roam('歌手漫游', '为你推荐的专属歌手歌单');

  const _QqCuratedTab(this.label, this.quote);

  final String label;
  final String quote;
}

/// QQ 首页「为你推荐」：复用网易云为你推荐的卡片样式，
/// 在百万收藏与歌手漫游两个精选歌单之间切换。
class _QqCuratedRecommendationSection extends ConsumerStatefulWidget {
  const _QqCuratedRecommendationSection({
    required this.millionPlaylistId,
    required this.roamPlaylistId,
  });

  final String millionPlaylistId;
  final String roamPlaylistId;

  @override
  ConsumerState<_QqCuratedRecommendationSection> createState() =>
      _QqCuratedRecommendationSectionState();
}

class _QqCuratedRecommendationSectionState
    extends ConsumerState<_QqCuratedRecommendationSection> {
  _QqCuratedTab _tab = _QqCuratedTab.million;

  String get _playlistId => switch (_tab) {
    _QqCuratedTab.million => widget.millionPlaylistId,
    _QqCuratedTab.roam => widget.roamPlaylistId,
  };

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    final key = (source: 'qq', id: _playlistId, limit: 100, offset: 0);
    final tracksAsync = ref.watch(onlinePlaylistTracksPageProvider(key));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: const AppSectionHeader(
            title: '为你推荐',
            titleColorRole: AppColorRole.primary,
            padding: AppInsets.sectionHeader,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: SizedBox(
            width: double.infinity,
            child: AppSurface(
              level: AppSurfaceLevel.container,
              borderRadius: AppRadii.xlAll,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: m3e_core.M3EToggleButtonGroup(
                      type: m3e_core.M3EButtonGroupType.connected,
                      shape: m3e_core.M3EButtonShape.square,
                      size: m3e_core.M3EButtonSize.sm,
                      style: m3e_core.M3EButtonStyle.tonal,
                      selectedIndex: _tab.index,
                      semanticLabel: '为你推荐歌单',
                      onSelectedIndexChanged: (int? index) {
                        if (index == null || index == _tab.index) return;
                        setState(() => _tab = _QqCuratedTab.values[index]);
                      },
                      actions: <m3e_core.M3EToggleButtonGroupAction>[
                        for (final tab in _QqCuratedTab.values)
                          m3e_core.M3EToggleButtonGroupAction(
                            label: Text(tab.label),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  tracksAsync.when(
                    loading: () => SizedBox(
                      height: 196,
                      child: Center(
                        child: M3ELoadingIndicator(
                          variant: M3ELoadingIndicatorVariant.contained,
                          color: scheme.primary,
                          containerColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    ),
                    error: (Object error, StackTrace? stack) =>
                        _SeedRecommendationMessage(
                          icon: M3EIcons.auto_awesome,
                          title: '暂时无法获取推荐',
                          message: '检查网络或登录状态后重试',
                          onRetry: () => ref.invalidate(
                            onlinePlaylistTracksPageProvider(key),
                          ),
                        ),
                    data: (List<rust.UiTrack> tracks) {
                      if (tracks.isEmpty) {
                        return _SeedRecommendationMessage(
                          icon: M3EIcons.auto_awesome,
                          title: '暂时没有推荐内容',
                          message: '稍后再试',
                          onRetry: () => ref.invalidate(
                            onlinePlaylistTracksPageProvider(key),
                          ),
                        );
                      }
                      return _RadioSongCard(
                        quoteLabel: _tab.label,
                        quoteTitle: _tab.quote,
                        wrapQuoteTitle: false,
                        track: tracks.first,
                        onPlay: () => ref
                            .read(playerProvider.notifier)
                            .load(tracks, 0, source: _tab.label),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

bool _isExclusiveStreamBlock(rust_online.UiOnlineHomeBlock block) {
  return block.title.contains('专属乐流') || block.code == 'qq_home_315';
}

bool _isNewSongRecommendBlock(rust_online.UiOnlineHomeBlock block) {
  return block.items.isNotEmpty &&
      (block.title.trim() == '新歌推荐' || block.items.first.id == '211207');
}

/// QQ「新歌推荐」：横向一排歌曲（pixelCircle 封面），右上角「全部」进入歌单详情。
class _QqNewSongRowSection extends ConsumerWidget {
  const _QqNewSongRowSection({required this.block, required this.onOpenAll});

  final rust_online.UiOnlineHomeBlock block;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = block.items.first;
    final key = (source: 'qq', id: item.id, limit: 100, offset: 0);
    final tracksAsync = ref.watch(onlinePlaylistTracksPageProvider(key));
    final baseTheme = M3ETheme.of(context);
    final scheme = baseTheme.colorScheme;
    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: AppSectionHeader(
            title: block.title,
            titleColorRole: AppColorRole.primary,
            trailing: _SectionAction(label: '全部', onPressed: onOpenAll),
            padding: AppInsets.sectionHeader,
          ),
        ),
        tracksAsync.when(
          loading: () => SizedBox(
            height: 170,
            child: Center(
              child: M3ELoadingIndicator(
                variant: M3ELoadingIndicatorVariant.contained,
                color: scheme.primary,
                containerColor: scheme.surfaceContainerHighest,
              ),
            ),
          ),
          error: (Object error, StackTrace? stack) => Padding(
            padding: EdgeInsets.symmetric(
              horizontal: gutter,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '加载失败：$error',
                    style: baseTheme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                M3EButton(
                  style: M3EButtonStyle.tonal,
                  size: M3EButtonSize.sm,
                  label: const Text('重试'),
                  onPressed: () =>
                      ref.invalidate(onlinePlaylistTracksPageProvider(key)),
                ),
              ],
            ),
          ),
          data: (List<rust.UiTrack> tracks) {
            if (tracks.isEmpty) return const SizedBox.shrink();
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (
                    var index = 0;
                    index < tracks.length;
                    index++
                  ) ...<Widget>[
                    if (index > 0) const SizedBox(width: AppSpacing.md),
                    _QqNewSongTile(
                      track: tracks[index],
                      onTap: () => ref
                          .read(playerProvider.notifier)
                          .load(tracks, index, source: block.title),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _QqNewSongTile extends StatelessWidget {
  const _QqNewSongTile({required this.track, required this.onTap});

  final rust.UiTrack track;
  final VoidCallback onTap;

  static const double _coverSize = 104;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: _coverSize,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadii.mdAll,
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              m3e_core.M3EContainer.pixelCircle(
                width: _coverSize,
                height: _coverSize,
                color: scheme.surfaceContainerHighest,
                child: OnlineCover(
                  url: track.coverId,
                  size: _coverSize,
                  borderRadius: BorderRadius.zero,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.bodySmall.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _isSongShelfBlock(rust_online.UiOnlineHomeBlock block) {
  return block.items.isNotEmpty &&
      block.items.first.id.startsWith('songshelf:');
}

/// QQ 场景歌曲楼层：横向滑动的歌曲列，每列 3 首，默认展示一列并露出下一列。
class _QqSongShelfSection extends ConsumerWidget {
  const _QqSongShelfSection({required this.block});

  final rust_online.UiOnlineHomeBlock block;

  Future<void> _toggleFavorite(
    BuildContext context,
    WidgetRef ref,
    rust.UiTrack track,
  ) async {
    try {
      await ref
          .read(libraryFavoriteActionsProvider)
          .toggleOnlineSong(onlinePlatformId(track), source: 'qq');
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('更新喜欢失败：$error')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = block.items.first;
    final key = (source: 'qq', id: item.id, limit: 100, offset: 0);
    final tracksAsync = ref.watch(onlinePlaylistTracksPageProvider(key));
    final likedIds =
        ref.watch(onlineLikedSongIdsProvider).value ?? const <String>{};
    final baseTheme = M3ETheme.of(context);
    final scheme = baseTheme.colorScheme;
    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: AppSectionHeader(
            title: block.title,
            titleColorRole: AppColorRole.primary,
            padding: AppInsets.sectionHeader,
          ),
        ),
        tracksAsync.when(
          loading: () => SizedBox(
            height: 196,
            child: Center(
              child: M3ELoadingIndicator(
                variant: M3ELoadingIndicatorVariant.contained,
                color: scheme.primary,
                containerColor: scheme.surfaceContainerHighest,
              ),
            ),
          ),
          error: (Object error, StackTrace? stack) => Padding(
            padding: EdgeInsets.symmetric(
              horizontal: gutter,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '加载失败：$error',
                    style: baseTheme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                M3EButton(
                  style: M3EButtonStyle.tonal,
                  size: M3EButtonSize.sm,
                  label: const Text('重试'),
                  onPressed: () =>
                      ref.invalidate(onlinePlaylistTracksPageProvider(key)),
                ),
              ],
            ),
          ),
          data: (List<rust.UiTrack> tracks) {
            if (tracks.isEmpty) return const SizedBox.shrink();
            final columns = <List<(int, rust.UiTrack)>>[];
            for (var index = 0; index < tracks.length; index++) {
              if (index % 3 == 0) {
                columns.add(<(int, rust.UiTrack)>[]);
              }
              columns.last.add((index, tracks[index]));
            }
            return LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                const peek = 40.0;
                final columnWidth = math.max(
                  220.0,
                  constraints.maxWidth - gutter * 2 - peek,
                );
                final compactListTheme = baseTheme.listTheme.copyWith(
                  item: baseTheme.listTheme.item.copyWith(
                    verticalPadding: 6,
                    twoLineHeight: 64,
                    minHeight: 64,
                    horizontalPadding: 10,
                    gap: 8,
                  ),
                );
                return M3ETheme(
                  data: baseTheme.copyWith(listTheme: compactListTheme),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final column in columns)
                          Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.md,
                            ),
                            child: SizedBox(
                              width: columnWidth,
                              child: M3EList(
                                itemCount: column.length,
                                onTap: (int row) {
                                  final (trackIndex, _) = column[row];
                                  ref
                                      .read(playerProvider.notifier)
                                      .load(
                                        tracks,
                                        trackIndex,
                                        source: block.title,
                                      );
                                },
                                itemBuilder: (BuildContext context, int row) {
                                  final (_, track) = column[row];
                                  final trackId = onlinePlatformId(track);
                                  final isLiked = likedIds.contains(trackId);
                                  return M3EListItem(
                                    headline: track.title,
                                    supportingText: track.artist,
                                    leading: OnlineCover(
                                      url: track.coverId,
                                      size: 52,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    trailing: M3EIconButton(
                                      variant: M3EIconButtonVariant.standard,
                                      size: M3EIconButtonSize.sm,
                                      icon: const Icon(
                                        M3EIcons.favorite_border,
                                        size: 20,
                                      ),
                                      selectedIcon: const Icon(
                                        M3EIcons.favorite,
                                        size: 20,
                                      ),
                                      isSelected: isLiked,
                                      tooltip: isLiked ? '取消喜欢' : '添加到我喜欢',
                                      onPressed: () =>
                                          _toggleFavorite(context, ref, track),
                                    ),
                                  );
                                },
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

class _PrivateFmRadioSurface extends StatelessWidget {
  const _PrivateFmRadioSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      level: AppSurfaceLevel.container,
      borderRadius: AppRadii.xlAll,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: child,
    );
  }
}

class _PrivateFmRadioMessage extends StatelessWidget {
  const _PrivateFmRadioMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return _PrivateFmRadioSurface(
      child: Row(
        children: <Widget>[
          Icon(icon, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.typeScale.titleSmall),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  message,
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          M3EButton(
            style: M3EButtonStyle.tonal,
            size: M3EButtonSize.sm,
            label: const Text('重试'),
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

class _SeedRecommendationSection extends ConsumerStatefulWidget {
  const _SeedRecommendationSection();

  @override
  ConsumerState<_SeedRecommendationSection> createState() =>
      _SeedRecommendationSectionState();
}

class _SeedRecommendationSectionState
    extends ConsumerState<_SeedRecommendationSection> {
  _SeedRecommendationMode _mode = _SeedRecommendationMode.heart;

  Future<void> _refresh() async {
    await ref.read(onlineActionsProvider).clearCache();
    ref.invalidate(_seedRecommendationProvider);
  }

  void _selectMode(_SeedRecommendationMode mode) {
    if (mode == _mode) {
      _refresh();
      return;
    }
    setState(() => _mode = mode);
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    final source = ref.watch(appModeProvider).hostId ?? 'netease';
    final effectiveMode = source == 'netease'
        ? _mode
        : _SeedRecommendationMode.similar;
    final previewAsync = ref.watch(_seedRecommendationProvider(effectiveMode));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: AppSectionHeader(
            title: '为你推荐',
            subtitle: '基于当前歌曲进行算法推荐',
            titleColorRole: AppColorRole.primary,
            trailing: m3e_core.M3EButton.icon(
              style: m3e_core.M3EButtonStyle.tonal,
              size: m3e_core.M3EButtonSize.sm,
              shape: m3e_core.M3EButtonShape.round,
              tooltip: '换一批',
              icon: const Icon(M3EIcons.refresh),
              label: const Text('换一批'),
              onPressed: _refresh,
            ),
            padding: AppInsets.sectionHeader,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: SizedBox(
            width: double.infinity,
            child: AppSurface(
              level: AppSurfaceLevel.container,
              borderRadius: AppRadii.xlAll,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (source == 'netease')
                    Align(
                      alignment: Alignment.centerLeft,
                      child: m3e_core.M3EToggleButtonGroup(
                        type: m3e_core.M3EButtonGroupType.connected,
                        shape: m3e_core.M3EButtonShape.square,
                        size: m3e_core.M3EButtonSize.sm,
                        style: m3e_core.M3EButtonStyle.tonal,
                        selectedIndex: _mode.index,
                        semanticLabel: '为你推荐算法',
                        onSelectedIndexChanged: (int? index) {
                          if (index == null) return;
                          _selectMode(_SeedRecommendationMode.values[index]);
                        },
                        actions: <m3e_core.M3EToggleButtonGroupAction>[
                          for (final mode in _SeedRecommendationMode.values)
                            m3e_core.M3EToggleButtonGroupAction(
                              label: Text(mode.label),
                            ),
                        ],
                      ),
                    ),
                  if (source == 'netease')
                    const SizedBox(height: AppSpacing.lg),
                  previewAsync.when(
                    loading: () => SizedBox(
                      height: 196,
                      child: Center(
                        child: M3ELoadingIndicator(
                          variant: M3ELoadingIndicatorVariant.contained,
                          color: scheme.primary,
                          containerColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    ),
                    error: (Object error, StackTrace? stack) =>
                        _SeedRecommendationMessage(
                          icon: M3EIcons.auto_awesome,
                          title: '暂时无法获取推荐',
                          message: error.toString().contains('需要先播放')
                              ? '先播放一首歌曲再试'
                              : '检查网络或登录状态后重试',
                          onRetry: _refresh,
                        ),
                    data: (_SeedRecommendationPreview preview) {
                      if (preview.tracks.isEmpty) {
                        return _SeedRecommendationMessage(
                          icon: M3EIcons.auto_awesome,
                          title: '暂时没有推荐内容',
                          message: '稍后刷新再试',
                          onRetry: _refresh,
                        );
                      }
                      final track = preview.tracks.first;
                      return _RadioSongCard(
                        quoteLabel: '基于这首歌',
                        quoteTitle: preview.seed.title,
                        track: track,
                        onPlay: () => ref
                            .read(playerProvider.notifier)
                            .load(preview.tracks, 0, source: _mode.label),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SeedRecommendationMessage extends StatelessWidget {
  const _SeedRecommendationMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: <Widget>[
        Icon(icon, color: scheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.typeScale.titleSmall),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                message,
                style: theme.typeScale.bodySmall.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        M3EButton(
          style: M3EButtonStyle.tonal,
          size: M3EButtonSize.sm,
          label: const Text('重试'),
          onPressed: onRetry,
        ),
      ],
    );
  }
}

class _PrivateFmSection extends ConsumerWidget {
  const _PrivateFmSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final pageGutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    final fm = ref.watch(onlinePersonalFmPreviewProvider);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: pageGutter),
      child: AppSurface(
        level: AppSurfaceLevel.container,
        borderRadius: AppRadii.xlAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppSectionHeader(
                title: '私人 FM',
                titleColorRole: AppColorRole.primary,
                leading: const _PrivateFmGlyph(),
                padding: AppInsets.sectionHeader,
                trailing: m3e_core.M3EButton.icon(
                  style: m3e_core.M3EButtonStyle.tonal,
                  size: m3e_core.M3EButtonSize.sm,
                  shape: m3e_core.M3EButtonShape.round,
                  tooltip: '换一批',
                  icon: const Icon(M3EIcons.refresh),
                  label: const Text('换一批'),
                  onPressed: () =>
                      ref.invalidate(onlinePersonalFmPreviewProvider),
                ),
              ),
            ),
            fm.when(
              loading: () => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Center(
                  child: M3ELoadingIndicator(
                    variant: M3ELoadingIndicatorVariant.contained,
                    color: theme.colorScheme.primary,
                    containerColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
              error: (_, _) => const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xl,
                ),
                child: AppEmptyState(
                  title: '暂时无法获取私人 FM',
                  message: '检查登录状态后再试',
                  icon: M3EIcons.auto_awesome,
                ),
              ),
              data: (tracks) {
                if (tracks.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.xl,
                    ),
                    child: AppEmptyState(
                      title: '还没有私人 FM 内容',
                      message: '播放一些歌曲后再试',
                      icon: M3EIcons.auto_awesome,
                    ),
                  );
                }
                return _PrivateFmContent(tracks: tracks);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivateFmGlyph extends StatelessWidget {
  const _PrivateFmGlyph();

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;

    return SizedBox.square(
      dimension: 32,
      child: M3EShapeContainer(
        kind: M3EShapeKind.sunny,
        color: scheme.primaryContainer,
        child: Center(
          child: Icon(
            M3EIcons.auto_awesome,
            size: AppIconSize.sm,
            color: scheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

class _PrivateFmContent extends ConsumerWidget {
  const _PrivateFmContent({required this.tracks});

  final List<rust.UiTrack> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final hero = tracks.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: 240,
          child: M3ECard(
            variant: M3ECardVariant.filled,
            padding: EdgeInsets.zero,
            borderRadius: AppRadii.xlAll,
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                _PrivateFmCover(url: hero.coverId, radius: BorderRadius.zero),
                const _PrivateFmScrim(),
                Positioned(
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                  bottom: AppSpacing.lg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '根据你的口味为你推荐',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.titleSmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '${hero.title} · ${hero.artist}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.bodySmall.copyWith(
                          color: Colors.white.withValues(alpha: 0.82),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      m3e_core.M3EButton(
                        style: m3e_core.M3EButtonStyle.filled,
                        size: m3e_core.M3EButtonSize.sm,
                        shape: m3e_core.M3EButtonShape.round,
                        onPressed: () => ref
                            .read(playerProvider.notifier)
                            .load(tracks, 0, source: '私人 FM'),
                        child: const Text('播放全部'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _PrivateFmSongRow(tracks: tracks),
      ],
    );
  }
}

class _PrivateFmScrim extends StatelessWidget {
  const _PrivateFmScrim();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Colors.transparent,
              Colors.black.withValues(alpha: 0.78),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivateFmSongRow extends ConsumerWidget {
  const _PrivateFmSongRow({required this.tracks});

  final List<rust.UiTrack> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 大卡固定使用第 1 首；下面从第 2 首开始展示，避免重复。
    final preview = tracks.skip(1).take(3).toList(growable: false);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double gap = AppSpacing.sm;
        final cardWidth = constraints.maxWidth * 0.42;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (var index = 0; index < preview.length; index++) ...<Widget>[
                if (index > 0) const SizedBox(width: gap),
                SizedBox(
                  width: cardWidth,
                  child: _PrivateFmSongTile(
                    track: preview[index],
                    onTap: () => ref
                        .read(playerProvider.notifier)
                        .load(tracks, index + 1, source: '私人 FM'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _PrivateFmSongTile extends StatelessWidget {
  const _PrivateFmSongTile({required this.track, required this.onTap});

  final rust.UiTrack track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${track.title} · ${track.artist}',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadii.mdAll,
          onTap: onTap,
          child: ClipRRect(
            borderRadius: AppRadii.mdAll,
            child: AspectRatio(
              aspectRatio: 1,
              child: _PrivateFmCover(
                url: track.coverId,
                radius: AppRadii.mdAll,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivateFmCover extends ConsumerWidget {
  const _PrivateFmCover({required this.url, this.radius = AppRadii.mdAll});

  final String? url;
  final BorderRadiusGeometry radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final imageConfig = ref.watch(onlineImageConfigProvider);
    final value = url?.trim() ?? '';
    final proxyUrl = value.isEmpty ? null : imageConfig.proxyUrl(value);
    final placeholder = ColoredBox(
      color: scheme.secondaryContainer,
      child: Center(
        child: Icon(
          M3EIcons.music_note,
          size: AppIconSize.lg,
          color: scheme.onSecondaryContainer,
        ),
      ),
    );

    return ClipRRect(
      borderRadius: radius,
      child: proxyUrl == null
          ? placeholder
          : Image.network(
              proxyUrl,
              headers: imageConfig.headers,
              cacheWidth: 512,
              fit: BoxFit.cover,
              errorBuilder:
                  (BuildContext context, Object error, StackTrace? stack) {
                    return placeholder;
                  },
            ),
    );
  }
}

class _PersonalizedRecommendSection extends ConsumerWidget {
  const _PersonalizedRecommendSection({required this.source});

  final String source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(onlineRecommendPlaylistsProvider(source));
    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (Object error, StackTrace? stack) => const SizedBox.shrink(),
      data: (List<rust_online.UiOnlinePlaylist> playlists) {
        if (playlists.isEmpty) return const SizedBox.shrink();
        final cards = playlists
            .map(_radarItemFromPlaylist)
            .toList(growable: false);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: AppSectionHeader(
                title: '个性化推荐',
                subtitle: '猜您可能会喜欢的歌单',
                titleColorRole: AppColorRole.primary,
                titleRole: AppTextRole.titleLarge,
                trailing: _SectionAction(
                  label: '全部',
                  onPressed: () => pushMobileRootPage(
                    context,
                    OnlineHomeBlockPage(title: '个性化推荐', items: cards),
                    name: MobileRoutes.libraryPlaylists,
                  ),
                ),
                padding: AppInsets.sectionHeader,
              ),
            ),
            _HomeBlockCardRow(cards: cards),
          ],
        );
      },
    );
  }
}

class _TopListsSection extends ConsumerWidget {
  const _TopListsSection({required this.source});

  final String source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(onlineTopListsProvider(source));
    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (Object error, StackTrace? stack) => const SizedBox.shrink(),
      data: (List<rust_online.UiOnlineTopList> topLists) {
        if (topLists.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: const AppSectionHeader(
                title: '排行榜',
                subtitle: '当前 top 歌曲',
                titleColorRole: AppColorRole.primary,
                titleRole: AppTextRole.titleLarge,
                padding: AppInsets.sectionHeader,
              ),
            ),
            SizedBox(
              height: 184,
              child: GridView.builder(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.only(left: gutter),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  mainAxisExtent: 180,
                ),
                itemCount: topLists.length,
                itemBuilder: (BuildContext context, int index) {
                  return _TopListTile(topList: topLists[index]);
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TopListTile extends StatelessWidget {
  const _TopListTile({required this.topList});

  final rust_online.UiOnlineTopList topList;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final meta = topList.updateFrequency?.trim().isNotEmpty == true
        ? topList.updateFrequency!.trim()
        : (topList.trackCount > 0 ? '${topList.trackCount} 首' : '');
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: AppRadii.lgAll,
      child: InkWell(
        borderRadius: AppRadii.lgAll,
        onTap: () => pushMobileRootPage(
          context,
          OnlineTopListDetailPage(topList: topList),
          name: 'online-toplist',
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                topList.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.titleSmall.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (meta.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecommendedPlaylistSection extends StatelessWidget {
  const _RecommendedPlaylistSection({
    required this.block,
    this.onOpen,
    this.subtitle = '根据你的最近聆听精选',
    this.showAction = true,
  });

  final rust_online.UiOnlineHomeBlock block;
  final VoidCallback? onOpen;
  final String? subtitle;
  final bool showAction;

  @override
  Widget build(BuildContext context) {
    final cards = block.items
        .where((item) => item.kind != 'song')
        .toList(growable: false);
    if (cards.isEmpty) return const SizedBox.shrink();

    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    final title = block.title.trim().isEmpty ? '推荐歌单' : block.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: AppSectionHeader(
            title: title,
            subtitle: subtitle,
            titleColorRole: AppColorRole.primary,
            trailing: showAction && onOpen != null
                ? _SectionAction(label: '全部', onPressed: onOpen!)
                : null,
            padding: AppInsets.sectionHeader,
          ),
        ),
        _HomeBlockCardRow(cards: cards),
      ],
    );
  }
}

class _RadarHomeSection extends ConsumerWidget {
  const _RadarHomeSection({required this.nickname, required this.onOpen});

  final String? nickname;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radar = ref.watch(onlineRadarPlaylistsProvider);
    final cards = <rust_online.UiOnlineHomeItem>[
      for (final playlist
          in radar.value ?? const <rust_online.UiOnlinePlaylist>[])
        _radarItemFromPlaylist(playlist),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();

    final gutter = AppLayout.gutterFor(MediaQuery.sizeOf(context).width);
    final subtitle = nickname == null
        ? '根据你的最近聆听实时更新'
        : '$nickname · 根据最近聆听实时更新';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: AppSectionHeader(
            title: '雷达歌单',
            subtitle: subtitle,
            titleColorRole: AppColorRole.primary,
            trailing: _SectionAction(label: '全部', onPressed: onOpen),
            padding: AppInsets.sectionHeader,
          ),
        ),
        _HomeBlockCardRow(cards: cards),
      ],
    );
  }
}

class _SectionAction extends StatelessWidget {
  const _SectionAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return m3e_core.M3EButton(
      style: m3e_core.M3EButtonStyle.tonal,
      size: m3e_core.M3EButtonSize.sm,
      shape: m3e_core.M3EButtonShape.round,
      tooltip: label,
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

class _HomeBlockCardRow extends StatelessWidget {
  const _HomeBlockCardRow({required this.cards});

  final List<rust_online.UiOnlineHomeItem> cards;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final gutter = AppLayout.gutterFor(width);
    final cardWidth = ((width - gutter - AppSpacing.md * 2) / 2.9).clamp(
      104.0,
      136.0,
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.only(left: gutter),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (var index = 0; index < cards.length; index++) ...<Widget>[
            if (index > 0) const SizedBox(width: AppSpacing.md),
            SizedBox(
              width: cardWidth,
              child: _HomeBlockCard(item: cards[index], width: cardWidth),
            ),
          ],
        ],
      ),
    );
  }
}

class _HomeBlockCard extends StatelessWidget {
  const _HomeBlockCard({required this.item, required this.width});

  final rust_online.UiOnlineHomeItem item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final meta = _cardMeta(item).isEmpty ? item.subtitle : _cardMeta(item);
    return Semantics(
      button: true,
      label: item.title,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: AppRadii.smAll,
          onTap: () => _openHomeCard(context, item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: AppRadii.smAll,
                child: SizedBox.square(
                  dimension: width,
                  child: OnlineCover(url: item.coverUrl, size: width),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (meta.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _cardMeta(rust_online.UiOnlineHomeItem item) {
  final parts = <String>[];
  if (item.trackCount > 0) parts.add('${item.trackCount} 首');
  if (item.playCount > BigInt.zero) {
    parts.add(_compactCount(item.playCount.toInt()));
  }
  if (parts.isEmpty && item.artists.trim().isNotEmpty) {
    return item.artists.trim();
  }
  return parts.join(' · ');
}

String _compactCount(int value) {
  if (value >= 100000000) {
    return '${(value / 100000000).toStringAsFixed(1)} 亿';
  }
  if (value >= 10000) {
    return '${(value / 10000).toStringAsFixed(1)} 万';
  }
  return '$value';
}

class OnlineHomeBlockPage extends ConsumerStatefulWidget {
  const OnlineHomeBlockPage({
    super.key,
    required this.title,
    required this.items,
  });

  final String title;
  final List<rust_online.UiOnlineHomeItem> items;

  @override
  ConsumerState<OnlineHomeBlockPage> createState() =>
      _OnlineHomeBlockPageState();
}

class _OnlineHomeBlockPageState extends ConsumerState<OnlineHomeBlockPage> {
  bool _isGrid = true;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.subpage(
        title: widget.title,
        onSearch: () => openMobileSearch(context),
        showLayout: true,
        isGrid: _isGrid,
        onToggleLayout: () => setState(() => _isGrid = !_isGrid),
      ),
      body: _buildBody(theme, scheme),
    );
  }

  Widget _buildBody(M3EThemeData theme, M3EColorScheme scheme) {
    if (widget.items.isEmpty) {
      return Center(child: Text('暂无歌单', style: theme.typeScale.bodyMedium));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        if (_isGrid) _buildGrid(theme) else _buildList(scheme),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: Text(
              '已加载全部',
              style: theme.typeScale.bodySmall.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList(M3EColorScheme scheme) {
    return M3EList(
      color: scheme.surface,
      variant: M3ECardVariant.filled,
      itemCount: widget.items.length,
      onTap: (int index) => _openItem(context, widget.items[index]),
      itemBuilder: (BuildContext context, int index) {
        final item = widget.items[index];
        return M3EListItem(
          headline: item.title,
          supportingText: _itemSubtitle(item),
          leading: OnlineCover(url: item.coverUrl, size: 48),
          trailing: const Icon(M3EIcons.chevron_right, size: 20),
        );
      },
    );
  }

  Widget _buildGrid(M3EThemeData theme) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: widget.items.length,
      itemBuilder: (BuildContext context, int index) {
        final item = widget.items[index];
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return InkWell(
              borderRadius: AppRadii.mdAll,
              onTap: () => _openItem(context, item),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  OnlineCover(url: item.coverUrl, size: constraints.maxWidth),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _itemSubtitle(item),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _itemSubtitle(rust_online.UiOnlineHomeItem item) {
    return item.subtitle.isNotEmpty ? item.subtitle : item.artists;
  }

  void _openItem(BuildContext context, rust_online.UiOnlineHomeItem item) {
    if (item.id.isEmpty) return;
    switch (item.kind) {
      case 'daily':
        pushMobileRootPage(
          context,
          const OnlineDailyPage(),
          name: MobileRoutes.onlineDaily,
        );
      case 'list':
        pushMobileRootPage(
          context,
          OnlinePlaylistDetailPage(
            playlist: rust_online.UiOnlinePlaylist(
              source: item.source,
              id: item.id,
              name: item.title,
              coverUrl: item.coverUrl,
              trackCount: item.trackCount,
              playCount: item.playCount,
              creator: item.artists,
              description: item.subtitle,
              link: null,
            ),
          ),
          name: MobileRoutes.libraryPlaylists,
        );
      case 'album':
      case 'digitalAlbum':
        pushMobileRootPage(
          context,
          OnlineAlbumDetailPage(
            album: rust_online.UiOnlineAlbum(
              source: item.source,
              id: item.id,
              name: item.title,
              coverUrl: item.coverUrl,
              trackCount: item.trackCount,
              artist: item.artists,
            ),
          ),
          name: MobileRoutes.albumDetail,
        );
      case 'song':
        ref
            .read(playerProvider.notifier)
            .load(<rust.UiTrack>[_trackFromHomeItem(item)], 0, source: '在线推荐');
    }
  }
}

class _LoginRequired extends ConsumerWidget {
  const _LoginRequired({required this.bottomInset, required this.source});

  final double bottomInset;
  final String source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: AppEmptyState(
          title: '登录后查看首页推荐',
          message:
              '${onlineSourceLabel(source)}首页推荐基于你的账号内容，请先登录${onlineSourceLabel(source)}账号。',
          icon: M3EIcons.lock,
          action: M3EButton(
            style: M3EButtonStyle.filled,
            label: const Text('去登录'),
            onPressed: () async {
              final ok = await pushMobileRootPage<bool>(
                context,
                MobileOnlineLoginPage(source: source),
                name: 'online-login',
              );
              if (!context.mounted) return;
              ref.invalidate(onlinePlatformStatusesProvider);
              if (ok == true) {
                ref.invalidate(onlineHomeFeedProvider);
              }
            },
          ),
        ),
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({
    required this.bottomInset,
    required this.message,
    this.onRetry,
  });

  final double bottomInset;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: AppEmptyState(
          title: '首页推荐暂不可用',
          message: message,
          icon: M3EIcons.cloud_off,
          action: onRetry == null
              ? null
              : M3EButton(
                  style: M3EButtonStyle.filled,
                  label: const Text('重试'),
                  onPressed: onRetry,
                ),
        ),
      ),
    );
  }
}
