import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design/design.dart';
import '../../../widgets/settings/online_provider.dart';
import '../library/online/online_widgets.dart';
import '../mobile_navigation.dart';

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

  @override
  void initState() {
    super.initState();
    _anchor = DateTime.now();
  }

  DateTime _weekStart(DateTime value) {
    final day = DateTime(value.year, value.month, value.day);
    return day.subtract(Duration(days: day.weekday - 1));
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

  bool get _isCurrent {
    final now = DateTime.now();
    return !now.isBefore(_start) && !now.isAfter(_end);
  }

  String get _type => _period == _ListenPeriod.week ? 'week' : 'month';

  void _move(int direction) {
    setState(() {
      if (_period == _ListenPeriod.week) {
        _anchor = _anchor.add(Duration(days: 7 * direction));
      } else {
        _anchor = DateTime(_anchor.year, _anchor.month + direction, 1);
      }
      final now = DateTime.now();
      if (_anchor.isAfter(now)) _anchor = now;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.subpage(
        title: '听歌足迹',
        onSearch: () => openMobileSearch(context),
        showLayout: false,
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: M3EButtonGroup(
              type: M3EButtonGroupType.connected,
              shape: M3EButtonShape.round,
              size: M3EButtonSize.sm,
              style: M3EButtonStyle.tonal,
              selectedIndex: _period.index,
              onSelectedIndexChanged: (int? index) {
                if (index == null) return;
                setState(() => _period = _ListenPeriod.values[index]);
              },
              actions: const <M3EButtonGroupAction>[
                M3EButtonGroupAction(label: Text('本周')),
                M3EButtonGroupAction(label: Text('本月')),
                M3EButtonGroupAction(label: Text('年度')),
              ],
            ),
          ),
          if (_period != _ListenPeriod.year)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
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
                        ),
                      ),
                    ),
                  ),
                  M3EIconButton(
                    variant: M3EIconButtonVariant.standard,
                    size: M3EIconButtonSize.sm,
                    icon: const Icon(M3EIcons.chevron_right),
                    tooltip: '下一周期',
                    onPressed: _isCurrent ? null : () => _move(1),
                  ),
                ],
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
    final isCurrent = _isCurrent;
    final async = isCurrent
        ? ref.watch(onlineListenRealtimeProvider(_type))
        : ref.watch(
            onlineListenReportProvider((
              type: _type,
              endTime: _end.millisecondsSinceEpoch,
            )),
          );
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
          onPressed: () {
            if (isCurrent) {
              ref.invalidate(onlineListenRealtimeProvider(_type));
            } else {
              ref.invalidate(
                onlineListenReportProvider((
                  type: _type,
                  endTime: _end.millisecondsSinceEpoch,
                )),
              );
            }
          },
          child: const Text('重试'),
        ),
      ),
      data: (OnlineListenSnapshot data) {
        if (data.isEmpty) {
          return AppEmptyState(
            title: '这段时间还没有网易云听歌记录',
            message: '换个周期看看，或稍后再来',
            icon: M3EIcons.bar_chart,
          );
        }
        final today = isCurrent
            ? ref.watch(onlineListenTodaySongsProvider)
            : null;
        return m3e_core.M3EPullToRefreshIndicator(
          onRefresh: () async {
            if (isCurrent) {
              ref.invalidate(onlineListenRealtimeProvider(_type));
              ref.invalidate(onlineListenTodaySongsProvider);
              await ref.read(onlineListenRealtimeProvider(_type).future);
            } else {
              ref.invalidate(
                onlineListenReportProvider((
                  type: _type,
                  endTime: _end.millisecondsSinceEpoch,
                )),
              );
              await ref.read(
                onlineListenReportProvider((
                  type: _type,
                  endTime: _end.millisecondsSinceEpoch,
                )).future,
              );
            }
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
              ),
              const SizedBox(height: AppSpacing.md),
              _ListenChartCard(
                data: data.daily,
                scheme: scheme,
                theme: theme,
                period: _period,
              ),
              if (today != null)
                _TodaySection(async: today, scheme: scheme, theme: theme),
              if (data.friends.isNotEmpty)
                _FriendsSection(
                  friends: data.friends,
                  scheme: scheme,
                  theme: theme,
                ),
            ],
          ),
        );
      },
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
        final total = report.years.fold<int>(
          0,
          (sum, item) => sum + item.playDuration,
        );
        return ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset),
          children: <Widget>[
            _ListenHero(
              label: '年度听歌足迹',
              duration: total,
              listenDays: 0,
              songCount: report.years.fold<int>(
                0,
                (sum, item) => sum + item.playNum,
              ),
              redCount: 0,
              scheme: scheme,
              theme: theme,
            ),
            const SizedBox(height: AppSpacing.md),
            for (final item in report.years)
              _YearCard(item: item, scheme: scheme, theme: theme),
          ],
        );
      },
    );
  }

  String _rangeLabel() {
    if (_period == _ListenPeriod.month) {
      return '${_anchor.year}年${_anchor.month}月';
    }
    final start = _start;
    final end = _end;
    if (start.month == end.month) {
      return '${start.month}月${start.day}日 - ${end.day}日';
    }
    return '${start.month}月${start.day}日 - ${end.month}月${end.day}日';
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
  });

  final String label;
  final int duration;
  final int listenDays;
  final int songCount;
  final int redCount;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.typeScale.bodyMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _formatListenDuration(duration),
            style: theme.typeScale.headlineLarge.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              if (listenDays > 0)
                _Metric(
                  icon: M3EIcons.calendar_today,
                  text: '听歌 $listenDays 天',
                ),
              if (songCount > 0)
                _Metric(icon: M3EIcons.music_note, text: '播放 $songCount 首'),
              if (redCount > 0)
                _Metric(icon: M3EIcons.favorite, text: '红心 $redCount 首'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.xxs),
        Text(
          text,
          style: theme.typeScale.bodySmall.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ListenChartCard extends StatelessWidget {
  const _ListenChartCard({
    required this.data,
    required this.scheme,
    required this.theme,
    required this.period,
  });

  final List<OnlineListenDaily> data;
  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final _ListenPeriod period;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();
    final maxValue = data.fold<int>(
      0,
      (max, item) => item.duration > max ? item.duration : max,
    );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '每日听歌时长',
            style: theme.typeScale.titleMedium.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 132,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var index = 0; index < data.length; index++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: Column(
                        children: <Widget>[
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: maxValue == 0
                                    ? 0
                                    : (data[index].duration / maxValue).clamp(
                                        0.02,
                                        1.0,
                                      ),
                                widthFactor: 1,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _dayLabel(data[index].period, index, data.length),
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
          ),
        ],
      ),
    );
  }

  String _dayLabel(String period, int index, int total) {
    final day = period.length >= 10 ? period.substring(8) : '$index';
    if (period == 'month' || total > 10) {
      final value = int.tryParse(day) ?? index + 1;
      return (value == 1 || value % 5 == 0) ? '$value' : '';
    }
    return day;
  }
}

class _TodaySection extends StatelessWidget {
  const _TodaySection({
    required this.async,
    required this.scheme,
    required this.theme,
  });

  final AsyncValue<List<OnlineListenTodaySong>> async;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (Object error, StackTrace stack) => const SizedBox.shrink(),
      data: (List<OnlineListenTodaySong> songs) {
        if (songs.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                '今日收听',
                style: theme.typeScale.titleLarge.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final song in songs.take(5))
                M3ECard(
                  variant: M3ECardVariant.filled,
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                  padding: EdgeInsets.zero,
                  child: m3e_core.M3EListItem(
                    minHeight: 60,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: OnlineCover(
                      url: song.coverUrl,
                      size: 48,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    headline: Text(
                      song.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    supportingText: Text(
                      song.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: song.redStar
                        ? Icon(
                            M3EIcons.favorite,
                            color: scheme.primary,
                            size: 18,
                          )
                        : null,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FriendsSection extends StatelessWidget {
  const _FriendsSection({
    required this.friends,
    required this.scheme,
    required this.theme,
  });

  final List<OnlineListenFriend> friends;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '好友在听',
            style: theme.typeScale.titleLarge.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final friend in friends.take(3))
            M3ECard(
              variant: M3ECardVariant.filled,
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              padding: EdgeInsets.zero,
              child: m3e_core.M3EListItem(
                minHeight: 64,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: M3EShapeContainer.circle(
                  width: 48,
                  height: 48,
                  child: OnlineCover(
                    url: friend.avatarUrl,
                    size: 48,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
                headline: Text(friend.username),
                supportingText: Text(
                  '${friend.songName} · ${friend.artistName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _YearCard extends StatelessWidget {
  const _YearCard({
    required this.item,
    required this.scheme,
    required this.theme,
  });

  final OnlineListenYearItem item;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Row(
        children: <Widget>[
          Text(
            '${item.year}',
            style: theme.typeScale.titleLarge.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              '${item.playNum} 次播放',
              style: theme.typeScale.bodyMedium.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            _formatListenDuration(item.playDuration),
            style: theme.typeScale.titleSmall.copyWith(color: scheme.onSurface),
          ),
        ],
      ),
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
