import 'dart:async';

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
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _anchor = _initialWeekAnchor();
    _pollTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!mounted || _period == _ListenPeriod.year || !_isLatest) return;
      ref.invalidate(onlineListenRealtimeProvider(_type));
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  DateTime _initialWeekAnchor() {
    final now = DateTime.now();
    // Sunday is report day: keep the just-finished week visible.
    if (now.weekday == DateTime.sunday) {
      return now.subtract(const Duration(days: 1));
    }
    return now;
  }

  DateTime _initialMonthAnchor() {
    final now = DateTime.now();
    // On the 1st, the just-finished month is the latest complete month.
    if (now.day == 1) return now.subtract(const Duration(days: 1));
    return now;
  }

  DateTime get _latestAnchor {
    final now = DateTime.now();
    if (_period == _ListenPeriod.week) {
      return now.weekday == DateTime.sunday
          ? now.subtract(const Duration(days: 1))
          : now;
    }
    if (_period == _ListenPeriod.month) {
      return now.day == 1 ? now.subtract(const Duration(days: 1)) : now;
    }
    return now;
  }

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

  bool get _isCollecting {
    if (!_isLatest) return false;
    final now = DateTime.now();
    if (_period == _ListenPeriod.week) {
      // The completed week is published at Sunday 15:00.
      final completeAt = _end.add(const Duration(hours: 15));
      return now.isBefore(completeAt);
    }
    if (_period == _ListenPeriod.month) {
      final nextMonth = DateTime(_anchor.year, _anchor.month + 1, 1);
      return now.isBefore(nextMonth);
    }
    return false;
  }

  AsyncValue<OnlineListenSnapshot> _snapshot(WidgetRef ref) {
    if (_period == _ListenPeriod.week || _period == _ListenPeriod.month) {
      final type = _period == _ListenPeriod.week ? 'week' : 'month';
      return _isLatest
          ? ref.watch(onlineListenRealtimeProvider(type))
          : ref.watch(
              onlineListenReportProvider((
                type: type,
                endTime: _end.millisecondsSinceEpoch,
              )),
            );
    }
    return const AsyncValue<OnlineListenSnapshot>.data(
      OnlineListenSnapshot(
        type: 'year',
        startTime: 0,
        endTime: 0,
        playDuration: 0,
        listenDays: 0,
        daily: <OnlineListenDaily>[],
        songCount: 0,
        redCount: 0,
        coverUrls: <String>[],
        friends: <OnlineListenFriend>[],
      ),
    );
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
    final rangeSnapshot = _period == _ListenPeriod.year
        ? null
        : _snapshot(ref).value;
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
                  _anchor = switch (next) {
                    _ListenPeriod.week => _initialWeekAnchor(),
                    _ListenPeriod.month => _initialMonthAnchor(),
                    _ListenPeriod.year => DateTime.now(),
                  };
                });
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
                          _rangeLabel(rangeSnapshot),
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
    final isLatest = _isLatest;
    final async = _snapshot(ref);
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
            if (isLatest) {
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
        final collecting = _isCollecting;
        if (data.isEmpty && !collecting) {
          return AppEmptyState(
            title: '这段时间还没有网易云听歌记录',
            message: '换个周期看看，或稍后再来',
            icon: M3EIcons.bar_chart,
          );
        }
        final today = isLatest
            ? ref.watch(onlineListenTodaySongsProvider)
            : null;
        return m3e_core.M3EPullToRefreshIndicator(
          onRefresh: () async {
            if (isLatest) {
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
                collecting: collecting,
                statusText: collecting
                    ? (_period == _ListenPeriod.week
                          ? '数据收集中，周报每周日 15:00 更新'
                          : '数据收集中，月报每月 1 日更新')
                    : '完整汇总',
              ),
              if (_period == _ListenPeriod.week &&
                  data.daily.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _ListenChartCard(
                  data: data.daily,
                  scheme: scheme,
                  theme: theme,
                ),
              ],
              if (today != null)
                _TodaySection(async: today, scheme: scheme, theme: theme),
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

  String _rangeLabel(OnlineListenSnapshot? snapshot) {
    if (_period == _ListenPeriod.month) {
      final date = snapshot != null && snapshot.startTime > 0
          ? DateTime.fromMillisecondsSinceEpoch(snapshot.startTime)
          : _anchor;
      return '${date.year}年${date.month}月';
    }
    if (snapshot != null && snapshot.daily.isNotEmpty) {
      final first = DateTime.tryParse(snapshot.daily.first.period);
      final last = DateTime.tryParse(snapshot.daily.last.period);
      if (first != null && last != null) {
        return _formatRange(first, last);
      }
    }
    if (snapshot != null && snapshot.startTime > 0 && snapshot.endTime > 0) {
      final first = DateTime.fromMillisecondsSinceEpoch(snapshot.startTime);
      final last = DateTime.fromMillisecondsSinceEpoch(snapshot.endTime);
      return _formatRange(first, last);
    }
    return _formatRange(_start, _end);
  }

  String _formatRange(DateTime start, DateTime end) {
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
                  color: widget.scheme.secondary,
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
    final base = durationSeconds > 30 * 60 ? scheme.primary : scheme.secondary;
    return selected ? base : base.withValues(alpha: 0.55);
  }

  Color _barShapeColor(M3EColorScheme scheme, int durationSeconds) {
    return durationSeconds > 30 * 60 ? scheme.onPrimary : scheme.onSecondary;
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
