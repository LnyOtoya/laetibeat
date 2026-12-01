// `CorePalette` is the type returned by the dynamic_color plugin. See
// material_you_color.dart for why the deprecation is intentionally suppressed.
// ignore_for_file: deprecated_member_use

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_color_utilities/material_color_utilities.dart' as mcu;
import 'package:material_ui/material_ui.dart';

import '../tokens/app_color_tokens.dart';
import 'app_theme.dart';
import 'material_you_color.dart';
import 'system_color_source.dart';

/// Provides the app's [M3ETheme] from system colors or a selected MCU variant.
///
/// Following the system uses Android's finalized color roles when available.
/// Explicit variants are regenerated from the wallpaper-derived palette's
/// source color and fall back to the brand seed when it is unavailable.
/// Following the system falls back to the platform accent before the brand.
class MaterialYouThemeHost extends StatefulWidget {
  const MaterialYouThemeHost({
    super.key,
    required this.child,
    this.density = AppThemeDensity.compact,
    this.paletteStyle = AppColorPaletteStyle.system,
    this.contrastLevel = 0.0,
    this.fallbackSeed = AppColorTokens.brandSeed,
  });

  final Widget child;
  final AppThemeDensity density;
  final AppColorPaletteStyle paletteStyle;
  final double contrastLevel;
  final Color fallbackSeed;

  @override
  State<MaterialYouThemeHost> createState() => _MaterialYouThemeHostState();
}

class _MaterialYouThemeHostState extends State<MaterialYouThemeHost>
    with WidgetsBindingObserver {
  mcu.CorePalette? _corePalette;
  Color? _accentColor;
  SystemColorRoles? _systemRoles;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDynamicColors();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadDynamicColors();
    }
  }

  Future<void> _loadDynamicColors() async {
    final systemRoles = await SystemColorSource.load();
    mcu.CorePalette? corePalette;
    try {
      final palette = await DynamicColorPlugin.getCorePalette();
      corePalette = palette;
    } catch (_) {
      // System-following mode may still use the platform accent.
    }

    Color? accentColor;
    try {
      accentColor = await DynamicColorPlugin.getAccentColor();
    } catch (_) {
      // No system accent: keep the brand seed fallback.
    }

    if (!mounted) return;
    setState(() {
      if (systemRoles != null) _systemRoles = systemRoles;
      if (corePalette != null) _corePalette = corePalette;
      if (accentColor != null) _accentColor = accentColor;
    });
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;

    final systemRoles = widget.paletteStyle == AppColorPaletteStyle.system
        ? _systemRoles?.forBrightness(brightness)
        : null;
    final variant = widget.paletteStyle.variant ?? AppColorVariant.tonalSpot;
    final fallbackSeed = widget.paletteStyle == AppColorPaletteStyle.system
        ? _accentColor ??
              _systemRoles?.forBrightness(brightness)['primary'] ??
              widget.fallbackSeed
        : widget.fallbackSeed;
    if (kDebugMode) {
      final source = systemRoles != null && systemRoles.isNotEmpty
          ? 'system'
          : _corePalette != null
          ? 'corePalette'
          : 'seed';
      debugPrint(
        '[theme] dynamic source=$source brightness=${brightness.name}',
      );
    }
    final colorScheme = systemRoles != null && systemRoles.isNotEmpty
        ? MaterialYouColorScheme.fromSystemRoles(
            systemRoles,
            brightness: brightness,
          )
        : _corePalette != null
        ? MaterialYouColorScheme.fromCorePalette(
            _corePalette!,
            brightness: brightness,
            variant: variant,
            contrastLevel: widget.contrastLevel,
          )
        : MaterialYouColorScheme.fromSeed(
            fallbackSeed,
            brightness: brightness,
            variant: variant,
            contrastLevel: widget.contrastLevel,
          );

    final data = AppTheme.build(
      brightness: brightness,
      colorScheme: colorScheme,
      density: widget.density,
    );

    // `m3e_core` widgets (FAB / floating toolbar / icon buttons) read
    // `Theme.of(context)`, while `material_3_expressive` widgets read
    // `M3ETheme.of(context)`. Project the same dynamic scheme onto both so the
    // shell and the page components do not fall back to the brand seed.
    final baseMaterialTheme = Theme.of(context);
    final materialTheme = baseMaterialTheme.copyWith(
      colorScheme: data.colorScheme.toColorScheme(),
      textTheme: AppTheme.applyMaterialTextTypography(
        baseMaterialTheme.textTheme,
      ),
      primaryTextTheme: AppTheme.applyMaterialTextTypography(
        baseMaterialTheme.primaryTextTheme,
      ),
      scaffoldBackgroundColor: data.colorScheme.surface,
      canvasColor: data.colorScheme.surface,
    );

    return Theme(
      data: materialTheme,
      child: M3ETheme(data: data, child: widget.child),
    );
  }
}
