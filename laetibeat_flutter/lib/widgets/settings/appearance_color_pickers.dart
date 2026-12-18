import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../features/settings/appearance_color_settings.dart';
import '../../features/settings/theme_mode.dart';
import '../../l10n/generated/app_localizations.dart';

String colorSourceLabel(AppColorSource source, AppLocalizations l10n) {
  return switch (source) {
    AppColorSource.system => l10n.colorSourceSystem,
    AppColorSource.albumArt => l10n.colorSourceAlbumArt,
  };
}

String themeIntensityLabel(AppThemeIntensity intensity, AppLocalizations l10n) {
  return switch (intensity) {
    AppThemeIntensity.standard => l10n.themeIntensityStandard,
    AppThemeIntensity.medium => l10n.themeIntensityMedium,
    AppThemeIntensity.vivid => l10n.themeIntensityVivid,
  };
}

Future<AppColorSource?> showColorSourcePicker(
  BuildContext context, {
  required AppColorSource initial,
}) async {
  final l10n = AppLocalizations.of(context);
  final options = AppColorSource.values
      .map((source) => colorSourceLabel(source, l10n))
      .toList();
  final picked = await M3EDialog.showSelectionScreen(
    context,
    title: l10n.colorSourceDialogTitle,
    options: options,
    initialSelection: <String>[colorSourceLabel(initial, l10n)],
    icon: const Icon(M3EIcons.image),
  );
  if (!context.mounted || picked == null || picked.isEmpty) return null;
  final index = options.indexOf(picked.first);
  return index < 0 ? null : AppColorSource.values[index];
}

Future<AppThemeIntensity?> showThemeIntensityPicker(
  BuildContext context, {
  required AppThemeIntensity initial,
}) async {
  final l10n = AppLocalizations.of(context);
  final options = AppThemeIntensity.values
      .map((intensity) => themeIntensityLabel(intensity, l10n))
      .toList();
  final picked = await M3EDialog.showSelectionScreen(
    context,
    title: l10n.themeIntensityDialogTitle,
    options: options,
    initialSelection: <String>[themeIntensityLabel(initial, l10n)],
    icon: const Icon(M3EIcons.tune),
  );
  if (!context.mounted || picked == null || picked.isEmpty) return null;
  final index = options.indexOf(picked.first);
  return index < 0 ? null : AppThemeIntensity.values[index];
}

String themeModeLabel(AppLocalizations l10n, AppThemeMode mode) {
  return switch (mode) {
    AppThemeMode.light => l10n.themeLight,
    AppThemeMode.dark => l10n.themeDark,
    AppThemeMode.system => l10n.themeSystem,
  };
}

Future<void> pickColorSource(BuildContext context, WidgetRef ref) async {
  final source = await showColorSourcePicker(
    context,
    initial: ref.read(appColorSourceProvider),
  );
  if (!context.mounted || source == null) return;
  await ref.read(appColorSourceProvider.notifier).select(source);
}

Future<void> pickThemeIntensity(BuildContext context, WidgetRef ref) async {
  final intensity = await showThemeIntensityPicker(
    context,
    initial: ref.read(appThemeIntensityProvider),
  );
  if (!context.mounted || intensity == null) return;
  await ref.read(appThemeIntensityProvider.notifier).select(intensity);
}
