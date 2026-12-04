// `CorePalette` is the type returned by the dynamic_color plugin. See
// material_you_color.dart for why the deprecation is intentionally suppressed.
// ignore_for_file: deprecated_member_use

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_color_utilities/material_color_utilities.dart' as mcu;
import 'package:material_ui/material_ui.dart';

import '../../widgets/player/cover_provider.dart';
import '../../widgets/settings/appearance_color_settings.dart';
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
class MaterialYouThemeHost extends ConsumerStatefulWidget {
  const MaterialYouThemeHost({
    super.key,
    required this.child,
    this.density = AppThemeDensity.compact,
    this.paletteStyle = AppColorPaletteStyle.system,
    this.colorSource = AppColorSource.system,
    this.intensity = AppThemeIntensity.standard,
    this.fallbackSeed = AppColorTokens.brandSeed,
  });

  final Widget child;
  final AppThemeDensity density;
  final AppColorPaletteStyle paletteStyle;
  final AppColorSource colorSource;
  final AppThemeIntensity intensity;
  final Color fallbackSeed;

  @override
  ConsumerState<MaterialYouThemeHost> createState() =>
      _MaterialYouThemeHostState();
}

class _MaterialYouThemeHostState extends ConsumerState<MaterialYouThemeHost>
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

    final PlaybackCover? albumCover =
        widget.colorSource == AppColorSource.albumArt
        ? ref.watch(playbackCoverProvider).value
        : null;
    final systemRoles = widget.paletteStyle == AppColorPaletteStyle.system
        ? _systemRoles?.forBrightness(brightness)
        : null;
    final variant = widget.paletteStyle.variant ?? AppColorVariant.tonalSpot;
    final fallbackSeed = widget.paletteStyle == AppColorPaletteStyle.system
        ? _accentColor ??
              _systemRoles?.forBrightness(brightness)['primary'] ??
              widget.fallbackSeed
        : widget.fallbackSeed;

    final M3EColorScheme? albumArtScheme = albumCover == null
        ? null
        : MaterialYouColorScheme.fromSeed(
            albumCover.coverColor,
            brightness: brightness,
            variant:
                widget.paletteStyle.variant ??
                MaterialYouColorScheme.artworkVariantForSeed(
                  albumCover.coverColor,
                ),
            contrastLevel: widget.intensity.contrastLevel,
            chromaMultiplier: widget.intensity.chromaMultiplier,
          );

    final bool useFinalSystemRoles =
        systemRoles != null &&
        systemRoles.isNotEmpty &&
        widget.intensity == AppThemeIntensity.standard;
    if (kDebugMode) {
      final source = albumArtScheme != null
          ? 'albumArt'
          : useFinalSystemRoles
          ? 'system'
          : systemRoles != null && systemRoles.isNotEmpty
          ? 'systemSeed'
          : _corePalette != null
          ? 'corePalette'
          : 'seed';
      debugPrint(
        '[theme] source=${widget.colorSource.name} resolved=$source '
        'brightness=${brightness.name} intensity=${widget.intensity.name}',
      );
    }
    final colorScheme =
        albumArtScheme ??
        (systemRoles != null && systemRoles.isNotEmpty
            ? MaterialYouColorScheme.fromSystemRoles(
                systemRoles,
                brightness: brightness,
              )
            : _corePalette != null
            ? MaterialYouColorScheme.fromCorePalette(
                _corePalette!,
                brightness: brightness,
                variant: variant,
                contrastLevel: widget.intensity.contrastLevel,
                chromaMultiplier: widget.intensity.chromaMultiplier,
              )
            : MaterialYouColorScheme.fromSeed(
                fallbackSeed,
                brightness: brightness,
                variant: variant,
                contrastLevel: widget.intensity.contrastLevel,
                chromaMultiplier: widget.intensity.chromaMultiplier,
              ));

    final data = AppTheme.build(
      brightness: brightness,
      colorScheme: MaterialYouColorScheme.expressiveSurfaces(colorScheme),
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemUiOverlayStyle(data.colorScheme.brightness),
      child: Theme(
        data: materialTheme,
        child: M3ETheme(data: data, child: widget.child),
      ),
    );
  }

  static SystemUiOverlayStyle _systemUiOverlayStyle(Brightness brightness) {
    final Brightness iconBrightness = brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: iconBrightness,
      systemNavigationBarIconBrightness: iconBrightness,
      statusBarBrightness: brightness,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    );
  }
}
