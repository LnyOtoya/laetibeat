import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/design/theme/material_you_color.dart';
import 'package:laetibeat/l10n/generated/app_localizations.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import 'persistence.dart';

const String kColorPaletteStyleKey = 'appearance.color_palette_style';

class ColorPaletteStyleNotifier extends Notifier<AppColorPaletteStyle> {
  @override
  AppColorPaletteStyle build() {
    final saved = ref
        .read(sharedPreferencesProvider)
        .getString(kColorPaletteStyleKey);
    return AppColorPaletteStyle.fromName(saved);
  }

  Future<void> setStyle(AppColorPaletteStyle style) async {
    if (style == state) return;
    state = style;
    await ref
        .read(sharedPreferencesProvider)
        .setString(kColorPaletteStyleKey, style.name);
  }
}

final colorPaletteStyleProvider =
    NotifierProvider<ColorPaletteStyleNotifier, AppColorPaletteStyle>(
      ColorPaletteStyleNotifier.new,
    );

String colorPaletteStyleLabel(
  AppColorPaletteStyle style,
  AppLocalizations l10n,
) {
  return switch (style) {
    AppColorPaletteStyle.system => l10n.colorPaletteSystem,
    AppColorPaletteStyle.tonalSpot => l10n.colorPaletteTonalSpot,
    AppColorPaletteStyle.fidelity => l10n.colorPaletteFidelity,
    AppColorPaletteStyle.content => l10n.colorPaletteContent,
    AppColorPaletteStyle.vibrant => l10n.colorPaletteVibrant,
    AppColorPaletteStyle.expressive => l10n.colorPaletteExpressive,
    AppColorPaletteStyle.neutral => l10n.colorPaletteNeutral,
    AppColorPaletteStyle.monochrome => l10n.colorPaletteMonochrome,
    AppColorPaletteStyle.rainbow => l10n.colorPaletteRainbow,
    AppColorPaletteStyle.fruitSalad => l10n.colorPaletteFruitSalad,
  };
}

Future<AppColorPaletteStyle?> showColorPaletteStylePicker(
  BuildContext context, {
  required AppColorPaletteStyle initial,
}) async {
  final l10n = AppLocalizations.of(context);
  final styles = AppColorPaletteStyle.values;
  final labels = styles
      .map((style) => colorPaletteStyleLabel(style, l10n))
      .toList();
  final picked = await M3EDialog.showSelectionScreen(
    context,
    title: l10n.colorPaletteStyleDialogTitle,
    options: labels,
    initialSelection: <String>[colorPaletteStyleLabel(initial, l10n)],
    icon: const Icon(M3EIcons.palette),
  );
  if (!context.mounted || picked == null || picked.isEmpty) return null;
  final index = labels.indexOf(picked.first);
  return index < 0 ? null : styles[index];
}
