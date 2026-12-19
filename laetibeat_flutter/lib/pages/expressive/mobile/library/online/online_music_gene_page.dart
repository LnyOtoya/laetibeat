import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/shared/layout/app_bottom_inset.dart';
import 'package:m3e_core/m3e_core.dart' as m3e_core;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../features/online/online_provider.dart';
import '../../../../../skins/expressive/design/design.dart';
import 'online_widgets.dart';

class OnlineMusicGenePage extends ConsumerWidget {
  const OnlineMusicGenePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final async = ref.watch(onlineMusicGeneProvider);
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppPageBar.settings(title: '音乐基因'),
      body: async.when(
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
          title: '音乐基因加载失败',
          message: '$error',
          icon: M3EIcons.error,
          action: M3EButton(
            style: M3EButtonStyle.tonal,
            onPressed: () => ref.invalidate(onlineMusicGeneProvider),
            child: const Text('重试'),
          ),
        ),
        data: (OnlineMusicGene gene) {
          final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
          final interpretations = gene.interpretations
              .where(
                (item) =>
                    item.title.trim().isNotEmpty ||
                    item.content.trim().isNotEmpty,
              )
              .toList(growable: false);
          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppLayout.pageGutter,
              AppSpacing.md,
              AppLayout.pageGutter,
              AppSpacing.xxl + bottomInset,
            ),
            children: <Widget>[
              _GeneHeader(gene: gene, scheme: scheme, theme: theme),
              if (gene.mainDescription.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _GeneCard(
                  scheme: scheme,
                  theme: theme,
                  title: '音乐基因解读',
                  child: Text(
                    gene.mainDescription.trim(),
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
              if (gene.monthlyReport.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _MonthlyReportCard(gene: gene, scheme: scheme, theme: theme),
              ],
              for (final card in gene.cards) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _GeneInsightCard(card: card, scheme: scheme, theme: theme),
              ],
              if (gene.tags.isNotEmpty ||
                  interpretations.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                _GeneInterpretationCard(
                  tags: gene.tags,
                  interpretations: interpretations,
                  scheme: scheme,
                  theme: theme,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _GeneHeader extends StatelessWidget {
  const _GeneHeader({
    required this.gene,
    required this.scheme,
    required this.theme,
  });

  final OnlineMusicGene gene;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final name = gene.nickname.trim().isEmpty
        ? 'QQ 音乐用户'
        : gene.nickname.trim();
    final signature = gene.signature.trim();
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Row(
        children: <Widget>[
          M3EShapeContainer.cookie12Sided(
            width: 72,
            height: 72,
            child: OnlineCover(
              url: gene.avatarUrl,
              size: 72,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typeScale.titleLarge.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (signature.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    signature,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.typeScale.bodySmall.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                M3EChip(
                  label: 'QQ 音乐基因',
                  type: M3EChipType.assist,
                  leading: const Icon(M3EIcons.fingerprint, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GeneCard extends StatelessWidget {
  const _GeneCard({
    required this.scheme,
    required this.theme,
    required this.child,
    this.title,
  });

  final M3EColorScheme scheme;
  final M3EThemeData theme;
  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) {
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

class _MonthlyReportCard extends StatelessWidget {
  const _MonthlyReportCard({
    required this.gene,
    required this.scheme,
    required this.theme,
  });

  final OnlineMusicGene gene;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final entries = gene.monthlyReport.toList(growable: false)
      ..sort((a, b) => a.month.compareTo(b.month));
    final maxNum = entries.fold<int>(
      0,
      (max, entry) => entry.num > max ? entry.num : max,
    );
    return _GeneCard(
      scheme: scheme,
      theme: theme,
      title: '听歌月度报告',
      child: Column(
        children: <Widget>[
          for (var index = 0; index < entries.length; index++) ...<Widget>[
            if (index > 0) const SizedBox(height: AppSpacing.sm),
            _MonthlyReportRow(
              entry: entries[index],
              maxNum: maxNum,
              isCurrent: entries[index].month == gene.currentMonth,
              scheme: scheme,
              theme: theme,
            ),
          ],
        ],
      ),
    );
  }
}

class _MonthlyReportRow extends StatelessWidget {
  const _MonthlyReportRow({
    required this.entry,
    required this.maxNum,
    required this.isCurrent,
    required this.scheme,
    required this.theme,
  });

  final OnlineMusicGeneReportEntry entry;
  final int maxNum;
  final bool isCurrent;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final ratio = maxNum > 0
        ? (entry.num / maxNum).clamp(0.0, 1.0).toDouble()
        : 0.0;
    return Row(
      children: <Widget>[
        SizedBox(
          width: 38,
          child: Text(
            '${entry.month}月',
            style: theme.typeScale.bodySmall.copyWith(
              color: isCurrent ? scheme.primary : scheme.onSurfaceVariant,
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.full),
            child: SizedBox(
              height: 10,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  ColoredBox(color: scheme.surfaceContainerHighest),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: ratio,
                      child: ColoredBox(
                        color: isCurrent ? scheme.primary : scheme.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: 48,
          child: Text(
            '${entry.num}',
            textAlign: TextAlign.right,
            style: theme.typeScale.bodySmall.copyWith(
              color: isCurrent ? scheme.primary : scheme.onSurface,
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _GeneInsightCard extends StatelessWidget {
  const _GeneInsightCard({
    required this.card,
    required this.scheme,
    required this.theme,
  });

  final OnlineMusicGeneCard card;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    if (card.kind == 'status') {
      return _GeneCard(
        scheme: scheme,
        theme: theme,
        title: card.title.trim().isEmpty ? '情绪状态' : card.title.trim(),
        child: Column(
          children: <Widget>[
            for (var index = 0; index < card.items.length; index++) ...<Widget>[
              if (index > 0) const SizedBox(height: AppSpacing.sm),
              _StatusItemRow(
                item: card.items[index],
                scheme: scheme,
                theme: theme,
              ),
            ],
          ],
        ),
      );
    }
    final keyword = card.keyword.trim();
    final title = card.title.trim();
    final slogan = card.slogan.trim();
    final value = card.value.trim();
    final pic = card.pic.trim();
    return _GeneCard(
      scheme: scheme,
      theme: theme,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (pic.isEmpty)
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
              child: Icon(
                M3EIcons.fingerprint,
                color: scheme.onSecondaryContainer,
              ),
            )
          else
            OnlineCover(
              url: pic,
              size: 64,
              borderRadius: BorderRadius.circular(AppRadii.lg),
            ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (keyword.isNotEmpty)
                  Text(
                    keyword,
                    style: theme.typeScale.labelMedium.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (title.isNotEmpty) ...<Widget>[
                  if (keyword.isNotEmpty)
                    const SizedBox(height: AppSpacing.xxs),
                  Text(
                    title,
                    style: theme.typeScale.titleLarge.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (slogan.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    slogan,
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
                if (value.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  M3EChip(label: value, type: M3EChipType.assist),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusItemRow extends StatelessWidget {
  const _StatusItemRow({
    required this.item,
    required this.scheme,
    required this.theme,
  });

  final OnlineMusicGeneItem item;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    final numeric = int.tryParse(item.value.trim());
    final ratio = numeric == null
        ? null
        : (numeric / 100).clamp(0.0, 1.0).toDouble();
    final pic = item.pic.trim();
    return Row(
      children: <Widget>[
        if (pic.isEmpty)
          Icon(M3EIcons.auto_awesome, size: 24, color: scheme.primary)
        else
          OnlineCover(
            url: pic,
            size: 32,
            borderRadius: BorderRadius.circular(16),
          ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.title,
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  Text(
                    item.value,
                    style: theme.typeScale.bodyMedium.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (ratio != null) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                m3e_core.M3ELinearProgressIndicator(
                  value: ratio,
                  color: scheme.primary,
                  backgroundColor: scheme.surfaceContainerHighest,
                  minHeight: 6,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _GeneInterpretationCard extends StatelessWidget {
  const _GeneInterpretationCard({
    required this.tags,
    required this.interpretations,
    required this.scheme,
    required this.theme,
  });

  final List<String> tags;
  final List<OnlineMusicGeneInterpretation> interpretations;
  final M3EColorScheme scheme;
  final M3EThemeData theme;

  @override
  Widget build(BuildContext context) {
    return _GeneCard(
      scheme: scheme,
      theme: theme,
      title: '深度解读',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (tags.isNotEmpty)
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                for (final tag in tags)
                  M3EChip(label: tag, type: M3EChipType.suggestion),
              ],
            ),
          for (
            var index = 0;
            index < interpretations.length;
            index++
          ) ...<Widget>[
            if (tags.isNotEmpty || index > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
            if (interpretations[index].title.trim().isNotEmpty) ...<Widget>[
              Text(
                interpretations[index].title.trim(),
                style: theme.typeScale.titleSmall.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (interpretations[index].content.trim().isNotEmpty)
                const SizedBox(height: AppSpacing.xs),
            ],
            if (interpretations[index].content.trim().isNotEmpty)
              Text(
                interpretations[index].content.trim(),
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.55,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
