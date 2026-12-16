import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../app/skin/app_skin.dart';
import '../../app/skin/app_skin_provider.dart';
import '../../features/settings/appearance_color_settings.dart';
import '../../skins/expressive/design/theme/color_palette_settings.dart';
import 'settings_pane.dart';
import '../../features/settings/theme_mode.dart';
import 'appearance_color_pickers.dart';
import 'color_palette_picker.dart';
import 'skin_settings.dart';

//外观设置
class AppearanceSettings extends ConsumerWidget {
  const AppearanceSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final skin = ref.watch(appSkinProvider);
    final paletteStyle = ref.watch(colorPaletteStyleProvider);
    final colorSource = ref.watch(appColorSourceProvider);
    final intensity = ref.watch(appThemeIntensityProvider);
    final amoled = ref.watch(amoledThemeProvider);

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
          l10n.skinSettingsTitle,
          style: theme.typeScale.labelMedium.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        SizedBox(height: theme.spacing.sm),
        M3EList(
          itemCount: AppSkinId.values.length,
          onTap: (index) => ref
              .read(appSkinProvider.notifier)
              .setSkin(AppSkinId.values[index]),
          itemBuilder: (context, index) {
            final option = AppSkinId.values[index];
            return M3EListItem(
              headline: skinLabel(l10n, option),
              supportingText: skinSupportingText(l10n, option),
              leading: M3EShapeContainer.square(
                width: theme.spacing.xxl * 1.5,
                height: theme.spacing.xxl * 1.5,
                color: scheme.secondaryContainer,
                child: Icon(skinIcon(option)),
              ),
              selected: skin == option,
              trailing: skin == option
                  ? Icon(M3EIcons.check, color: scheme.primary)
                  : null,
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
          itemCount: 4,
          onTap: (int index) {
            switch (index) {
              case 0:
                _pickColorPaletteStyle(context, ref);
              case 1:
                _pickColorSource(context, ref);
              case 2:
                _pickThemeIntensity(context, ref);
              case 3:
                ref.read(amoledThemeProvider.notifier).setEnabled(!amoled);
            }
          },
          itemBuilder: (context, index) {
            final icon = switch (index) {
              0 => M3EIcons.palette,
              1 => M3EIcons.image,
              2 => M3EIcons.tune,
              _ => M3EIcons.contrast,
            };
            final headline = switch (index) {
              0 => l10n.colorPaletteStyle,
              1 => l10n.colorSource,
              2 => l10n.themeIntensity,
              _ => l10n.amoledTheme,
            };
            final supporting = switch (index) {
              0 => colorPaletteStyleLabel(paletteStyle, l10n),
              1 => colorSourceLabel(colorSource, l10n),
              2 => themeIntensityLabel(intensity, l10n),
              _ => l10n.amoledThemeSupporting,
            };
            return M3EListItem(
              headline: headline,
              supportingText: supporting,
              leading: M3EShapeContainer.square(
                width: theme.spacing.xxl * 1.5,
                height: theme.spacing.xxl * 1.5,
                color: scheme.secondaryContainer,
                child: Icon(icon),
              ),
              trailing: index == 3
                  ? M3ESwitch(
                      value: amoled,
                      onChanged: (value) => ref
                          .read(amoledThemeProvider.notifier)
                          .setEnabled(value),
                    )
                  : null,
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

  Future<void> _pickColorSource(BuildContext context, WidgetRef ref) async {
    final source = await showColorSourcePicker(
      context,
      initial: ref.read(appColorSourceProvider),
    );
    if (!context.mounted || source == null) return;
    await ref.read(appColorSourceProvider.notifier).select(source);
  }

  Future<void> _pickThemeIntensity(BuildContext context, WidgetRef ref) async {
    final intensity = await showThemeIntensityPicker(
      context,
      initial: ref.read(appThemeIntensityProvider),
    );
    if (!context.mounted || intensity == null) return;
    await ref.read(appThemeIntensityProvider.notifier).select(intensity);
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
