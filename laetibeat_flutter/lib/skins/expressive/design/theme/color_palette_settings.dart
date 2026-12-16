import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../features/settings/persistence.dart';
import 'material_you_color.dart';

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
