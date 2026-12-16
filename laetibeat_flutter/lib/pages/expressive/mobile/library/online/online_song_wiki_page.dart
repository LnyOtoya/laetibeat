import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:laetibeat/src/rust/api/online.dart' as rust_online;
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../features/online/online_provider.dart';
import '../../mobile_navigation.dart';
import '../../routes.dart';
import 'online_detail_pages.dart';
import 'online_sheet_page.dart';
import 'online_style_page.dart';
import 'online_widgets.dart';

class OnlineSongWikiPage extends ConsumerWidget {
  const OnlineSongWikiPage({super.key, required this.track});

  final rust.UiTrack track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = M3ETheme.of(context).colorScheme;
    final songId = onlinePlatformId(track);
    final wiki = ref.watch(onlineSongWikiProvider(songId));
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '歌曲百科'),
      body: wiki.when(
        loading: () => const Center(
          child: m3e_core.M3EContainedLoadingIndicator(width: 56, height: 56),
        ),
        error: (Object error, StackTrace stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '歌曲百科加载失败',
                  style: M3ETheme.of(context).typeScale.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text('$error', textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.md),
                M3EButton(
                  style: M3EButtonStyle.tonal,
                  onPressed: () =>
                      ref.invalidate(onlineSongWikiProvider(songId)),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        ),
        data: (OnlineSongWiki data) =>
            _WikiBody(track: track, wiki: data, scheme: scheme),
      ),
    );
  }
}

class _WikiBody extends StatelessWidget {
  const _WikiBody({
    required this.track,
    required this.wiki,
    required this.scheme,
  });

  final rust.UiTrack track;
  final OnlineSongWiki wiki;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    final title = wiki.title.isEmpty ? track.title : wiki.title;
    final subtitle = wiki.subtitle.isEmpty ? '' : wiki.subtitle;
    final artists = wiki.artists
        .map((item) => item.name)
        .where((name) => name.isNotEmpty)
        .join('、');
    final year = wiki.publishTime > 0
        ? DateTime.fromMillisecondsSinceEpoch(wiki.publishTime).year
        : 0;
    final duration = wiki.duration > 0
        ? _formatDuration(wiki.duration)
        : track.duration;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppLayout.pageGutter,
        AppSpacing.md,
        AppLayout.pageGutter,
        AppSpacing.xxl + bottomInset,
      ),
      children: <Widget>[
        _WikiHero(
          track: track,
          title: title,
          subtitle: subtitle,
          artists: artists.isEmpty ? track.artist : artists,
          language: wiki.language,
          year: year,
          duration: duration,
          scheme: scheme,
          theme: theme,
        ),
        if (!_hasExtendedWiki(wiki)) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: <Widget>[
                Icon(M3EIcons.info, size: 18, color: scheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '这首歌暂无扩展百科数据，当前仅显示基础信息。',
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (wiki.summary.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _WikiCard(
            title: '简介',
            scheme: scheme,
            theme: theme,
            child: Text(
              wiki.summary,
              style: theme.typeScale.bodyMedium.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.6,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        _WikiCard(
          title: '基本信息',
          scheme: scheme,
          theme: theme,
          child: Column(
            children: <Widget>[
              _InfoRow(
                label: '专辑',
                value: wiki.album.name.isEmpty ? track.album : wiki.album.name,
                onTap: wiki.album.id.isEmpty
                    ? null
                    : () => pushMobileRootPage(
                        context,
                        OnlineAlbumDetailPage(
                          album: rust_online.UiOnlineAlbum(
                            source: 'netease',
                            id: wiki.album.id,
                            name: wiki.album.name,
                            coverUrl: track.coverId,
                            trackCount: 0,
                            artist: artists.isEmpty ? track.artist : artists,
                          ),
                        ),
                        name: MobileRoutes.libraryAlbums,
                      ),
                theme: theme,
                scheme: scheme,
              ),
              if (wiki.releaseDate.isNotEmpty || wiki.publishTime > 0)
                _InfoRow(
                  label: '发行日期',
                  value: wiki.releaseDate.isNotEmpty
                      ? wiki.releaseDate
                      : _formatDate(wiki.publishTime),
                  theme: theme,
                  scheme: scheme,
                ),
              if (wiki.language.isNotEmpty)
                _InfoRow(
                  label: '语言',
                  value: wiki.language,
                  theme: theme,
                  scheme: scheme,
                ),
              if (wiki.releaseVersion.isNotEmpty)
                _InfoRow(
                  label: '发行版本',
                  value: wiki.releaseVersion,
                  theme: theme,
                  scheme: scheme,
                ),
              if (wiki.bpm.isNotEmpty)
                _InfoRow(
                  label: 'BPM',
                  value: wiki.bpm,
                  theme: theme,
                  scheme: scheme,
                ),
              if (wiki.instrument.isNotEmpty)
                _InfoRow(
                  label: '乐器',
                  value: wiki.instrument,
                  theme: theme,
                  scheme: scheme,
                ),
              _InfoRow(
                label: '时长',
                value: duration,
                theme: theme,
                scheme: scheme,
              ),
              if (wiki.mvIds.isNotEmpty)
                _InfoRow(
                  label: 'MV',
                  value: '${wiki.mvIds.length} 个',
                  theme: theme,
                  scheme: scheme,
                ),
            ],
          ),
        ),
        if (wiki.genres.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _WikiCard(
            title: '曲风',
            scheme: scheme,
            theme: theme,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final genre in wiki.genres)
                  _GenreChip(
                    genre: genre,
                    scheme: scheme,
                    theme: theme,
                    onTap: () => pushMobileRootPage(
                      context,
                      OnlineStylePage(tagId: genre.id, tagName: genre.text),
                      name: MobileRoutes.libraryArtists,
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (wiki.entertainments.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _WikiCard(
            title: '影综',
            scheme: scheme,
            theme: theme,
            child: Column(
              children: <Widget>[
                for (final item in wiki.entertainments)
                  _EntertainmentRow(item: item, scheme: scheme, theme: theme),
              ],
            ),
          ),
        ],
        if (wiki.sheets.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _WikiCard(
            title: '乐器与乐谱',
            scheme: scheme,
            theme: theme,
            child: Column(
              children: <Widget>[
                for (final sheet in wiki.sheets)
                  _SheetRow(
                    sheet: sheet,
                    scheme: scheme,
                    theme: theme,
                    onTap: () => pushMobileRootPage(
                      context,
                      OnlineSheetPreviewPage(
                        sheetId: '${sheet.id}',
                        title: sheet.name,
                      ),
                      name: MobileRoutes.libraryArtists,
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (_hasCredits(wiki)) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _WikiCard(
            title: '创作人员',
            scheme: scheme,
            theme: theme,
            child: Column(
              children: <Widget>[
                _CreditRow(
                  label: '作词',
                  people: wiki.lyricists,
                  theme: theme,
                  scheme: scheme,
                ),
                _CreditRow(
                  label: '作曲',
                  people: wiki.composers,
                  theme: theme,
                  scheme: scheme,
                ),
                _CreditRow(
                  label: '编曲',
                  people: wiki.arrangers,
                  theme: theme,
                  scheme: scheme,
                ),
              ],
            ),
          ),
        ],
        if (wiki.tags.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _WikiCard(
            title: '歌曲标签',
            scheme: scheme,
            theme: theme,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final tag in wiki.tags)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      tag,
                      style: theme.typeScale.labelMedium.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  bool _hasExtendedWiki(OnlineSongWiki wiki) =>
      wiki.summary.isNotEmpty ||
      wiki.genres.isNotEmpty ||
      wiki.bpm.isNotEmpty ||
      wiki.instrument.isNotEmpty ||
      wiki.entertainments.isNotEmpty ||
      wiki.sheets.isNotEmpty;

  bool _hasCredits(OnlineSongWiki wiki) =>
      wiki.lyricists.isNotEmpty ||
      wiki.composers.isNotEmpty ||
      wiki.arrangers.isNotEmpty;

  String _formatDate(int millis) {
    final date = DateTime.fromMillisecondsSinceEpoch(millis);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _formatDuration(int milliseconds) {
    final totalSeconds = milliseconds ~/ 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

class _GenreChip extends StatelessWidget {
  const _GenreChip({
    required this.genre,
    required this.scheme,
    required this.theme,
    required this.onTap,
  });

  final OnlineWikiMeta genre;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              genre.text,
              style: theme.typeScale.labelMedium.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              M3EIcons.chevron_right,
              size: 15,
              color: scheme.onSecondaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}

class _EntertainmentRow extends StatelessWidget {
  const _EntertainmentRow({
    required this.item,
    required this.scheme,
    required this.theme,
  });

  final OnlineWikiEntertainment item;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          OnlineCover(
            url: item.imageUrl,
            size: 52,
            borderRadius: BorderRadius.circular(14),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.title,
                  style: theme.typeScale.bodyMedium.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [
                    item.type,
                    item.resourceType,
                  ].where((value) => value.isNotEmpty).join(' · '),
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

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.sheet,
    required this.scheme,
    required this.theme,
    required this.onTap,
  });

  final OnlineWikiSheet sheet;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final instruments = sheet.instruments
        .map((item) => item.name)
        .where((name) => name.isNotEmpty)
        .join(' / ');
    final detail = <String>[
      if (instruments.isNotEmpty) instruments,
      if (sheet.bpm > 0) 'BPM ${sheet.bpm}',
      if (sheet.difficulty.isNotEmpty) sheet.difficulty,
      if (sheet.totalPageSize > 0) '${sheet.totalPageSize} 页',
    ].join(' · ');
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            OnlineCover(
              url: sheet.coverUrl,
              size: 52,
              borderRadius: BorderRadius.circular(12),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    sheet.name,
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              M3EIcons.chevron_right,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _WikiHero extends StatelessWidget {
  const _WikiHero({
    required this.track,
    required this.title,
    required this.subtitle,
    required this.artists,
    required this.language,
    required this.year,
    required this.duration,
    required this.scheme,
    required this.theme,
  });

  final rust.UiTrack track;
  final String title;
  final String subtitle;
  final String artists;
  final String language;
  final int year;
  final String duration;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          OnlineCover(
            url: track.coverId,
            size: 96,
            borderRadius: BorderRadius.circular(24),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: theme.typeScale.headlineSmall.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (subtitle.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onPrimaryContainer.withValues(alpha: 0.65),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(
                  artists,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.bodyMedium.copyWith(
                    color: scheme.onPrimaryContainer.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    if (language.isNotEmpty)
                      _HeroChip(text: language, scheme: scheme, theme: theme),
                    if (year > 0)
                      _HeroChip(text: '$year', scheme: scheme, theme: theme),
                    _HeroChip(text: duration, scheme: scheme, theme: theme),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({
    required this.text,
    required this.scheme,
    required this.theme,
  });

  final String text;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.onPrimaryContainer.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: theme.typeScale.labelSmall.copyWith(
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _WikiCard extends StatelessWidget {
  const _WikiCard({
    required this.title,
    required this.child,
    required this.scheme,
    required this.theme,
  });

  final String title;
  final Widget child;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: theme.typeScale.titleMedium.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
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
    required this.theme,
    this.onTap,
  });

  final String label;
  final String value;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: theme.typeScale.bodySmall.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.typeScale.bodyMedium.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ),
          if (onTap != null)
            Icon(
              M3EIcons.chevron_right,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
        ],
      ),
    );
    if (onTap == null) return row;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: row,
    );
  }
}

class _CreditRow extends StatelessWidget {
  const _CreditRow({
    required this.label,
    required this.people,
    required this.scheme,
    required this.theme,
  });

  final String label;
  final List<OnlineWikiPerson> people;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) return const SizedBox.shrink();
    return _InfoRow(
      label: label,
      value: people
          .map((item) => item.name)
          .where((name) => name.isNotEmpty)
          .join('、'),
      scheme: scheme,
      theme: theme,
    );
  }
}
