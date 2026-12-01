import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import 'color_palette_settings.dart';
import 'settings_pane.dart';
import 'settings_provider.dart';

//外观设置
class AppearanceSettings extends ConsumerWidget {
  const AppearanceSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final paletteStyle = ref.watch(colorPaletteStyleProvider);

    return SettingsPane(
      title: l10n.appearanceTitle,
      children: [
        //分组:全局主题
        Text(
          '全局主题',
          style: theme.typeScale.labelMedium.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        SizedBox(height: theme.spacing.sm),
        M3EList(
          itemCount: 1,
          onTap: (i) => _showThemeSheet(context, ref),
          itemBuilder: (context, i) {
            return M3EListItem(
              headline: '应用主题',
              leading: M3EShapeContainer.square(
                width: theme.spacing.xxl * 1.5,
                height: theme.spacing.xxl * 1.5,
                color: scheme.secondaryContainer,
                child: const Icon(M3EIcons.format_paint),
              ),
            );
          },
        ),
        SizedBox(height: theme.spacing.lg),
        Text(
          l10n.colorPaletteGroup,
          style: theme.typeScale.labelMedium.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        SizedBox(height: theme.spacing.sm),
        M3EList(
          itemCount: 1,
          onTap: (_) => _pickColorPaletteStyle(context, ref),
          itemBuilder: (context, _) {
            return M3EListItem(
              headline: l10n.colorPaletteStyle,
              supportingText: colorPaletteStyleLabel(paletteStyle, l10n),
              leading: M3EShapeContainer.square(
                width: theme.spacing.xxl * 1.5,
                height: theme.spacing.xxl * 1.5,
                color: scheme.secondaryContainer,
                child: const Icon(M3EIcons.palette),
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _pickColorPaletteStyle(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final style = await showColorPaletteStylePicker(
      context,
      initial: ref.read(colorPaletteStyleProvider),
    );
    if (!context.mounted || style == null) return;
    await ref.read(colorPaletteStyleProvider.notifier).setStyle(style);
  }

  //弹出应用主题选择底部弹层
  Future<void> _showThemeSheet(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final selected = ref.read(appThemeModeProvider);

    return M3EBottomSheet.show<void>(
      context,
      builder: (sheetContext) {
        final sheet = M3ETheme.of(sheetContext);
        final scheme = sheet.colorScheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            sheet.spacing.lg,
            0,
            sheet.spacing.lg,
            sheet.spacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              //左上角标题
              Text('应用主题', style: theme.typeScale.titleLarge),
              SizedBox(height: sheet.spacing.sm),
              //三项纯文字主题,选中项背景高亮(colorBuilder按索引上色)
              M3EList(
                itemCount: AppThemeMode.values.length,
                onTap: (i) {
                  ref
                      .read(appThemeModeProvider.notifier)
                      .select(AppThemeMode.values[i]);
                  Navigator.of(context).pop();
                },
                colorBuilder: (i) => selected == AppThemeMode.values[i]
                    ? scheme.secondaryContainer
                    : null,
                itemBuilder: (context, i) {
                  final mode = AppThemeMode.values[i];
                  return M3EListItem(headline: mode.label);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
