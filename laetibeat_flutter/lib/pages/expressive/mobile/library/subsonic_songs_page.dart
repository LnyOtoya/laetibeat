import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../skins/expressive/design/design.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../src/rust/api/simple.dart' as rust;
import '../../../../src/rust/api/subsonic.dart' as rust_subsonic;
import '../../../../features/player/cover_provider.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/library/remote_browser_provider.dart';
import '../../../../features/library/subsonic_provider.dart';

/// Subsonic 私服音乐页，视觉对齐网易云「我喜欢的音乐」。
class SubsonicSongsPage extends ConsumerStatefulWidget {
  const SubsonicSongsPage({super.key});

  @override
  ConsumerState<SubsonicSongsPage> createState() => _SubsonicSongsPageState();
}

class _SubsonicSongsPageState extends ConsumerState<SubsonicSongsPage> {
  static const int _pageSize = 20;

  final ScrollController _scrollController = ScrollController();
  int _visibleCount = _pageSize;
  bool _showTitle = false;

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
    final showTitle = _scrollController.offset > 140;
    if (showTitle != _showTitle) {
      setState(() => _showTitle = showTitle);
    }
    if (_scrollController.position.extentAfter > 500) return;
    final current = _visibleCount;
    setState(() => _visibleCount = current + _pageSize);
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final servers =
        ref.watch(subsonicServersProvider).value ??
        const <SubsonicServerConfig>[];
    final server = servers.isEmpty ? null : servers.first;
    final configuredUsername = server?.username?.trim() ?? '';
    final userName = configuredUsername.isEmpty
        ? null
        : ref.watch(
            remoteUserNameProvider((
              sourceId: server!.id,
              username: configuredUsername,
            )),
          );
    final displayName = userName?.value?.trim().isNotEmpty == true
        ? userName!.value!.trim()
        : configuredUsername;
    final tracksAsync = server == null
        ? null
        : ref.watch(remoteAllTracksProvider(server.id));

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLow,
      extendBodyBehindAppBar: true,
      appBar: AppPageBar.detail(
        title: '私服歌曲',
        backgroundColor: scheme.surfaceContainerLow,
        titleVisible: _showTitle,
      ),
      body: server == null
          ? Center(child: Text(l10n.configureSubsonicFirst))
          : tracksAsync!.when(
              loading: () => const Center(
                child: M3ELoadingIndicator(
                  variant: M3ELoadingIndicatorVariant.contained,
                ),
              ),
              error: (Object error, StackTrace stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    '${l10n.loadRemoteSongsFailed}\n$error',
                    textAlign: TextAlign.center,
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ),
              ),
              data: (List<rust_subsonic.UiRemoteTrack> remoteTracks) {
                final tracks = remoteTracks
                    .map((track) => remoteTrackToUiTrack(track, server.id))
                    .toList(growable: false);
                final visibleTracks = tracks
                    .take(_visibleCount)
                    .toList(growable: false);
                return m3e_core.M3EPullToRefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(remoteAllTracksProvider(server.id));
                    ref.invalidate(remoteAllAlbumsProvider(server.id));
                    await ref.read(remoteAllTracksProvider(server.id).future);
                    if (mounted) {
                      setState(() {
                        _visibleCount = _pageSize;
                        _showTitle = false;
                      });
                    }
                  },
                  onError: (Object error, StackTrace stack) {
                    M3ESnackbar.show(context, message: '刷新失败：$error');
                  },
                  style: m3e_core.M3EPullToRefreshStyle(
                    containerColor: scheme.surfaceContainerHigh,
                    indicatorColor: scheme.primary,
                  ),
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: <Widget>[
                      SliverToBoxAdapter(
                        child: _LikedHeader(
                          title: '私服歌曲',
                          userName: displayName.isEmpty ? null : displayName,
                          trackCount: tracks.length,
                          theme: theme,
                          scheme: scheme,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: _LikedTrackList(
                          tracks: visibleTracks,
                          onPlay: (int index) {
                            if (tracks.isEmpty) return;
                            ref
                                .read(playerProvider.notifier)
                                .load(tracks, index, source: server.name);
                          },
                          theme: theme,
                          scheme: scheme,
                        ),
                      ),
                      if (visibleTracks.length < tracks.length)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: AppSpacing.lg,
                            ),
                            child: Center(
                              child: M3ELoadingIndicator(
                                variant: M3ELoadingIndicatorVariant.contained,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 40 + MediaQuery.paddingOf(context).bottom,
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

class _LikedHeader extends StatelessWidget {
  const _LikedHeader({
    required this.title,
    required this.trackCount,
    required this.theme,
    required this.scheme,
    this.userName,
  });

  final String title;
  final String? userName;
  final int trackCount;
  final M3EThemeData theme;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        MediaQuery.paddingOf(context).top + kToolbarHeight + AppSpacing.md,
        AppLayout.pageGutter,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          M3EShapeContainer.cookie12Sided(
            width: 88,
            height: 88,
            color: scheme.primary,
            child: Icon(M3EIcons.favorite, size: 44, color: scheme.onPrimary),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.typeScale.headlineLarge.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (userName != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              userName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.typeScale.titleSmall.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.librarySongsCount(trackCount),
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _LikedTrackList extends StatelessWidget {
  const _LikedTrackList({
    required this.tracks,
    required this.onPlay,
    required this.theme,
    required this.scheme,
  });

  final List<rust.UiTrack> tracks;
  final ValueChanged<int> onPlay;
  final M3EThemeData theme;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    if (tracks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(child: Text('暂无歌曲')),
      );
    }
    return Column(
      children: <Widget>[
        for (var index = 0; index < tracks.length; index++)
          m3e_core.M3EDismissibleCardColumn(
            itemCount: 1,
            onTap: (_) => onPlay(index),
            onDismiss: (_, _) async => false,
            style: m3e_core.M3EDismissibleCardStyle(
              direction: DismissDirection.none,
              color: scheme.surfaceContainerHigh,
              gap: 1,
              outerRadius: 20,
              innerRadius: 20,
              elevation: 0,
              padding: EdgeInsets.zero,
              margin: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 1,
              ),
              autoExecutePrimaryOnFullSwipe: false,
            ),
            itemBuilder: (BuildContext context, int _) => _LikedTrackRow(
              track: tracks[index],
              theme: theme,
              scheme: scheme,
            ),
          ),
      ],
    );
  }
}

class _LikedTrackRow extends ConsumerWidget {
  const _LikedTrackRow({
    required this.track,
    required this.theme,
    required this.scheme,
  });

  final rust.UiTrack track;
  final M3EThemeData theme;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(trackCoverProvider(track)).value;
    final hasArt = bytes != null && bytes.isNotEmpty;
    return m3e_core.M3EListItem(
      minHeight: 60,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox.square(
          dimension: 52,
          child: hasArt
              ? Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true)
              : ColoredBox(
                  color: scheme.surfaceContainerHighest,
                  child: Icon(
                    M3EIcons.music_note,
                    size: 22,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
        ),
      ),
      headline: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.typeScale.bodyMedium.copyWith(color: scheme.onSurface),
      ),
      supportingText: Text(
        track.artist,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.typeScale.bodySmall.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
