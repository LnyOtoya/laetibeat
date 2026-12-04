// `CorePalette` is still the type returned by the dynamic_color plugin even
// though material_color_utilities marks it as deprecated in favour of
// DynamicScheme. The conversion below immediately projects it into a
// DynamicScheme so the rest of the pipeline uses the current API.
// ignore_for_file: deprecated_member_use

import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_color_utilities/material_color_utilities.dart' as mcu;
import 'package:material_ui/material_ui.dart';

/// Material You scheme variants exposed by the official Google color
/// utilities. `tonalSpot` is the Android 12/13 default.
enum AppColorVariant {
  tonalSpot,
  fidelity,
  content,
  vibrant,
  expressive,
  neutral,
  monochrome,
  rainbow,
  fruitSalad,
}

/// User-facing palette choice. [system] preserves the OS-provided scheme;
/// the other values derive a Material palette from the wallpaper color.
enum AppColorPaletteStyle {
  system,
  tonalSpot,
  fidelity,
  content,
  vibrant,
  expressive,
  neutral,
  monochrome,
  rainbow,
  fruitSalad;

  AppColorVariant? get variant => switch (this) {
    AppColorPaletteStyle.system => null,
    AppColorPaletteStyle.tonalSpot => AppColorVariant.tonalSpot,
    AppColorPaletteStyle.fidelity => AppColorVariant.fidelity,
    AppColorPaletteStyle.content => AppColorVariant.content,
    AppColorPaletteStyle.vibrant => AppColorVariant.vibrant,
    AppColorPaletteStyle.expressive => AppColorVariant.expressive,
    AppColorPaletteStyle.neutral => AppColorVariant.neutral,
    AppColorPaletteStyle.monochrome => AppColorVariant.monochrome,
    AppColorPaletteStyle.rainbow => AppColorVariant.rainbow,
    AppColorPaletteStyle.fruitSalad => AppColorVariant.fruitSalad,
  };

  static AppColorPaletteStyle fromName(String? value) {
    for (final style in values) {
      if (style.name == value) return style;
    }
    return AppColorPaletteStyle.system;
  }
}

/// Builds a complete [M3EColorScheme] from the official Material Color
/// Utilities (MCU) dynamic schemes.
///
/// This intentionally bypasses Flutter's `ColorScheme.fromSeed`-only path for
/// palette generation: every role, including the `surfaceContainer*` family,
/// is resolved from a single [mcu.DynamicScheme].
abstract final class MaterialYouColorScheme {
  static M3EColorScheme fromSeed(
    Color seed, {
    Brightness brightness = Brightness.light,
    AppColorVariant variant = AppColorVariant.tonalSpot,
    double contrastLevel = 0.0,
    double chromaMultiplier = 1.0,
  }) {
    final scheme = _schemeFromSeed(
      seed: seed,
      brightness: brightness,
      variant: variant,
      contrastLevel: contrastLevel,
      chromaMultiplier: chromaMultiplier,
    );
    return _toExpressive(scheme);
  }

  /// Builds a variant-specific scheme from the wallpaper-derived core palette.
  ///
  /// The palette's primary key color retains the wallpaper's source hue and
  /// chroma; the selected variant then generates its own tonal palettes.
  static M3EColorScheme fromCorePalette(
    mcu.CorePalette palette, {
    Brightness brightness = Brightness.light,
    AppColorVariant variant = AppColorVariant.tonalSpot,
    double contrastLevel = 0.0,
    double chromaMultiplier = 1.0,
  }) {
    return fromSeed(
      Color(palette.primary.keyColor.toInt()),
      brightness: brightness,
      variant: variant,
      contrastLevel: contrastLevel,
      chromaMultiplier: chromaMultiplier,
    );
  }

  /// Builds the expressive scheme from final Android system roles.
  ///
  /// Android/Compose reads finalized resource values such as
  /// `system_primary_light`; they are more accurate than re-deriving every
  /// accent from the CorePalette. Missing roles fall back to a seed scheme.
  static M3EColorScheme fromSystemRoles(
    Map<String, Color> roles, {
    required Brightness brightness,
  }) {
    final primary = roles['primary'] ?? const Color(0xFF6750A4);
    final base = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
    );

    final resolved = base.copyWith(
      primary: roles['primary'],
      onPrimary: roles['onPrimary'],
      primaryContainer: roles['primaryContainer'],
      onPrimaryContainer: roles['onPrimaryContainer'],
      secondary: roles['secondary'],
      onSecondary: roles['onSecondary'],
      secondaryContainer: roles['secondaryContainer'],
      onSecondaryContainer: roles['onSecondaryContainer'],
      tertiary: roles['tertiary'],
      onTertiary: roles['onTertiary'],
      tertiaryContainer: roles['tertiaryContainer'],
      onTertiaryContainer: roles['onTertiaryContainer'],
      error: roles['error'],
      onError: roles['onError'],
      errorContainer: roles['errorContainer'],
      onErrorContainer: roles['onErrorContainer'],
      surface: roles['surface'],
      onSurface: roles['onSurface'],
      onSurfaceVariant: roles['onSurfaceVariant'],
      surfaceContainerLowest: roles['surfaceContainerLowest'],
      surfaceContainerLow: roles['surfaceContainerLow'],
      surfaceContainer: roles['surfaceContainer'],
      surfaceContainerHigh: roles['surfaceContainerHigh'],
      surfaceContainerHighest: roles['surfaceContainerHighest'],
      surfaceDim: roles['surfaceDim'],
      surfaceBright: roles['surfaceBright'],
      outline: roles['outline'],
      outlineVariant: roles['outlineVariant'],
      inverseSurface: roles['inverseSurface'],
      onInverseSurface: roles['onInverseSurface'],
      inversePrimary: roles['inversePrimary'],
      shadow: roles['shadow'],
      scrim: roles['scrim'],
      surfaceTint: roles['surfaceTint'],
    );

    return M3EColorScheme.fromColorScheme(resolved).harmonized();
  }

  /// Applies Rhythm's expressive surface remap to a resolved scheme.
  ///
  /// Light: page surface uses the low container; lowest/container become white.
  /// Dark: page surface uses the lowest container (deepest neutral).
  static M3EColorScheme expressiveSurfaces(M3EColorScheme base) {
    if (base.brightness == Brightness.dark) {
      return base.copyWith(surface: base.surfaceContainerLowest);
    }
    return base.copyWith(
      surface: base.surfaceContainerLow,
      surfaceContainerLowest: const Color(0xFFFFFFFF),
      surfaceContainer: const Color(0xFFFFFFFF),
    );
  }

  /// Applies pure-black AMOLED surfaces for dark themes.
  ///
  /// Light themes are returned unchanged; AMOLED is a dark-only treatment.
  static M3EColorScheme amoledSurfaces(M3EColorScheme base) {
    if (base.brightness != Brightness.dark) return base;
    return base.copyWith(
      surface: const Color(0xFF000000),
      surfaceContainerLowest: const Color(0xFF000000),
      surfaceContainerLow: const Color(0xFF0A0A0A),
      surfaceContainer: const Color(0xFF121212),
      surfaceContainerHigh: const Color(0xFF1E1E1E),
      surfaceContainerHighest: const Color(0xFF2A2A2A),
      surfaceDim: const Color(0xFF000000),
      surfaceBright: const Color(0xFF2A2A2A),
    );
  }

  /// Automatic scheme style for an artwork-derived seed.
  ///
  /// Neutral artwork stays monochrome; saturated artwork gets Vibrant;
  /// the middle ground uses TonalSpot.
  static AppColorVariant artworkVariantForSeed(Color seed) {
    final hct = mcu.Hct.fromInt(seed.toARGB32());
    if (hct.chroma <= 8.0) return AppColorVariant.monochrome;
    if (hct.chroma > 18.0) return AppColorVariant.vibrant;
    return AppColorVariant.tonalSpot;
  }

  static mcu.DynamicScheme _schemeFromSeed({
    required Color seed,
    required Brightness brightness,
    required AppColorVariant variant,
    required double contrastLevel,
    required double chromaMultiplier,
  }) {
    final rawSource = mcu.Hct.fromInt(seed.toARGB32());
    final source = _applyChromaMultiplier(rawSource, chromaMultiplier);
    final isDark = brightness == Brightness.dark;
    final level = contrastLevel.clamp(-1.0, 1.0);

    return switch (variant) {
      AppColorVariant.tonalSpot => mcu.SchemeTonalSpot(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
      AppColorVariant.fidelity => mcu.SchemeFidelity(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
      AppColorVariant.content => mcu.SchemeContent(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
      AppColorVariant.vibrant => mcu.SchemeVibrant(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
      AppColorVariant.expressive => mcu.SchemeExpressive(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
      AppColorVariant.neutral => mcu.SchemeNeutral(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
      AppColorVariant.monochrome => mcu.SchemeMonochrome(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
      AppColorVariant.rainbow => mcu.SchemeRainbow(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
      AppColorVariant.fruitSalad => mcu.SchemeFruitSalad(
        sourceColorHct: source,
        isDark: isDark,
        contrastLevel: level,
      ),
    };
  }

  /// Applies the theme-intensity chroma multiplier while preserving hue/tone.
  static mcu.Hct _applyChromaMultiplier(mcu.Hct source, double multiplier) {
    if (multiplier == 1.0 || source.chroma <= 0.0) return source;
    return mcu.Hct.from(
      source.hue,
      (source.chroma * multiplier).clamp(0.0, 150.0),
      source.tone,
    );
  }

  /// Resolves every Material role from [scheme] into a Material [ColorScheme],
  /// then adapts it to the expressive role set.
  static M3EColorScheme _toExpressive(mcu.DynamicScheme scheme) {
    final brightness = scheme.isDark ? Brightness.dark : Brightness.light;

    // The seed call only provides a fully populated base object; every role
    // below is immediately replaced by the official DynamicScheme value.
    final base = ColorScheme.fromSeed(
      seedColor: Color(scheme.primary),
      brightness: brightness,
      contrastLevel: scheme.contrastLevel,
    );

    final resolved = base.copyWith(
      primary: Color(scheme.primary),
      onPrimary: Color(scheme.onPrimary),
      primaryContainer: Color(scheme.primaryContainer),
      onPrimaryContainer: Color(scheme.onPrimaryContainer),
      secondary: Color(scheme.secondary),
      onSecondary: Color(scheme.onSecondary),
      secondaryContainer: Color(scheme.secondaryContainer),
      onSecondaryContainer: Color(scheme.onSecondaryContainer),
      tertiary: Color(scheme.tertiary),
      onTertiary: Color(scheme.onTertiary),
      tertiaryContainer: Color(scheme.tertiaryContainer),
      onTertiaryContainer: Color(scheme.onTertiaryContainer),
      error: Color(scheme.error),
      onError: Color(scheme.onError),
      errorContainer: Color(scheme.errorContainer),
      onErrorContainer: Color(scheme.onErrorContainer),
      surface: Color(scheme.surface),
      onSurface: Color(scheme.onSurface),
      surfaceDim: Color(scheme.surfaceDim),
      surfaceBright: Color(scheme.surfaceBright),
      surfaceContainerLowest: Color(scheme.surfaceContainerLowest),
      surfaceContainerLow: Color(scheme.surfaceContainerLow),
      surfaceContainer: Color(scheme.surfaceContainer),
      surfaceContainerHigh: Color(scheme.surfaceContainerHigh),
      surfaceContainerHighest: Color(scheme.surfaceContainerHighest),
      onSurfaceVariant: Color(scheme.onSurfaceVariant),
      outline: Color(scheme.outline),
      outlineVariant: Color(scheme.outlineVariant),
      inverseSurface: Color(scheme.inverseSurface),
      onInverseSurface: Color(scheme.inverseOnSurface),
      inversePrimary: Color(scheme.inversePrimary),
      shadow: Color(scheme.shadow),
      scrim: Color(scheme.scrim),
      surfaceTint: Color(scheme.surfaceTint),
    );

    return M3EColorScheme.fromColorScheme(resolved).harmonized();
  }
}

/// 详情页内容底色。
///
/// 以封面派生的 `secondaryContainer` 为基准，保留色相与彩度、把 tone 压低，
/// 保证比 tonal 按钮和列表卡片更深，同时仍然带封面颜色。
Color detailContentColor(M3EColorScheme scheme, {double toneDelta = 14}) {
  final Color base = scheme.secondaryContainer;
  final mcu.Hct hct = mcu.Hct.fromInt(base.toARGB32());
  final double target = (hct.tone - toneDelta).clamp(0.0, 100.0).toDouble();
  if (target >= hct.tone) return base;
  hct.tone = target;
  return Color(hct.toInt());
}

/// Interpolates two [M3EColorScheme]s for animated cover/theme transitions.
class M3EColorSchemeTween extends Tween<M3EColorScheme> {
  M3EColorSchemeTween({super.begin, super.end});

  @override
  M3EColorScheme lerp(double t) {
    final M3EColorScheme? from = begin;
    final M3EColorScheme? to = end;
    if (from == null) return to!;
    if (to == null) return from;
    if (t <= 0) return from;
    if (t >= 1) return to;

    Color blend(Color a, Color b) => Color.lerp(a, b, t)!;
    return from.copyWith(
      brightness: t < 0.5 ? from.brightness : to.brightness,
      primary: blend(from.primary, to.primary),
      onPrimary: blend(from.onPrimary, to.onPrimary),
      primaryContainer: blend(from.primaryContainer, to.primaryContainer),
      onPrimaryContainer: blend(from.onPrimaryContainer, to.onPrimaryContainer),
      secondary: blend(from.secondary, to.secondary),
      onSecondary: blend(from.onSecondary, to.onSecondary),
      secondaryContainer: blend(from.secondaryContainer, to.secondaryContainer),
      onSecondaryContainer: blend(
        from.onSecondaryContainer,
        to.onSecondaryContainer,
      ),
      tertiary: blend(from.tertiary, to.tertiary),
      onTertiary: blend(from.onTertiary, to.onTertiary),
      tertiaryContainer: blend(from.tertiaryContainer, to.tertiaryContainer),
      onTertiaryContainer: blend(
        from.onTertiaryContainer,
        to.onTertiaryContainer,
      ),
      error: blend(from.error, to.error),
      onError: blend(from.onError, to.onError),
      errorContainer: blend(from.errorContainer, to.errorContainer),
      onErrorContainer: blend(from.onErrorContainer, to.onErrorContainer),
      surface: blend(from.surface, to.surface),
      onSurface: blend(from.onSurface, to.onSurface),
      onSurfaceVariant: blend(from.onSurfaceVariant, to.onSurfaceVariant),
      surfaceContainerLowest: blend(
        from.surfaceContainerLowest,
        to.surfaceContainerLowest,
      ),
      surfaceContainerLow: blend(
        from.surfaceContainerLow,
        to.surfaceContainerLow,
      ),
      surfaceContainer: blend(from.surfaceContainer, to.surfaceContainer),
      surfaceContainerHigh: blend(
        from.surfaceContainerHigh,
        to.surfaceContainerHigh,
      ),
      surfaceContainerHighest: blend(
        from.surfaceContainerHighest,
        to.surfaceContainerHighest,
      ),
      surfaceDim: blend(from.surfaceDim, to.surfaceDim),
      surfaceBright: blend(from.surfaceBright, to.surfaceBright),
      inverseSurface: blend(from.inverseSurface, to.inverseSurface),
      onInverseSurface: blend(from.onInverseSurface, to.onInverseSurface),
      inversePrimary: blend(from.inversePrimary, to.inversePrimary),
      outline: blend(from.outline, to.outline),
      outlineVariant: blend(from.outlineVariant, to.outlineVariant),
      shadow: blend(from.shadow, to.shadow),
      scrim: blend(from.scrim, to.scrim),
      surfaceTint: blend(from.surfaceTint, to.surfaceTint),
      emphasis: blend(from.emphasis, to.emphasis),
      onEmphasis: blend(from.onEmphasis, to.onEmphasis),
      info: blend(from.info, to.info),
      success: blend(from.success, to.success),
      warning: blend(from.warning, to.warning),
      danger: blend(from.danger, to.danger),
      surfaceStrong: blend(from.surfaceStrong, to.surfaceStrong),
      onSurfaceStrong: blend(from.onSurfaceStrong, to.onSurfaceStrong),
      outlineStrong: blend(from.outlineStrong, to.outlineStrong),
    );
  }
}
