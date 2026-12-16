import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../animations.dart';
import '../../shared/layout/app_bottom_inset.dart';
import '../../l10n/generated/app_localizations.dart';
import 'settings_categories.dart';
import 'settings_provider.dart';

//设置页分类列表
class SettingsSection extends ConsumerWidget {
  const SettingsSection({super.key, this.onSelected, this.showTitle = true});

  // 点击分类后由页面负责跳转；桌面端为 null，右侧详情直接切换
  final ValueChanged<SettingsCategory>? onSelected;

  // 移动端子页面已经有 AppBar 标题，可关闭列表内部标题
  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);
    final selected = ref.watch(settingsCategoryProvider);

    return AnimatedContainer(
      duration: kSectionAnimDuration,
      curve: kSectionAnimCurve,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: M3EDimensions.borderRadiusMedium,
      ),
      padding: EdgeInsets.all(theme.spacing.xl),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                //标题
                if (showTitle) ...[
                  Text(l10n.settingsTitle, style: theme.typeScale.titleLarge),
                  SizedBox(height: theme.spacing.lg),
                ],
                //分组:标题+组内汉堡样式卡片列表
                for (int g = 0; g < desktopSettingsGroups.length; g++) ...[
                  if (g > 0) SizedBox(height: theme.spacing.lg),
                  Text(
                    desktopSettingsGroups[g].title.label(l10n),
                    style: theme.typeScale.labelMedium.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: theme.spacing.sm),
                  M3EList(
                    itemCount: desktopSettingsGroups[g].categories.length,
                    onTap: (i) {
                      final category = desktopSettingsGroups[g].categories[i];
                      ref
                          .read(settingsCategoryProvider.notifier)
                          .select(category);
                      onSelected?.call(category);
                    },
                    itemBuilder: (context, i) {
                      final category = desktopSettingsGroups[g].categories[i];
                      return M3EListItem(
                        headline: category.label(l10n),
                        leading: M3EShapeContainer.square(
                          width: theme.spacing.xxl * 1.5,
                          height: theme.spacing.xxl * 1.5,
                          color: scheme.secondaryContainer,
                          child: Icon(category.icon),
                        ),
                        selected: selected == category,
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
