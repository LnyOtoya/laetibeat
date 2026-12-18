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

import '../../../../features/player/cover_provider.dart';
import '../../../../features/settings/appearance_color_settings.dart';
import 'artwork_scheme_cache.dart';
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
    this.amoled = false,
    this.fallbackSeed = AppColorTokens.brandSeed,
  });

  final Widget child;
  final AppThemeDensity density;
  final AppColorPaletteStyle paletteStyle;
  final AppColorSource colorSource;
  final AppThemeIntensity intensity;
  final bool amoled;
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
        : ArtworkSchemeCache.instance.resolve(
            Object.hash(
              albumCover.coverColor,
              albumCover.isMonochrome,
              brightness,
              widget.paletteStyle,
              widget.intensity,
              0x484F5354, // host scheme, distinct from the player accent cache
            ),
            () => MaterialYouColorScheme.fromSeed(
              albumCover.coverColor,
              brightness: brightness,
              variant:
                  widget.paletteStyle.variant ??
                  MaterialYouColorScheme.artworkVariantForSeed(
                    albumCover.coverColor,
                  ),
              contrastLevel: widget.intensity.contrastLevel,
              chromaMultiplier: widget.intensity.chromaMultiplier,
            ),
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

    final expressive = MaterialYouColorScheme.expressiveSurfaces(colorScheme);
    final target = widget.amoled
        ? MaterialYouColorScheme.amoledSurfaces(expressive)
        : expressive;
    return _AnimatedMaterialYouTheme(
      target: target,
      schemeSignature: _schemeSignature(target),
      materialBaseTheme: Theme.of(context),
      density: widget.density,
      child: widget.child,
    );
  }

  static int _schemeSignature(M3EColorScheme scheme) {
    return Object.hashAll(<Object?>[
      scheme.brightness,
      scheme.primary,
      scheme.onPrimary,
      scheme.primaryContainer,
      scheme.secondary,
      scheme.secondaryContainer,
      scheme.tertiary,
      scheme.tertiaryContainer,
      scheme.error,
      scheme.surface,
      scheme.surfaceContainerLowest,
      scheme.surfaceContainerLow,
      scheme.surfaceContainer,
      scheme.surfaceContainerHigh,
      scheme.surfaceContainerHighest,
      scheme.onSurface,
      scheme.onSurfaceVariant,
      scheme.outline,
      scheme.emphasis,
      scheme.info,
      scheme.success,
      scheme.warning,
      scheme.danger,
    ]);
  }
}

/// Animates the host palette when the system wallpaper / cover source changes.
///
/// The target scheme is computed synchronously from the already-loaded tokens;
/// this controller only interpolates the resolved roles over ~380ms.
class _AnimatedMaterialYouTheme extends StatefulWidget {
  const _AnimatedMaterialYouTheme({
    required this.target,
    required this.schemeSignature,
    required this.materialBaseTheme,
    required this.density,
    required this.child,
  });

  final M3EColorScheme target;
  final int schemeSignature;
  final ThemeData materialBaseTheme;
  final AppThemeDensity density;
  final Widget child;

  @override
  State<_AnimatedMaterialYouTheme> createState() =>
      _AnimatedMaterialYouThemeState();
}

class _AnimatedMaterialYouThemeState extends State<_AnimatedMaterialYouTheme>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 380);

  late M3EColorScheme _from;
  late M3EColorScheme _to;
  late M3EColorSchemeTween _tween;
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _from = widget.target;
    _to = widget.target;
    _tween = M3EColorSchemeTween(begin: _from, end: _to);
    _controller = AnimationController(vsync: this, duration: _duration);
    _controller.value = 1;
  }

  @override
  void didUpdateWidget(covariant _AnimatedMaterialYouTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.schemeSignature == widget.schemeSignature) return;
    _from = _currentScheme;
    _to = widget.target;
    _tween = M3EColorSchemeTween(begin: _from, end: _to);
    _controller.forward(from: 0);
  }

  M3EColorScheme get _currentScheme {
    return _tween.transform(Curves.easeInOutCubic.transform(_controller.value));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final M3EColorScheme scheme = _currentScheme;
        final data = AppTheme.build(
          brightness: scheme.brightness,
          colorScheme: scheme,
          density: widget.density,
        );
        final baseMaterialTheme = widget.materialBaseTheme;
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
            child: M3ETheme(data: data, child: child!),
          ),
        );
      },
    );
  }
}

SystemUiOverlayStyle _systemUiOverlayStyle(Brightness brightness) {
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
