import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_mode.dart';
import '../../../../skins/expressive/design/design.dart';
import '../../../../features/player/player_provider.dart';
import '../../../../features/online/online_provider.dart';
import '../mobile_navigation.dart';
import '../library/online/online_artist_page.dart';
import '../library/online/online_widgets.dart';
import '../routes.dart';
import '../../../../features/stats/local_listen_footprint_provider.dart';

enum _ListenPeriod { week, month, year }

class OnlineListenFootprintPage extends ConsumerStatefulWidget {
  const OnlineListenFootprintPage({super.key});

  @override
  ConsumerState<OnlineListenFootprintPage> createState() =>
      _OnlineListenFootprintPageState();
}

class _OnlineListenFootprintPageState
    extends ConsumerState<OnlineListenFootprintPage> {
  _ListenPeriod _period = _ListenPeriod.week;
  late DateTime _anchor;
  int? _selectedYear;
  Timer? _rolloverTimer;

  /// 用户是否停留在最新周期；跨天时只有最新周期会跟随日期更新。
  bool _followingLatest = true;

  @override
  void initState() {
    super.initState();
    _anchor = DateTime.now();
    _scheduleRollover();
  }

  @override
  void dispose() {
    _rolloverTimer?.cancel();
    super.dispose();
  }

  void _scheduleRollover() {
    _rolloverTimer?.cancel();
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final delay = nextMidnight.difference(now);
    _rolloverTimer = Timer(
      delay.isNegative ? const Duration(seconds: 1) : delay,
      _handleRollover,
    );
  }

  void _handleRollover() {
    if (!mounted) return;
    if (_followingLatest) {
      setState(() {
        _anchor = DateTime.now();
      });
      if (_period != _ListenPeriod.year) {
        ref.invalidate(localListenFootprintProvider(_range));
      }
    }
    _scheduleRollover();
  }

  DateTime get _latestAnchor => DateTime.now();

  DateTime _weekStart(DateTime value) {
    final day = DateTime(value.year, value.month, value.day);
    return day.subtract(Duration(days: day.weekday % 7));
  }

  DateTime _monthStart(DateTime value) => DateTime(value.year, value.month, 1);

  DateTime get _start {
    if (_period == _ListenPeriod.week) return _weekStart(_anchor);
    if (_period == _ListenPeriod.month) return _monthStart(_anchor);
    return DateTime(_anchor.year, 1, 1);
  }

  DateTime get _end {
    if (_period == _ListenPeriod.week) {
      return _start
          .add(const Duration(days: 7))
          .subtract(const Duration(milliseconds: 1));
    }
    if (_period == _ListenPeriod.month) {
      return DateTime(
        _anchor.year,
        _anchor.month + 1,
        1,
      ).subtract(const Duration(milliseconds: 1));
    }
    return DateTime(_anchor.year, 12, 31, 23, 59, 59, 999);
  }

  bool get _isLatest {
    if (_period == _ListenPeriod.week) {
      return _weekStart(_anchor) == _weekStart(_latestAnchor);
    }
    if (_period == _ListenPeriod.month) {
      return _monthStart(_anchor) == _monthStart(_latestAnchor);
    }
    return true;
  }

  DateTime get _queryEnd {
    if (_period == _ListenPeriod.week) {
      return _start.add(const Duration(days: 7));
    }
    if (_period == _ListenPeriod.month) {
      return DateTime(_anchor.year, _anchor.month + 1, 1);
    }
    return DateTime(_anchor.year + 1, 1, 1);
  }

  String get _source => ref.read(appModeProvider).hostId ?? 'netease';

  bool get _isQq => _source == 'qq';

  LocalListenRange get _range =>
      (source: _source, start: _start, end: _queryEnd);

  void _move(int direction) {
    setState(() {
      if (_period == _ListenPeriod.week) {
        _anchor = _anchor.add(Duration(days: 7 * direction));
      } else {
        _anchor = DateTime(_anchor.year, _anchor.month + direction, 1);
      }
      final now = DateTime.now();
      if (_anchor.isAfter(now)) _anchor = now;
      _followingLatest = _isLatest;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final isQq = ref.watch(appModeProvider) == AppMode.qq;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '听歌足迹'),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: M3EButtonGroup(
              type: M3EButtonGroupType.connected,
              shape: M3EButtonShape.round,
              size: M3EButtonSize.md,
              style: M3EButtonStyle.filled,
              selectedIndex: _period.index,
              onSelectedIndexChanged: (int? index) {
                if (index == null) return;
                final next = _ListenPeriod.values[index];
                setState(() {
                  _period = next;
                  _anchor = DateTime.now();
                  _followingLatest = true;
                });
              },
              actions: <M3EButtonGroupAction>[
                const M3EButtonGroupAction(label: Text('本周')),
                const M3EButtonGroupAction(label: Text('本月')),
                if (!isQq) const M3EButtonGroupAction(label: Text('年度')),
              ],
            ),
          ),
          if (_period != _ListenPeriod.year)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  children: <Widget>[
                    M3EIconButton(
                      variant: M3EIconButtonVariant.standard,
                      size: M3EIconButtonSize.sm,
                      icon: const Icon(M3EIcons.chevron_left),
                      tooltip: '上一周期',
                      onPressed: () => _move(-1),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          _rangeLabel(),
                          style: theme.typeScale.titleSmall.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    M3EIconButton(
                      variant: M3EIconButtonVariant.standard,
                      size: M3EIconButtonSize.sm,
                      icon: const Icon(M3EIcons.chevron_right),
                      tooltip: '下一周期',
                      onPressed: _isLatest ? null : () => _move(1),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: _period == _ListenPeriod.year
                ? _buildYear(theme, scheme, bottomInset)
                : _buildPeriod(theme, scheme, bottomInset),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriod(
    M3EThemeData theme,
    M3EColorScheme scheme,
    double bottomInset,
  ) {
    final range = _range;
    final async = ref.watch(localListenFootprintProvider(range));
    return async.when(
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
        title: '听歌足迹加载失败',
        message: '$error',
        icon: M3EIcons.error,
        action: M3EButton(
          style: M3EButtonStyle.tonal,
          onPressed: () => ref.invalidate(localListenFootprintProvider(range)),
          child: const Text('重试'),
        ),
      ),
      data: (LocalListenFootprint footprint) {
        final data = footprint.snapshot;
        if (footprint.isEmpty) {
          return AppEmptyState(
            title: '这段时间还没有本机听歌记录',
            message: _isQq ? '播放 QQ 音乐歌曲后会出现在这里' : '播放网易云歌曲后会出现在这里',
            icon: M3EIcons.bar_chart,
          );
        }
        return m3e_core.M3EPullToRefreshIndicator(
          onRefresh: () async {
            ref.invalidate(localListenFootprintProvider(range));
            await ref.read(localListenFootprintProvider(range).future);
          },
          style: m3e_core.M3EPullToRefreshStyle(
            containerColor: scheme.surfaceContainerHigh,
            indicatorColor: scheme.primary,
          ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset),
            children: <Widget>[
              _ListenHero(
                label: _period == _ListenPeriod.week
                    ? '本周听歌时长'
                    : '${_anchor.month}月收听时长',
                duration: data.playDuration,
                listenDays: data.listenDays,
                songCount: data.songCount,
                redCount: data.redCount,
                scheme: scheme,
                theme: theme,
                collecting: false,
                statusText: '本机统计 · 含洛雪后备',
              ),
              if (_period == _ListenPeriod.week) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _ListenChartCard(
                  data: _weekDaily(data.daily),
                  scheme: scheme,
                  theme: theme,
                ),
              ],
              if (_period == _ListenPeriod.month) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _MonthCalendar(
                  month: _start,
                  daily: data.daily,
                  scheme: scheme,
                  theme: theme,
                ),
              ],
              if (footprint.topTracks.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _LocalListenTracksCard(
                  title: _period == _ListenPeriod.week ? '本周常听' : '本月常听',
                  tracks: footprint.topTracks,
                  scheme: scheme,
                  theme: theme,
                  onTrackTap: (index) =>
                      _playLocalTracks(footprint.topTracks, index),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  List<OnlineListenDaily> _weekDaily(List<OnlineListenDaily> daily) {
    final durations = <String, int>{
      for (final item in daily) item.period: item.duration,
    };
    return <OnlineListenDaily>[
      for (var index = 0; index < 7; index++)
        OnlineListenDaily(
          period: _formatDateKey(_start.add(Duration(days: index))),
          duration:
              durations[_formatDateKey(_start.add(Duration(days: index)))] ?? 0,
          podcastDuration: 0,
          audiobookDuration: 0,
          reachLimit: false,
        ),
    ];
  }

  String _formatDateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  void _playLocalTracks(List<LocalListenTrack> tracks, int startIndex) {
    final source = _source;
    final playable = tracks.where((track) => track.trackId.isNotEmpty).toList();
    if (playable.isEmpty) return;
    final queue = <rust.UiTrack>[
      for (final track in playable) _localTrackToUiTrack(track, source),
    ];
    final selectedId = tracks[startIndex].trackId;
    final index = queue.indexWhere(
      (track) => track.id == '$source:$selectedId',
    );
    ref
        .read(playerProvider.notifier)
        .load(
          queue,
          index < 0 ? 0 : index,
          source: _period == _ListenPeriod.week ? '本周常听' : '本月常听',
        );
  }

  rust.UiTrack _localTrackToUiTrack(LocalListenTrack track, String source) {
    final seconds = (track.durationMs / 1000).round();
    final duration =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    final platformId = track.trackId;
    return rust.UiTrack(
      id: '$source:$platformId',
      title: track.title,
      artist: track.artist,
      album: track.album,
      albumArtist: track.artist,
      albumId: track.albumId,
      artistId: track.artistId,
      duration: duration,
      durationSeconds: BigInt.from(seconds),
      path: '',
      source: source,
      sourceId: source,
      coverId: track.coverUrl.isEmpty ? null : track.coverUrl,
      sourceExtraJson: jsonEncode(<String, String>{
        'platformId': platformId,
        'songId': platformId,
        if (source == 'qq') 'songmid': platformId,
      }),
    );
  }

  Widget _buildYear(
    M3EThemeData theme,
    M3EColorScheme scheme,
    double bottomInset,
  ) {
    final async = ref.watch(onlineListenYearProvider);
    return async.when(
      loading: () => const Center(
        child: m3e_core.M3EContainedLoadingIndicator(width: 56, height: 56),
      ),
      error: (Object error, StackTrace stack) => AppEmptyState(
        title: '年度听歌足迹加载失败',
        message: '$error',
        icon: M3EIcons.error,
        action: M3EButton(
          style: M3EButtonStyle.tonal,
          onPressed: () => ref.invalidate(onlineListenYearProvider),
          child: const Text('重试'),
        ),
      ),
      data: (OnlineListenYearReport report) {
        if (report.years.isEmpty) {
          return const AppEmptyState(
            title: '还没有年度听歌记录',
            message: '使用网易云听歌后会显示在这里',
            icon: M3EIcons.bar_chart,
          );
        }
        int? latestReportYear;
        for (final item in report.years) {
          if (item.year <= 2024) {
            latestReportYear = item.year;
            break;
          }
        }
        final defaultYear = latestReportYear ?? report.years.first.year;
        final selectedYear =
            _selectedYear != null &&
                report.years.any(
                  (OnlineListenYearItem item) => item.year == _selectedYear,
                )
            ? _selectedYear!
            : defaultYear;
        final selected = report.years.firstWhere(
          (OnlineListenYearItem item) => item.year == selectedYear,
        );
        final details = selectedYear <= 2024
            ? ref.watch(onlineAnnualReportProvider(selectedYear))
            : null;
        final detailsWidget = details != null
            ? details.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Center(
                    child: m3e_core.M3EContainedLoadingIndicator(
                      width: 44,
                      height: 44,
                    ),
                  ),
                ),
                error: (Object error, StackTrace stack) => _AnnualNotice(
                  text: '$selectedYear 年度报告详情加载失败',
                  scheme: scheme,
                  theme: theme,
                ),
                data: (Map<String, dynamic> data) =>
                    _AnnualDetails(data: data, scheme: scheme, theme: theme),
              )
            : _AnnualNotice(
                text: '$selectedYear 年度报告暂未开放',
                scheme: scheme,
                theme: theme,
              );
        return ListView(
          padding: EdgeInsets.only(top: 8, bottom: 24 + bottomInset),
          children: <Widget>[
            _YearSelector(
              years: report.years,
              selectedYear: selectedYear,
              scheme: scheme,
              theme: theme,
              onSelected: (int year) => setState(() => _selectedYear = year),
            ),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _AnnualHero(
                year: selectedYear,
                playNum: selected.playNum,
                playDuration: selected.playDuration,
                scheme: scheme,
                theme: theme,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: detailsWidget,
            ),
          ],
        );
      },
    );
  }

  String _rangeLabel() {
    if (_period == _ListenPeriod.month) {
      return '${_anchor.year}年${_anchor.month}月';
    }
    return _formatRange(_start, _end);
  }

  String _formatRange(DateTime start, DateTime end) {
    return '${start.month}月${start.day}日 - ${end.month}月${end.day}日';
  }
}

class _YearSelector extends StatelessWidget {
  const _YearSelector({
    required this.years,
    required this.selectedYear,
    required this.scheme,
    required this.theme,
    required this.onSelected,
  });

  final List<OnlineListenYearItem> years;
  final int selectedYear;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: <Widget>[
          for (final item in years)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: M3EButton(
                style: item.year == selectedYear
                    ? M3EButtonStyle.filled
                    : M3EButtonStyle.tonal,
                size: M3EButtonSize.sm,
                onPressed: () => onSelected(item.year),
                child: Text('${item.year}'),
              ),
            ),
        ],
      ),
    );
  }
}

class _AnnualHero extends StatelessWidget {
  const _AnnualHero({
    required this.year,
    required this.playNum,
    required this.playDuration,
    required this.scheme,
    required this.theme,
  });

  final int year;
  final int playNum;
  final int playDuration;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final hours = playDuration ~/ 3600;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '$year 年度听歌',
            style: theme.typeScale.labelLarge.copyWith(
              color: scheme.onPrimaryContainer.withValues(alpha: 0.75),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '$playNum 首',
            style: theme.typeScale.displaySmall.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '听歌总数',
            style: theme.typeScale.bodySmall.copyWith(
              color: scheme.onPrimaryContainer.withValues(alpha: 0.68),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            '$hours 小时',
            style: theme.typeScale.headlineMedium.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '收听时长',
            style: theme.typeScale.bodySmall.copyWith(
              color: scheme.onPrimaryContainer.withValues(alpha: 0.68),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnnualDetails extends ConsumerWidget {
  const _AnnualDetails({
    required this.data,
    required this.scheme,
    required this.theme,
  });

  final Map<String, dynamic> data;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  void _playAnnualSong(WidgetRef ref, _AnnualSongInfo song) {
    final track = rust.UiTrack(
      id: song.id,
      title: song.name,
      artist: song.artist,
      album: '',
      albumArtist: song.artist,
      albumId: '',
      artistId: '',
      duration: '0:00',
      durationSeconds: BigInt.zero,
      path: '',
      source: 'netease',
      sourceId: 'netease',
      coverId: song.coverUrl,
    );
    ref
        .read(playerProvider.notifier)
        .load(<rust.UiTrack>[track], 0, source: '网易云音乐');
  }

  void _openAnnualArtist(BuildContext context, _AnnualArtistInfo artist) {
    pushMobileRootPage(
      context,
      OnlineArtistDetailPage(
        artistId: artist.id,
        fallbackName: artist.name,
        fallbackCover: artist.coverUrl,
      ),
      name: MobileRoutes.libraryArtists,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = _annualSong(data);
    final artist = _annualArtist(data);
    final genres = _annualGenres(data);
    final keyword = _annualKeyword(data);
    final topSongs = _annualTopSongs(data);
    final months = _annualMonths(data);
    final seasons = _annualSeasons(data);
    final album = _annualAlbum(data);
    final loop = _annualLoopSong(data);
    final late = _annualLateSong(data);
    final newArtists = _annualNewArtists(data);
    if (song == null &&
        artist == null &&
        genres.isEmpty &&
        keyword == null &&
        topSongs.isEmpty &&
        months.isEmpty &&
        seasons.isEmpty &&
        album == null &&
        loop == null &&
        late == null &&
        newArtists.isEmpty) {
      return _AnnualNotice(text: '该年份暂无年度报告详情', scheme: scheme, theme: theme);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (song != null)
          _AnnualInfoCard(
            title: '年度歌曲',
            scheme: scheme,
            theme: theme,
            child: GestureDetector(
              onTap: song.id.isEmpty ? null : () => _playAnnualSong(ref, song),
              child: Row(
                children: <Widget>[
                  OnlineCover(
                    url: song.coverUrl,
                    size: 56,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          song.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.typeScale.titleMedium.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          song.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.typeScale.bodySmall.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (song.playCount > 0)
                    Text(
                      '${song.playCount} 次',
                      style: theme.typeScale.labelMedium.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (artist != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '年度歌手',
            scheme: scheme,
            theme: theme,
            child: GestureDetector(
              onTap: artist.id.isEmpty
                  ? null
                  : () => _openAnnualArtist(context, artist),
              child: Row(
                children: <Widget>[
                  OnlineCover(
                    url: artist.coverUrl,
                    size: 56,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      artist.name,
                      style: theme.typeScale.titleMedium.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (artist.playCount > 0)
                    Text(
                      '${artist.playCount} 次',
                      style: theme.typeScale.labelMedium.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        if (newArtists.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '年度新发现',
            scheme: scheme,
            theme: theme,
            child: SizedBox(
              height: 86,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: newArtists.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.md),
                itemBuilder: (BuildContext context, int index) {
                  final item = newArtists[index];
                  return SizedBox(
                    width: 62,
                    child: Column(
                      children: <Widget>[
                        OnlineCover(
                          url: item.coverUrl,
                          size: 52,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.typeScale.labelSmall.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
        if (topSongs.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '年度 Top 10',
            scheme: scheme,
            theme: theme,
            child: Column(
              children: <Widget>[
                for (var index = 0; index < topSongs.length; index++)
                  _AnnualTrackRow(
                    song: topSongs[index],
                    leadingLabel: '${index + 1}',
                    scheme: scheme,
                    theme: theme,
                    onTap: topSongs[index].id.isEmpty
                        ? null
                        : () => _playAnnualSong(ref, topSongs[index]),
                  ),
              ],
            ),
          ),
        ],
        if (months.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '月度听歌',
            scheme: scheme,
            theme: theme,
            child: _AnnualMonthChart(
              months: months,
              scheme: scheme,
              theme: theme,
            ),
          ),
        ],
        if (seasons.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '四季歌曲',
            scheme: scheme,
            theme: theme,
            child: Column(
              children: <Widget>[
                for (final season in seasons)
                  _AnnualTrackRow(
                    song: season.song,
                    leadingLabel: season.label,
                    scheme: scheme,
                    theme: theme,
                    onTap: season.song.id.isEmpty
                        ? null
                        : () => _playAnnualSong(ref, season.song),
                  ),
              ],
            ),
          ),
        ],
        if (album != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '年度专辑',
            scheme: scheme,
            theme: theme,
            child: Row(
              children: <Widget>[
                OnlineCover(
                  url: album.coverUrl,
                  size: 56,
                  borderRadius: BorderRadius.circular(14),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        album.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.typeScale.titleMedium.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        album.artist,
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
          ),
        ],
        if (loop != null || late != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '年度循环',
            scheme: scheme,
            theme: theme,
            child: Column(
              children: <Widget>[
                if (loop != null)
                  _AnnualTrackRow(
                    song: loop,
                    leadingLabel: '循环',
                    scheme: scheme,
                    theme: theme,
                    onTap: loop.id.isEmpty
                        ? null
                        : () => _playAnnualSong(ref, loop),
                  ),
                if (late != null)
                  _AnnualTrackRow(
                    song: late,
                    leadingLabel: '深夜',
                    scheme: scheme,
                    theme: theme,
                    onTap: late.id.isEmpty
                        ? null
                        : () => _playAnnualSong(ref, late),
                  ),
              ],
            ),
          ),
        ],
        if (genres.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '年度曲风',
            scheme: scheme,
            theme: theme,
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final genre in genres)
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
                      genre,
                      style: theme.typeScale.labelMedium.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (keyword != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _AnnualInfoCard(
            title: '年度关键词',
            scheme: scheme,
            theme: theme,
            child: Text(
              keyword,
              style: theme.typeScale.headlineSmall.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _AnnualTrackRow extends StatelessWidget {
  const _AnnualTrackRow({
    required this.song,
    required this.leadingLabel,
    required this.scheme,
    required this.theme,
    this.onTap,
  });

  final _AnnualSongInfo song;
  final String leadingLabel;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 26,
              child: Text(
                leadingLabel,
                textAlign: TextAlign.center,
                style: theme.typeScale.labelSmall.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            OnlineCover(
              url: song.coverUrl,
              size: 44,
              borderRadius: BorderRadius.circular(12),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    song.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    song.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (song.playCount > 0)
              Text(
                '${song.playCount} 次',
                style: theme.typeScale.labelSmall.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AnnualMonthChart extends StatelessWidget {
  const _AnnualMonthChart({
    required this.months,
    required this.scheme,
    required this.theme,
  });

  final Map<int, int> months;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final maxValue = months.values.fold<int>(
      0,
      (max, value) => value > max ? value : max,
    );
    return SizedBox(
      height: 112,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var month = 1; month <= 12; month++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  children: <Widget>[
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          widthFactor: 0.62,
                          heightFactor: maxValue == 0
                              ? 0
                              : ((months[month] ?? 0) / maxValue).clamp(
                                  0.02,
                                  1,
                                ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$month',
                      style: theme.typeScale.labelSmall.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AnnualSeasonInfo {
  const _AnnualSeasonInfo({required this.label, required this.song});

  final String label;
  final _AnnualSongInfo song;
}

class _AnnualAlbumInfo {
  const _AnnualAlbumInfo({
    required this.name,
    required this.artist,
    required this.coverUrl,
  });

  final String name;
  final String artist;
  final String? coverUrl;
}

class _AnnualNewArtist {
  const _AnnualNewArtist({required this.name, required this.coverUrl});

  final String name;
  final String? coverUrl;
}

class _AnnualInfoCard extends StatelessWidget {
  const _AnnualInfoCard({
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
            style: theme.typeScale.labelLarge.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}

class _AnnualNotice extends StatelessWidget {
  const _AnnualNotice({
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
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: <Widget>[
          Icon(M3EIcons.info, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: theme.typeScale.bodyMedium.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnnualSongInfo {
  const _AnnualSongInfo({
    required this.id,
    required this.name,
    required this.artist,
    required this.coverUrl,
    required this.playCount,
  });

  final String id;
  final String name;
  final String artist;
  final String? coverUrl;
  final int playCount;
}

class _AnnualArtistInfo {
  const _AnnualArtistInfo({
    required this.id,
    required this.name,
    required this.coverUrl,
    required this.playCount,
  });

  final String id;
  final String name;
  final String? coverUrl;
  final int playCount;
}

Map<String, dynamic>? _annualMap(dynamic value) {
  return value is Map ? Map<String, dynamic>.from(value) : null;
}

List<Map<String, dynamic>> _annualMapList(dynamic value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map((Map item) => Map<String, dynamic>.from(item))
      .toList(growable: false);
}

String? _annualText(dynamic value) {
  if (value is List) {
    final names = value
        .map((item) => item?.toString().trim() ?? '')
        .where((item) => item.isNotEmpty)
        .toList();
    return names.isEmpty ? null : names.join('、');
  }
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

int _annualInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

String? _annualImageUrl(dynamic value) {
  return _annualText(value)?.replaceFirst(RegExp(r'^http://'), 'https://');
}

_AnnualSongInfo? _annualSong(Map<String, dynamic> data) {
  final song =
      _annualMap(data['annualSong']) ??
      _annualMap(data['songOf2021y']) ??
      _annualMap(data['single']);
  if (song != null) {
    final name = _annualText(song['songName'] ?? song['name']);
    if (name != null) {
      return _AnnualSongInfo(
        id: _annualText(song['songId'] ?? song['id']) ?? '',
        name: name,
        artist:
            _annualText(
              song['artistNameList'] ??
                  song['artistnamelist'] ??
                  song['artistName'] ??
                  song['artist'],
            ) ??
            '',
        coverUrl: _annualImageUrl(
          song['songPicUrl'] ?? song['coverUrl'] ?? song['picUrl'],
        ),
        playCount: _annualInt(
          song['playCnt'] ??
              song['playCount'] ??
              song['playNum'] ??
              song['times'],
        ),
      );
    }
  }
  final name = _annualText(data['mostDaySongName']);
  if (name == null) return null;
  return _AnnualSongInfo(
    id: _annualText(data['mostDaySongId']) ?? '',
    name: name,
    artist: _annualText(data['mostDayArtistName']) ?? '',
    coverUrl: _annualImageUrl(data['mostDaySongCoverUrl']),
    playCount: _annualInt(data['mostDaySongDayCount']),
  );
}

_AnnualArtistInfo? _annualArtist(Map<String, dynamic> data) {
  final singer =
      _annualMap(data['annualSinger']) ??
      _annualMap(data['singerOf2021y']) ??
      _annualMap(data['singer']);
  if (singer != null) {
    final name = _annualText(
      singer['singerName'] ?? singer['artist'] ?? singer['name'],
    );
    if (name != null) {
      return _AnnualArtistInfo(
        id:
            _annualText(
              singer['artistId'] ?? singer['singerId'] ?? singer['id'],
            ) ??
            '',
        name: name,
        coverUrl: _annualImageUrl(
          singer['singerPicUrl'] ?? singer['coverUrl'] ?? singer['picUrl'],
        ),
        playCount: _annualInt(singer['playCount'] ?? singer['playNum']),
      );
    }
  }
  final name = _annualText(data['annualArtistName']);
  if (name == null) return null;
  return _AnnualArtistInfo(
    id: _annualText(data['annualArtistId']) ?? '',
    name: name,
    coverUrl: _annualImageUrl(data['annualArtistImgUrl']),
    playCount: _annualInt(data['annualArtistPlayCount']),
  );
}

_AnnualSongInfo? _annualSongFromMap(Map<String, dynamic> item) {
  final name = _annualText(item['songName'] ?? item['name'] ?? item['title']);
  if (name == null) return null;
  return _AnnualSongInfo(
    id: _annualText(item['songId'] ?? item['id']) ?? '',
    name: name,
    artist:
        _annualText(
          item['artistName'] ??
              item['singerName'] ??
              item['artistNameList'] ??
              item['artist'],
        ) ??
        '',
    coverUrl: _annualImageUrl(
      item['songPicUrl'] ??
          item['picUrl'] ??
          item['coverUrl'] ??
          item['artistPicUrl'],
    ),
    playCount: _annualInt(
      item['playCount'] ?? item['playCnt'] ?? item['playNum'] ?? item['times'],
    ),
  );
}

List<_AnnualSongInfo> _annualTopSongs(Map<String, dynamic> data) {
  final playlist =
      _annualMap(data['annualPlaylist']) ?? _annualMap(data['playList']);
  final items = _annualMapList(playlist?['items'] ?? playlist?['playList']);
  return items
      .map(_annualSongFromMap)
      .whereType<_AnnualSongInfo>()
      .take(10)
      .toList(growable: false);
}

Map<int, int> _annualMonths(Map<String, dynamic> data) {
  final monthly = _annualMap(data['monthListenDTO']);
  final items = _annualMapList(monthly?['monthListenItemList']);
  final result = <int, int>{};
  for (final item in items) {
    final month = _annualInt(item['monthIndex']);
    final seconds = _annualInt(item['playTime']);
    if (month >= 1 && month <= 12) result[month] = seconds;
  }
  return result;
}

List<_AnnualSeasonInfo> _annualSeasons(Map<String, dynamic> data) {
  final seasons = _annualMap(data['seasonsListen']);
  if (seasons == null) return const <_AnnualSeasonInfo>[];
  const labels = <String, String>{
    'spring': '春',
    'summer': '夏',
    'autumn': '秋',
    'winter': '冬',
  };
  final result = <_AnnualSeasonInfo>[];
  for (final entry in labels.entries) {
    final song = _annualMap(seasons[entry.key]);
    if (song == null) continue;
    final parsed = _annualSongFromMap(song);
    if (parsed != null) {
      result.add(_AnnualSeasonInfo(label: entry.value, song: parsed));
    }
  }
  return result;
}

_AnnualAlbumInfo? _annualAlbum(Map<String, dynamic> data) {
  final holder = _annualMap(data['annualPlaylistAlbum']);
  final album = _annualMap(holder?['favoriteAlbum']);
  if (album == null) return null;
  final name = _annualText(album['albumName'] ?? album['name']);
  if (name == null) return null;
  return _AnnualAlbumInfo(
    name: name,
    artist: _annualText(album['artistName'] ?? album['artist']) ?? '',
    coverUrl: _annualImageUrl(
      album['albumPicUrl'] ?? album['picUrl'] ?? album['coverUrl'],
    ),
  );
}

_AnnualSongInfo? _annualLoopSong(Map<String, dynamic> data) {
  final item = _annualMap(data['loopSongDTO']);
  return item == null ? null : _annualSongFromMap(item);
}

_AnnualSongInfo? _annualLateSong(Map<String, dynamic> data) {
  final item = _annualMap(data['latePlayDTO']);
  return item == null ? null : _annualSongFromMap(item);
}

List<_AnnualNewArtist> _annualNewArtists(Map<String, dynamic> data) {
  final discovery = _annualMap(data['newDiscoveryDTO']);
  final details = _annualMapList(discovery?['top5SingerDetails']);
  return details
      .map((Map<String, dynamic> item) {
        final name = _annualText(item['singerName'] ?? item['artistName']);
        return name == null
            ? null
            : _AnnualNewArtist(
                name: name,
                coverUrl: _annualImageUrl(
                  item['singerCoverUrl'] ?? item['coverUrl'],
                ),
              );
      })
      .whereType<_AnnualNewArtist>()
      .take(5)
      .toList(growable: false);
}

List<String> _annualGenres(Map<String, dynamic> data) {
  final rank =
      _annualMap(data['genrePlayRank']) ?? _annualMap(data['genrePlayRanks']);
  final items = _annualMapList(rank?['genreRank']);
  final names = <String>[];
  for (final item in items) {
    final name = _annualText(item['genreTagName'] ?? item['oneGenreTagName']);
    if (name != null && !names.contains(name)) names.add(name);
  }
  return names.take(5).toList(growable: false);
}

String? _annualKeyword(Map<String, dynamic> data) {
  final keyWord = _annualMap(data['keyWord']);
  final first = keyWord == null ? null : _annualMap(keyWord['firstKeyWord']);
  return _annualText(
    first?['keyword'] ?? keyWord?['keyword'] ?? data['keyword'],
  );
}

class _LocalListenTracksCard extends StatelessWidget {
  const _LocalListenTracksCard({
    required this.title,
    required this.tracks,
    required this.scheme,
    required this.theme,
    required this.onTrackTap,
  });

  final String title;
  final List<LocalListenTrack> tracks;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final ValueChanged<int> onTrackTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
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
            style: theme.typeScale.titleLarge.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var index = 0; index < tracks.length; index++) ...<Widget>[
            Semantics(
              button: true,
              label: '${tracks[index].title} ${tracks[index].artist}',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onTrackTap(index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: <Widget>[
                        OnlineCover(
                          url: tracks[index].coverUrl,
                          size: 40,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                tracks[index].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.typeScale.bodyMedium.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (tracks[index].artist.isNotEmpty)
                                Text(
                                  tracks[index].artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.typeScale.bodySmall.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          '${tracks[index].playCount} 次',
                          style: theme.typeScale.labelMedium.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ListenHero extends StatelessWidget {
  const _ListenHero({
    required this.label,
    required this.duration,
    required this.listenDays,
    required this.songCount,
    required this.redCount,
    required this.scheme,
    required this.theme,
    this.collecting = false,
    this.statusText,
  });

  final String label;
  final int duration;
  final int listenDays;
  final int songCount;
  final int redCount;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final bool collecting;
  final String? statusText;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    label,
                    style: theme.typeScale.labelLarge.copyWith(
                      color: scheme.onPrimaryContainer.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: collecting ? scheme.primary : scheme.secondary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    collecting ? '收集中' : '已汇总',
                    style: theme.typeScale.labelSmall.copyWith(
                      color: collecting ? scheme.onPrimary : scheme.onSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.96,
                      end: 1,
                    ).animate(animation),
                    alignment: Alignment.centerLeft,
                    child: child,
                  ),
                );
              },
              child: Text(
                collecting ? '数据收集中' : _formatListenDuration(duration),
                key: ValueKey<String>(
                  collecting ? 'collecting' : _formatListenDuration(duration),
                ),
                style:
                    (collecting
                            ? theme.typeScale.headlineMedium
                            : theme.typeScale.displaySmall)
                        .copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
              ),
            ),
            if (statusText != null && statusText!.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                statusText!,
                style: theme.typeScale.bodySmall.copyWith(
                  color: scheme.onPrimaryContainer.withValues(alpha: 0.68),
                ),
              ),
            ],
            if (!collecting) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  if (listenDays > 0)
                    _Metric(
                      icon: M3EIcons.calendar_today,
                      text: '听歌 $listenDays 天',
                      color: scheme.onPrimaryContainer,
                      background: scheme.onPrimaryContainer.withValues(
                        alpha: 0.08,
                      ),
                    ),
                  if (songCount > 0)
                    _Metric(
                      icon: M3EIcons.music_note,
                      text: '播放 $songCount 首',
                      color: scheme.onPrimaryContainer,
                      background: scheme.onPrimaryContainer.withValues(
                        alpha: 0.08,
                      ),
                    ),
                  if (redCount > 0)
                    _Metric(
                      icon: M3EIcons.favorite,
                      text: '红心 $redCount 首',
                      color: scheme.onPrimaryContainer,
                      background: scheme.onPrimaryContainer.withValues(
                        alpha: 0.08,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.text,
    this.color,
    this.background,
  });

  final IconData icon;
  final String text;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final foreground = color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: foreground),
          const SizedBox(width: 5),
          Text(
            text,
            style: theme.typeScale.labelMedium.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}

class _ListenChartCard extends StatefulWidget {
  const _ListenChartCard({
    required this.data,
    required this.scheme,
    required this.theme,
  });

  final List<OnlineListenDaily> data;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  State<_ListenChartCard> createState() => _ListenChartCardState();
}

class _ListenChartCardState extends State<_ListenChartCard> {
  static const List<m3e_core.Shapes> _shapes = <m3e_core.Shapes>[
    m3e_core.Shapes.softBurst,
    m3e_core.Shapes.c4SidedCookie,
    m3e_core.Shapes.sunny,
    m3e_core.Shapes.pill,
    m3e_core.Shapes.heart,
    m3e_core.Shapes.flower,
    m3e_core.Shapes.burst,
  ];

  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant _ListenChartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) _selectedIndex = null;
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    if (data.isEmpty) return const SizedBox.shrink();
    final maxSeconds = data.fold<int>(
      0,
      (max, item) => item.duration > max ? item.duration : max,
    );
    final maxMinutes = maxSeconds / 60;
    final step = maxMinutes > 120 ? 60 : 30;
    final topMinutes = maxMinutes <= 60
        ? 60
        : (maxMinutes / step).ceil() * step;
    final selected = _selectedIndex != null && _selectedIndex! < data.length
        ? data[_selectedIndex!]
        : null;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: widget.scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '每周听歌时长',
              style: widget.theme.typeScale.titleLarge.copyWith(
                color: widget.scheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                _LegendDot(
                  color: widget.scheme.primary,
                  label: '30分钟以上',
                  theme: widget.theme,
                  scheme: widget.scheme,
                ),
                const SizedBox(width: AppSpacing.md),
                _LegendDot(
                  color: widget.scheme.tertiary,
                  label: '30分钟以内',
                  theme: widget.theme,
                  scheme: widget.scheme,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 204,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(
                    width: 46,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        for (
                          var minutes = topMinutes;
                          minutes >= 0;
                          minutes -= step
                        )
                          Text(
                            _axisLabel(minutes),
                            style: widget.theme.typeScale.labelSmall.copyWith(
                              color: widget.scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (var index = 0; index < data.length; index++)
                                Expanded(
                                  child: _PillBar(
                                    durationSeconds: data[index].duration,
                                    topMinutes: topMinutes,
                                    shape: _shapes[index % _shapes.length],
                                    color: _barColor(
                                      widget.scheme,
                                      data[index].duration,
                                      selected: _selectedIndex == index,
                                    ),
                                    shapeColor: _barShapeColor(
                                      widget.scheme,
                                      data[index].duration,
                                    ),
                                    scheme: widget.scheme,
                                    onTap: () =>
                                        setState(() => _selectedIndex = index),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            for (var index = 0; index < data.length; index++)
                              Expanded(
                                child: Text(
                                  _weekdayLabel(data[index].period),
                                  textAlign: TextAlign.center,
                                  style: widget.theme.typeScale.labelSmall
                                      .copyWith(
                                        color: _selectedIndex == index
                                            ? widget.scheme.primary
                                            : widget.scheme.onSurfaceVariant,
                                        fontWeight: _selectedIndex == index
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                      ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              selected == null
                  ? '点击柱体查看当天时长'
                  : '${_dateLabel(selected.period)} ${_weekdayLabel(selected.period)} · ${_formatListenDuration(selected.duration)}',
              style: widget.theme.typeScale.bodySmall.copyWith(
                color: selected == null
                    ? widget.scheme.onSurfaceVariant
                    : widget.scheme.primary,
                fontWeight: selected == null
                    ? FontWeight.w400
                    : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _barColor(
    M3EColorScheme scheme,
    int durationSeconds, {
    required bool selected,
  }) {
    // 使用更鲜艳的 primary / tertiary 角色，未选中也保持较高不透明度。
    final base = durationSeconds > 30 * 60 ? scheme.primary : scheme.tertiary;
    return selected ? base : base.withValues(alpha: 0.88);
  }

  Color _barShapeColor(M3EColorScheme scheme, int durationSeconds) {
    return durationSeconds > 30 * 60 ? scheme.onPrimary : scheme.onTertiary;
  }

  String _axisLabel(int minutes) {
    if (minutes == 0) return '0分钟';
    if (minutes < 60) return '$minutes分钟';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0 ? '$hours小时' : '$hours小时$rest分';
  }

  String _weekdayLabel(String period) {
    final date = DateTime.tryParse(period);
    if (date == null) return '';
    return const <String>['日', '一', '二', '三', '四', '五', '六'][date.weekday % 7];
  }

  String _dateLabel(String period) {
    final date = DateTime.tryParse(period);
    if (date == null) return period;
    return '${date.month}月${date.day}日';
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
    required this.theme,
    required this.scheme,
  });

  final Color color;
  final String label;
  final M3EThemeData theme;
  final M3EColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: theme.typeScale.labelSmall.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _PillBar extends StatelessWidget {
  const _PillBar({
    required this.durationSeconds,
    required this.topMinutes,
    required this.shape,
    required this.color,
    required this.shapeColor,
    required this.scheme,
    required this.onTap,
  });

  final int durationSeconds;
  final int topMinutes;
  final m3e_core.Shapes shape;
  final Color color;
  final Color shapeColor;
  final M3EColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final maxHeight = constraints.maxHeight;
          final ratio = topMinutes == 0
              ? 0.0
              : (durationSeconds / (topMinutes * 60)).clamp(0.0, 1.0);
          // Keep the bar narrow so it always reads as a vertical pill.
          final hasBar = durationSeconds > 0;
          const barWidth = 26.0;
          final barHeight = hasBar
              ? (ratio * maxHeight).clamp(24.0, maxHeight)
              : 0.0;
          // With a bar, the shape sits inside the pill near its rounded top.
          // Without a bar, only the shape remains at the baseline.
          final iconSize = hasBar ? (barHeight - 5).clamp(0.0, 18.0) : 18.0;
          final iconTop = hasBar
              ? (maxHeight - barHeight + 2).toDouble()
              : maxHeight - iconSize - 2;
          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              if (hasBar)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: barHeight,
                  child: Center(
                    child: SizedBox(
                      width: barWidth,
                      height: barHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                top: iconTop,
                left: 0,
                right: 0,
                child: Center(
                  child: m3e_core.M3EShape(
                    shape,
                    width: iconSize,
                    height: iconSize,
                    color: hasBar
                        ? shapeColor.withValues(alpha: 0.9)
                        : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.month,
    required this.daily,
    required this.scheme,
    required this.theme,
  });

  final DateTime month;
  final List<OnlineListenDaily> daily;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final durations = <String, int>{
      for (final item in daily) item.period: item.duration,
    };
    final first = DateTime(month.year, month.month, 1);
    final dayCount = DateTime(month.year, month.month + 1, 0).day;
    final leading = first.weekday % 7;
    final total = ((leading + dayCount + 6) ~/ 7) * 7;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${month.month}月听歌日历',
                  style: theme.typeScale.titleLarge.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _CalendarDot(
                color: scheme.primary,
                label: '有听歌',
                scheme: scheme,
                theme: theme,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              for (final label in const <String>[
                '日',
                '一',
                '二',
                '三',
                '四',
                '五',
                '六',
              ])
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: theme.typeScale.labelSmall.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: total,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1,
            ),
            itemBuilder: (BuildContext context, int index) {
              final day = index - leading + 1;
              if (day < 1 || day > dayCount) return const SizedBox.shrink();
              final date = DateTime(month.year, month.month, day);
              final key =
                  '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
              final duration = durations[key] ?? 0;
              final listened = duration > 0;
              final color = listened
                  ? scheme.primary
                  : scheme.surfaceContainerHighest;
              final foreground = listened
                  ? scheme.onPrimary
                  : scheme.onSurfaceVariant;
              return Center(
                child: M3EShapeContainer.circle(
                  width: 36,
                  height: 36,
                  color: color,
                  child: Center(
                    child: Text(
                      '$day',
                      style: theme.typeScale.labelMedium.copyWith(
                        color: foreground,
                        fontWeight: listened
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CalendarDot extends StatelessWidget {
  const _CalendarDot({
    required this.color,
    required this.label,
    required this.scheme,
    required this.theme,
  });

  final Color color;
  final String label;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.typeScale.labelSmall.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

String _formatListenDuration(int seconds) {
  if (seconds <= 0) return '0 分钟';
  if (seconds < 60) return '$seconds 秒';
  final minutes = seconds ~/ 60;
  if (minutes < 60) return '$minutes 分钟';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours 小时' : '$hours 小时 $rest 分';
}
