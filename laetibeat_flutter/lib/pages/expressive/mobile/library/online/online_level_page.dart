import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';
import '../../../../../features/online/online_provider.dart';

class OnlineLevelPage extends ConsumerWidget {
  const OnlineLevelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final level = ref.watch(onlineUserLevelProvider);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '等级'),
      body: level.when(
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
          title: '等级信息加载失败',
          message: '$error',
          icon: M3EIcons.error,
          action: M3EButton(
            style: M3EButtonStyle.tonal,
            onPressed: () => ref.invalidate(onlineUserLevelProvider),
            child: const Text('重试'),
          ),
        ),
        data: (OnlineUserLevel data) {
          final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
          final progress = data.progress.clamp(0.0, 1.0);
          final playRatio = data.nextPlayCount > 0
              ? (data.nowPlayCount / data.nextPlayCount).clamp(0.0, 1.0)
              : 0.0;
          final loginRatio = data.nextLoginCount > 0
              ? (data.nowLoginCount / data.nextLoginCount).clamp(0.0, 1.0)
              : 0.0;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppLayout.pageGutter,
              AppSpacing.md,
              AppLayout.pageGutter,
              AppSpacing.xxl + bottomInset,
            ),
            children: <Widget>[
              _LevelCard(
                scheme: scheme,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 88,
                          height: 88,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(AppRadii.lg),
                          ),
                          child: Text(
                            'Lv.${data.level}',
                            style: theme.typeScale.headlineMedium.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '当前等级',
                                style: theme.typeScale.bodyMedium.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                '${(progress * 100).toStringAsFixed(1)}%',
                                style: theme.typeScale.headlineSmall.copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '距离 Lv.${data.level + 1}',
                                style: theme.typeScale.bodySmall.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    m3e_core.M3ELinearProgressIndicator(
                      value: progress,
                      color: scheme.primary,
                      backgroundColor: scheme.primaryContainer,
                      minHeight: 10,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _LevelCard(
                scheme: scheme,
                title: '升级进度',
                child: Column(
                  children: <Widget>[
                    _LevelStatRow(
                      label: '听歌次数',
                      now: data.nowPlayCount,
                      next: data.nextPlayCount,
                      ratio: playRatio,
                      scheme: scheme,
                      theme: theme,
                    ),
                    Divider(
                      height: AppSpacing.lg,
                      color: scheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                    _LevelStatRow(
                      label: '登录天数',
                      now: data.nowLoginCount,
                      next: data.nextLoginCount,
                      ratio: loginRatio,
                      scheme: scheme,
                      theme: theme,
                    ),
                  ],
                ),
              ),
              if (data.benefits.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _LevelCard(
                  scheme: scheme,
                  title: '当前等级权益',
                  child: Column(
                    children: <Widget>[
                      for (final benefit in data.benefits)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                M3EIcons.check_circle,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  benefit,
                                  style: theme.typeScale.bodyMedium.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.scheme, required this.child, this.title});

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
          if (title != null) ...<Widget>[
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

class _LevelStatRow extends StatelessWidget {
  const _LevelStatRow({
    required this.label,
    required this.now,
    required this.next,
    required this.ratio,
    required this.scheme,
    required this.theme,
  });

  final String label;
  final int now;
  final int next;
  final double ratio;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurface,
                ),
              ),
            ),
            Text(
              next > 0 ? '$now / $next' : '$now',
              style: theme.typeScale.bodySmall.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        m3e_core.M3ELinearProgressIndicator(
          value: ratio,
          color: scheme.primary,
          backgroundColor: scheme.primaryContainer,
          minHeight: 6,
        ),
      ],
    );
  }
}
