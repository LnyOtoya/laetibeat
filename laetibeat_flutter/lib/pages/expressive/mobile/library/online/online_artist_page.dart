import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../features/player/player_provider.dart';
import '../../../../../app/app_mode.dart';
import '../../../../../features/online/online_provider.dart';
import '../../mobile_navigation.dart';
import '../../routes.dart';
import 'online_detail_pages.dart';
import 'online_widgets.dart';

enum _AlbumFilter { all, album, single, ep, other }

m3e_core.M3ESegmentedListDecoration _artistTrackDecoration(
  M3EColorScheme scheme,
) {
  return m3e_core.M3ESegmentedListDecoration(
    color: Color.alphaBlend(
      scheme.secondaryContainer.withValues(alpha: 0.55),
      scheme.surface,
    ),
    splashColor: scheme.onSurface.withValues(alpha: 0.12),
    highlightColor: scheme.onSurface.withValues(alpha: 0.08),
    hoverColor: scheme.onSurface.withValues(alpha: 0.08),
    outerRadius: 24,
    innerRadius: 12,
    pressedRadius: 8,
    pressedScale: 0.98,
    hoveredRadius: 16,
    gap: 2,
    padding: const EdgeInsets.all(4),
    margin: EdgeInsets.zero,
  );
}

Widget _artistTrackItem(
  BuildContext context,
  rust.UiTrack track,
  M3EColorScheme scheme,
  M3EThemeData theme,
) {
  return m3e_core.M3EListItem(
    minHeight: 64,
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: OnlineCover(
      url: track.coverId,
      size: 52,
      borderRadius: BorderRadius.circular(16),
    ),
    headline: Text(
      track.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.typeScale.bodyLarge.copyWith(color: scheme.onSurface),
    ),
    supportingText: Text(
      track.artist,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.typeScale.bodySmall.copyWith(color: scheme.onSurfaceVariant),
    ),
  );
}

class OnlineArtistDetailPage extends ConsumerStatefulWidget {
  const OnlineArtistDetailPage({
    super.key,
    required this.artistId,
    this.fallbackName,
    this.fallbackCover,
  });

  final String artistId;
  final String? fallbackName;
  final String? fallbackCover;

  @override
  ConsumerState<OnlineArtistDetailPage> createState() =>
      _OnlineArtistDetailPageState();
}

class _OnlineArtistDetailPageState
    extends ConsumerState<OnlineArtistDetailPage> {
  bool _followBusy = false;

  String get _artistId => widget.artistId;

  Future<void> _toggleFollow(OnlineArtistFollowInfo info) async {
    if (_followBusy) return;
    setState(() => _followBusy = true);
    try {
      await ref
          .read(onlineActionsProvider)
          .setArtistFollow(artistId: _artistId, followed: !info.followed);
      ref.invalidate(onlineArtistFollowInfoProvider(_artistId));
      ref.invalidate(onlineArtistDetailProvider(_artistId));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('关注操作失败：$error'),
          persist: false,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  void _playTracks(List<rust.UiTrack> tracks, int index) {
    if (tracks.isEmpty) return;
    ref
        .read(playerProvider.notifier)
        .load(
          tracks,
          index,
          source: onlineSourceLabel(
            ref.read(appModeProvider).hostId ?? 'netease',
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final detailAsync = ref.watch(onlineArtistDetailProvider(_artistId));
    final followAsync = ref.watch(onlineArtistFollowInfoProvider(_artistId));
    final topAsync = ref.watch(onlineArtistTopSongsProvider(_artistId));
    final albumsAsync = ref.watch(
      onlineArtistAlbumsPageProvider((id: _artistId, page: 1, limit: 100)),
    );
    final wikiAsync = ref.watch(onlineArtistWikiProvider(_artistId));
    final similarAsync = ref.watch(onlineArtistSimilarProvider(_artistId));

    final detail = detailAsync.value;
    final title = detail?.name.trim().isNotEmpty == true
        ? detail!.name
        : (widget.fallbackName ?? '歌手');
    final cover = detail?.coverUrl ?? widget.fallbackCover;
    final photos = detail?.photos ?? const <String>[];

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.detail(title: title),
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: _ArtistHeader(
              detail: detail,
              fallbackName: title,
              coverUrl: cover,
              follow: followAsync.value,
              followBusy: _followBusy,
              onFollow:
                  followAsync.value == null ||
                      ref.watch(appModeProvider) == AppMode.qq
                  ? null
                  : () => _toggleFollow(followAsync.value!),
              scheme: scheme,
            ),
          ),
          SliverToBoxAdapter(
            child: _Section(
              title: '热门歌曲',
              action: M3EButton(
                style: M3EButtonStyle.tonal,
                shape: M3EButtonShape.round,
                onPressed: () => pushMobileRootPage(
                  context,
                  OnlineArtistSongsPage(artistId: _artistId, artistName: title),
                  name: MobileRoutes.libraryArtists,
                ),
                child: const Text('查看全部歌曲'),
              ),
              child: _buildHotSongs(topAsync),
            ),
          ),
          SliverToBoxAdapter(child: _buildAlbums(albumsAsync, scheme, theme)),
          SliverToBoxAdapter(
            child: _buildWiki(wikiAsync, scheme, theme, title),
          ),
          if (photos.isNotEmpty)
            SliverToBoxAdapter(
              child: _buildPhotos(photos, title, scheme, theme),
            ),
          if (similarAsync.value?.isNotEmpty == true)
            SliverToBoxAdapter(
              child: _buildSimilar(similarAsync.value!, scheme, theme),
            ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 40 + AppBottomInsetScope.bottomInsetOf(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHotSongs(AsyncValue<List<rust.UiTrack>> topAsync) {
    return topAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: m3e_core.M3EContainedLoadingIndicator(
            width: 40,
            height: 40,
            shapes: <m3e_core.Shapes>[
              m3e_core.Shapes.softBurst,
              m3e_core.Shapes.pill,
              m3e_core.Shapes.c4SidedCookie,
            ],
          ),
        ),
      ),
      error: (Object error, StackTrace stack) => Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Text('热门歌曲加载失败：$error'),
      ),
      data: (List<rust.UiTrack> tracks) {
        final visible = tracks.take(5).toList(growable: false);
        if (visible.isEmpty) return const SizedBox.shrink();
        final theme = M3ETheme.of(context);
        final scheme = theme.colorScheme;
        return m3e_core.M3ESegmentedList.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: visible.length,
          onTap: (int index) => _playTracks(tracks, index),
          decoration: _artistTrackDecoration(scheme),
          itemBuilder: (BuildContext context, int index) =>
              _artistTrackItem(context, visible[index], scheme, theme),
        );
      },
    );
  }

  Widget _buildAlbums(
    AsyncValue<OnlineArtistAlbumPage> albumsAsync,
    M3EColorScheme scheme,
    M3EThemeData theme,
  ) {
    return _Section(
      title: '专辑',
      action: M3EButton(
        style: M3EButtonStyle.tonal,
        shape: M3EButtonShape.round,
        onPressed: () => pushMobileRootPage(
          context,
          OnlineArtistAlbumsPage(
            artistId: _artistId,
            artistName: widget.fallbackName ?? '歌手',
          ),
          name: MobileRoutes.libraryAlbums,
        ),
        child: const Text('查看更多'),
      ),
      child: albumsAsync.when(
        loading: () => const Center(
          child: Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: m3e_core.M3EContainedLoadingIndicator(width: 40, height: 40),
          ),
        ),
        error: (Object error, StackTrace stack) => Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text('专辑加载失败：$error'),
        ),
        data: (OnlineArtistAlbumPage page) {
          final albums = page.albums.take(5).toList(growable: false);
          if (albums.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Text('暂无专辑'),
            );
          }
          return SizedBox(
            height: 184,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: albums.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (BuildContext context, int index) {
                final album = albums[index];
                return SizedBox(
                  width: 124,
                  child: _AlbumCard(
                    album: album,
                    scheme: scheme,
                    theme: theme,
                    onTap: () => _openAlbum(album),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _openAlbum(OnlineArtistAlbum album) {
    pushMobileRootPage(
      context,
      OnlineAlbumDetailPage(
        album: rust_online.UiOnlineAlbum(
          source: ref.read(appModeProvider).hostId ?? 'netease',
          id: album.id,
          name: album.name,
          coverUrl: album.coverUrl,
          trackCount: album.size,
          artist: null,
        ),
      ),
      name: MobileRoutes.libraryAlbums,
    );
  }

  Widget _buildWiki(
    AsyncValue<OnlineArtistWiki> wikiAsync,
    M3EColorScheme scheme,
    M3EThemeData theme,
    String artistName,
  ) {
    return _Section(
      title: '艺人百科',
      child: wikiAsync.when(
        loading: () => const SizedBox.shrink(),
        error: (Object error, StackTrace stack) => const SizedBox.shrink(),
        data: (OnlineArtistWiki wiki) {
          final text = wiki.briefDesc.trim();
          if (text.isEmpty && wiki.sections.isEmpty) {
            return const SizedBox.shrink();
          }
          return InkWell(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            onTap: () => pushMobileRootPage(
              context,
              OnlineArtistWikiPage(
                artistId: _artistId,
                artistName: artistName,
                wiki: wiki,
              ),
              name: MobileRoutes.libraryArtists,
            ),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      text.isEmpty ? '查看艺人百科' : text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Icon(M3EIcons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPhotos(
    List<String> photos,
    String artistName,
    M3EColorScheme scheme,
    M3EThemeData theme,
  ) {
    final preview = photos.take(8).toList(growable: false);
    return _Section(
      title: '相册',
      action: M3EButton(
        style: M3EButtonStyle.tonal,
        shape: M3EButtonShape.round,
        onPressed: () => pushMobileRootPage(
          context,
          OnlineArtistPhotosPage(artistName: artistName, photos: photos),
          name: MobileRoutes.libraryArtists,
        ),
        child: const Text('查看全部'),
      ),
      child: SizedBox(
        height: 132,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: preview.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
          itemBuilder: (BuildContext context, int index) => GestureDetector(
            onTap: () => pushMobileRootPage(
              context,
              OnlineArtistPhotosPage(
                artistName: artistName,
                photos: photos,
                initialIndex: index,
              ),
              name: MobileRoutes.libraryArtists,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.lg),
              child: OnlineCover(url: preview[index], size: 132),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSimilar(
    List<OnlineArtist> artists,
    M3EColorScheme scheme,
    M3EThemeData theme,
  ) {
    return _Section(
      title: '更多艺人',
      child: SizedBox(
        height: 146,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          itemCount: artists.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
          itemBuilder: (BuildContext context, int index) {
            final artist = artists[index];
            return GestureDetector(
              onTap: () => pushMobileRootPage(
                context,
                OnlineArtistDetailPage(
                  artistId: artist.id,
                  fallbackName: artist.name,
                  fallbackCover: artist.coverUrl,
                ),
                name: MobileRoutes.libraryArtists,
              ),
              child: SizedBox(
                width: 92,
                child: Column(
                  children: <Widget>[
                    M3EShapeContainer.circle(
                      width: 88,
                      height: 88,
                      child: OnlineCover(
                        url: artist.coverUrl,
                        size: 88,
                        borderRadius: BorderRadius.zero,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      artist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.bodySmall.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ArtistHeader extends StatelessWidget {
  const _ArtistHeader({
    required this.detail,
    required this.fallbackName,
    required this.coverUrl,
    required this.follow,
    required this.followBusy,
    required this.onFollow,
    required this.scheme,
  });

  final OnlineArtistDetail? detail;
  final String fallbackName;
  final String? coverUrl;
  final OnlineArtistFollowInfo? follow;
  final bool followBusy;
  final VoidCallback? onFollow;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final name = detail?.name.trim().isNotEmpty == true
        ? detail!.name
        : fallbackName;
    final alias = <String>[
      ...?detail?.transNames,
      if ((detail?.foreignName.trim() ?? '').isNotEmpty)
        detail!.foreignName.trim(),
      ...?detail?.aliases,
    ].join(' / ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        AppSpacing.lg,
        AppLayout.pageGutter,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              M3EShapeContainer(
                kind: M3EShapeKind.cookie12Sided,
                width: 156,
                height: 156,
                child: OnlineCover(
                  url: coverUrl,
                  size: 156,
                  borderRadius: BorderRadius.zero,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typeScale.headlineLarge.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (alias.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        alias,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.bodyMedium.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    if (onFollow != null)
                      M3EButton(
                        style: follow?.followed == true
                            ? M3EButtonStyle.tonal
                            : M3EButtonStyle.filled,
                        onPressed: followBusy ? null : onFollow,
                        child: Text(
                          followBusy
                              ? '处理中'
                              : follow?.followed == true
                              ? '已关注'
                              : '关注',
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              if (follow?.followed == true && follow!.followDays > 0)
                _StatChip(
                  icon: M3EIcons.schedule,
                  label: '已关注 ${follow!.followDays} 天',
                  scheme: scheme,
                ),
              if (follow != null)
                _StatChip(
                  icon: M3EIcons.people,
                  label: '${_compactCount(follow!.fansCount)} 粉丝',
                  scheme: scheme,
                ),
              if (detail != null)
                _StatChip(
                  icon: M3EIcons.album,
                  label: '${detail!.albumCount} 专辑 · ${detail!.trackCount} 歌曲',
                  scheme: scheme,
                ),
              if (detail != null && detail!.area.trim().isNotEmpty)
                _StatChip(
                  icon: M3EIcons.location_on,
                  label: detail!.area.trim(),
                  scheme: scheme,
                ),
              if (detail != null && detail!.birthday.trim().isNotEmpty)
                _StatChip(
                  icon: M3EIcons.cake,
                  label: detail!.birthday.trim(),
                  scheme: scheme,
                ),
              if (detail != null && detail!.debut.trim().isNotEmpty)
                _StatChip(
                  icon: M3EIcons.schedule,
                  label: '出道 ${detail!.debut.trim()}',
                  scheme: scheme,
                ),
              if (detail != null && detail!.genres.isNotEmpty)
                _StatChip(
                  icon: M3EIcons.music_note,
                  label: detail!.genres.join(' / '),
                  scheme: scheme,
                ),
              if (detail != null && detail!.identities.isNotEmpty)
                _StatChip(
                  icon: M3EIcons.workspace_premium,
                  label: detail!.identities.join(' / '),
                  scheme: scheme,
                ),
              if (detail != null && detail!.instrument.trim().isNotEmpty)
                _StatChip(
                  icon: M3EIcons.library_music,
                  label: detail!.instrument.trim(),
                  scheme: scheme,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.scheme,
  });

  final IconData icon;
  final String label;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 18, color: scheme.onSecondaryContainer),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: M3ETheme.of(
              context,
            ).typeScale.labelSmall.copyWith(color: scheme.onSecondaryContainer),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        AppSpacing.md,
        AppLayout.pageGutter,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: theme.typeScale.titleLarge.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (action != null) action!,
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          child,
        ],
      ),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({
    required this.album,
    required this.scheme,
    required this.theme,
    required this.onTap,
  });

  final OnlineArtistAlbum album;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return M3ECard(
      variant: M3ECardVariant.filled,
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return OnlineCover(
                  url: album.coverUrl,
                  size: constraints.maxWidth,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.lg),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  album.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.bodyMedium.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  album.type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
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

class OnlineArtistAlbumsPage extends ConsumerStatefulWidget {
  const OnlineArtistAlbumsPage({
    super.key,
    required this.artistId,
    required this.artistName,
  });

  final String artistId;
  final String artistName;

  @override
  ConsumerState<OnlineArtistAlbumsPage> createState() =>
      _OnlineArtistAlbumsPageState();
}

class _OnlineArtistAlbumsPageState
    extends ConsumerState<OnlineArtistAlbumsPage> {
  _AlbumFilter _filter = _AlbumFilter.all;

  bool _match(OnlineArtistAlbum album) {
    return switch (_filter) {
      _AlbumFilter.all => true,
      _AlbumFilter.album => album.type == '专辑',
      _AlbumFilter.single => album.type == 'Single',
      _AlbumFilter.ep => album.type == 'EP',
      _AlbumFilter.other =>
        album.type != '专辑' && album.type != 'Single' && album.type != 'EP',
    };
  }

  void _openAlbum(OnlineArtistAlbum album) {
    pushMobileRootPage(
      context,
      OnlineAlbumDetailPage(
        album: rust_online.UiOnlineAlbum(
          source: ref.read(appModeProvider).hostId ?? 'netease',
          id: album.id,
          name: album.name,
          coverUrl: album.coverUrl,
          trackCount: album.size,
          artist: null,
        ),
      ),
      name: MobileRoutes.libraryAlbums,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    final albumsAsync = ref.watch(
      onlineArtistAlbumsPageProvider((
        id: widget.artistId,
        page: 1,
        limit: 100,
      )),
    );
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '专辑'),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppLayout.pageGutter,
              AppSpacing.sm,
              AppLayout.pageGutter,
              AppSpacing.sm,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: M3EButtonGroup(
                type: M3EButtonGroupType.standard,
                shape: M3EButtonShape.round,
                size: M3EButtonSize.sm,
                style: M3EButtonStyle.tonal,
                selectedIndex: _filter.index,
                onSelectedIndexChanged: (int? index) {
                  if (index == null) return;
                  setState(() => _filter = _AlbumFilter.values[index]);
                },
                actions: const <M3EButtonGroupAction>[
                  M3EButtonGroupAction(label: Text('全部')),
                  M3EButtonGroupAction(label: Text('专辑')),
                  M3EButtonGroupAction(label: Text('单曲')),
                  M3EButtonGroupAction(label: Text('EP')),
                  M3EButtonGroupAction(label: Text('其他')),
                ],
              ),
            ),
          ),
          Expanded(
            child: albumsAsync.when(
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
              error: (Object error, StackTrace stack) => AppEmptyState(
                title: '专辑加载失败',
                message: '$error',
                icon: M3EIcons.error,
                action: M3EButton(
                  style: M3EButtonStyle.tonal,
                  onPressed: () => ref.invalidate(
                    onlineArtistAlbumsPageProvider((
                      id: widget.artistId,
                      page: 1,
                      limit: 100,
                    )),
                  ),
                  child: const Text('重试'),
                ),
              ),
              data: (OnlineArtistAlbumPage page) {
                final albums = page.albums
                    .where(_match)
                    .toList(growable: false);
                if (albums.isEmpty) {
                  return const AppEmptyState(
                    title: '该分类暂无内容',
                    icon: M3EIcons.album,
                  );
                }
                return GridView.builder(
                  padding: EdgeInsets.fromLTRB(
                    AppLayout.pageGutter,
                    0,
                    AppLayout.pageGutter,
                    24 + bottomInset,
                  ),
                  itemCount: albums.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.74,
                    crossAxisSpacing: AppSpacing.md,
                    mainAxisSpacing: AppSpacing.md,
                  ),
                  itemBuilder: (BuildContext context, int index) {
                    final album = albums[index];
                    return _AlbumCard(
                      album: album,
                      scheme: scheme,
                      theme: theme,
                      onTap: () => _openAlbum(album),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class OnlineArtistSongsPage extends ConsumerStatefulWidget {
  const OnlineArtistSongsPage({
    super.key,
    required this.artistId,
    required this.artistName,
  });

  final String artistId;
  final String artistName;

  @override
  ConsumerState<OnlineArtistSongsPage> createState() =>
      _OnlineArtistSongsPageState();
}

class _OnlineArtistSongsPageState extends ConsumerState<OnlineArtistSongsPage> {
  static const int _pageSize = 100;

  final List<rust.UiTrack> _tracks = <rust.UiTrack>[];
  final ScrollController _controller = ScrollController();
  int _page = 1;
  bool _hasMore = true;
  bool _loading = false;
  bool _initialized = false;
  Object? _error;
  String _order = 'hot';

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
    if (_controller.position.extentAfter < 400) _loadMore();
  }

  Future<void> _loadMore({bool reset = false}) async {
    if (reset) {
      setState(() {
        _tracks.clear();
        _page = 1;
        _hasMore = true;
        _initialized = false;
        _error = null;
      });
    }
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref.read(
        onlineArtistSongsPageProvider((
          id: widget.artistId,
          page: _page,
          limit: _pageSize,
          order: _order,
        )).future,
      );
      if (!mounted) return;
      setState(() {
        _tracks.addAll(page.tracks);
        _page += 1;
        _hasMore = page.hasMore;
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

  void _setOrder(String order) {
    if (_order == order) return;
    setState(() => _order = order);
    _loadMore(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '全部歌曲'),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppLayout.pageGutter,
              AppSpacing.sm,
              AppLayout.pageGutter,
              AppSpacing.sm,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 168,
                child: M3EButtonGroup(
                  type: M3EButtonGroupType.connected,
                  shape: M3EButtonShape.round,
                  size: M3EButtonSize.sm,
                  style: M3EButtonStyle.tonal,
                  selectedIndex: _order == 'hot' ? 0 : 1,
                  onSelectedIndexChanged: (int? index) {
                    if (index == 0) _setOrder('hot');
                    if (index == 1) _setOrder('time');
                  },
                  actions: const <M3EButtonGroupAction>[
                    M3EButtonGroupAction(label: Text('热度')),
                    M3EButtonGroupAction(label: Text('时间')),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: !_initialized
                ? const Center(
                    child: m3e_core.M3EContainedLoadingIndicator(
                      width: 56,
                      height: 56,
                      shapes: <m3e_core.Shapes>[
                        m3e_core.Shapes.softBurst,
                        m3e_core.Shapes.pill,
                        m3e_core.Shapes.c4SidedCookie,
                      ],
                    ),
                  )
                : _error != null && _tracks.isEmpty
                ? AppEmptyState(
                    title: '加载失败',
                    message: '$_error',
                    icon: M3EIcons.error,
                    action: M3EButton(
                      style: M3EButtonStyle.tonal,
                      onPressed: _loadMore,
                      child: const Text('重试'),
                    ),
                  )
                : _tracks.isEmpty
                ? const AppEmptyState(title: '暂无歌曲', icon: M3EIcons.music_note)
                : m3e_core.M3EPullToRefreshIndicator(
                    onRefresh: () => _loadMore(reset: true),
                    style: m3e_core.M3EPullToRefreshStyle(
                      containerColor: scheme.surfaceContainerHigh,
                      indicatorColor: scheme.primary,
                    ),
                    child: m3e_core.M3ESegmentedList.builder(
                      controller: _controller,
                      physics: const AlwaysScrollableScrollPhysics(),
                      shrinkWrap: false,
                      listPadding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        40 + bottomInset,
                      ),
                      itemCount: _tracks.length + (_hasMore ? 1 : 0),
                      onTap: (int index) {
                        if (index >= _tracks.length) return;
                        ref
                            .read(playerProvider.notifier)
                            .load(
                              _tracks,
                              index,
                              source: onlineSourceLabel(
                                ref.read(appModeProvider).hostId ?? 'netease',
                              ),
                            );
                      },
                      decoration: _artistTrackDecoration(scheme),
                      itemBuilder: (BuildContext context, int index) {
                        if (index >= _tracks.length) {
                          return const Padding(
                            padding: EdgeInsets.all(AppSpacing.md),
                            child: Center(
                              child: m3e_core.M3EContainedLoadingIndicator(
                                width: 36,
                                height: 36,
                                shapes: <m3e_core.Shapes>[
                                  m3e_core.Shapes.pill,
                                  m3e_core.Shapes.c4SidedCookie,
                                ],
                              ),
                            ),
                          );
                        }
                        return _artistTrackItem(
                          context,
                          _tracks[index],
                          scheme,
                          theme,
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class OnlineArtistWikiPage extends ConsumerWidget {
  const OnlineArtistWikiPage({
    super.key,
    required this.artistId,
    required this.artistName,
    required this.wiki,
  });

  final String artistId;
  final String artistName;
  final OnlineArtistWiki wiki;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    final detail = ref.watch(onlineArtistDetailProvider(artistId)).value;
    final name = detail?.name.trim().isNotEmpty == true
        ? detail!.name
        : artistName;
    final transNames = detail?.transNames ?? const <String>[];
    final foreignName = detail?.foreignName.trim() ?? '';
    final aliases = detail?.aliases ?? const <String>[];
    final tags = detail?.identifyTags ?? const <String>[];
    final identities =
        detail?.secondaryIdentities ?? const <OnlineArtistIdentity>[];
    final identityText = identities.isNotEmpty
        ? identities
              .map((item) => item.name)
              .where((item) => item.isNotEmpty)
              .join(' / ')
        : (detail?.identities.isNotEmpty == true
              ? detail!.identities.join(' / ')
              : (detail?.identifyDesc ?? ''));
    final workText = detail == null
        ? ''
        : '${detail.albumCount} 专辑 · ${detail.trackCount} 歌曲 · ${detail.mvCount} MV';

    final infoRows = <(String, String)>[
      ('艺人名', name),
      if (transNames.isNotEmpty) ('译名', transNames.join(' / ')),
      if (foreignName.isNotEmpty) ('外文名', foreignName),
      if (aliases.isNotEmpty) ('别名', aliases.join(' / ')),
      if (identityText.isNotEmpty) ('音乐身份', identityText),
      if (tags.isNotEmpty) ('入驻标签', tags.join(' / ')),
      if ((detail?.area.trim() ?? '').isNotEmpty) ('地区', detail!.area.trim()),
      if ((detail?.birthday.trim() ?? '').isNotEmpty)
        ('生日', detail!.birthday.trim()),
      if ((detail?.debut.trim() ?? '').isNotEmpty)
        ('出道时间', detail!.debut.trim()),
      if (detail?.genres.isNotEmpty == true) ('流派', detail!.genres.join(' / ')),
      if ((detail?.instrument.trim() ?? '').isNotEmpty)
        ('擅长乐器', detail!.instrument.trim()),
      if (workText.isNotEmpty) ('作品', workText),
    ];

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '艺人百科'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppLayout.pageGutter,
          AppSpacing.md,
          AppLayout.pageGutter,
          AppSpacing.xxl + bottomInset,
        ),
        children: <Widget>[
          _WikiCard(
            scheme: scheme,
            child: Row(
              children: <Widget>[
                M3EShapeContainer.circle(
                  width: 88,
                  height: 88,
                  child: OnlineCover(
                    url: detail?.avatarUrl ?? detail?.coverUrl,
                    size: 88,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.headlineSmall.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (transNames.isNotEmpty ||
                          foreignName.isNotEmpty ||
                          aliases.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          [
                            ...transNames,
                            if (foreignName.isNotEmpty) foreignName,
                            ...aliases,
                          ].join(' / '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.typeScale.bodyMedium.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (tags.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xxs,
                          runSpacing: AppSpacing.xxs,
                          children: tags
                              .map(
                                (tag) => _WikiChip(label: tag, scheme: scheme),
                              )
                              .toList(growable: false),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (infoRows.isNotEmpty)
            _WikiCard(
              scheme: scheme,
              title: '基本信息',
              child: Column(
                children: <Widget>[
                  for (var index = 0; index < infoRows.length; index++) ...[
                    _InfoRow(
                      label: infoRows[index].$1,
                      value: infoRows[index].$2,
                      scheme: scheme,
                    ),
                    if (index < infoRows.length - 1)
                      Divider(
                        height: AppSpacing.md,
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                  ],
                ],
              ),
            ),
          if (wiki.briefDesc.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            _WikiCard(
              scheme: scheme,
              title: '艺人简介',
              child: Text(
                wiki.briefDesc.trim(),
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.55,
                ),
              ),
            ),
          ],
          for (final section in wiki.sections) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            _WikiCard(
              scheme: scheme,
              title: section.title,
              child: Text(
                section.text,
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.55,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class OnlineArtistPhotosPage extends StatefulWidget {
  const OnlineArtistPhotosPage({
    super.key,
    required this.artistName,
    required this.photos,
    this.initialIndex = 0,
  });

  final String artistName;
  final List<String> photos;
  final int initialIndex;

  @override
  State<OnlineArtistPhotosPage> createState() => _OnlineArtistPhotosPageState();
}

class _OnlineArtistPhotosPageState extends State<OnlineArtistPhotosPage> {
  late final PageController _controller;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialIndex.clamp(
      0,
      widget.photos.isEmpty ? 0 : widget.photos.length - 1,
    );
    _controller = PageController(initialPage: initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '${widget.artistName} 相册'),
      body: Column(
        children: <Widget>[
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.photos.length,
              itemBuilder: (BuildContext context, int index) {
                return Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Center(
                    child: LayoutBuilder(
                      builder:
                          (BuildContext context, BoxConstraints constraints) {
                            final size =
                                constraints.maxWidth < constraints.maxHeight
                                ? constraints.maxWidth
                                : constraints.maxHeight;
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadii.xl),
                              child: OnlineCover(
                                url: widget.photos[index],
                                size: size,
                                borderRadius: BorderRadius.zero,
                              ),
                            );
                          },
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 16 + bottomInset),
        ],
      ),
    );
  }
}

class _WikiCard extends StatelessWidget {
  const _WikiCard({required this.scheme, required this.child, this.title});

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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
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

class _WikiChip extends StatelessWidget {
  const _WikiChip({required this.label, required this.scheme});

  final String label;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadii.full),
      ),
      child: Text(
        label,
        style: M3ETheme.of(
          context,
        ).typeScale.labelSmall.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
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
