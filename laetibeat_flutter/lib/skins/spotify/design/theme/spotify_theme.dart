import 'package:material_ui/material_ui.dart';

import '../tokens/spotify_tokens.dart';

/// Spotify 桌面皮肤固定的深色主题。
///
/// 不使用 Material You / 动态取色；这是桌面皮肤自己的视觉体系。
abstract final class SpotifyTheme {
  static ThemeData get data {
    const scheme = ColorScheme.dark(
      primary: SpotifyTokens.green,
      onPrimary: SpotifyTokens.black,
      secondary: SpotifyTokens.green,
      onSecondary: SpotifyTokens.black,
      surface: SpotifyTokens.backgroundBase,
      onSurface: SpotifyTokens.textBase,
      surfaceContainerHighest: SpotifyTokens.backgroundHighlight,
      onSurfaceVariant: SpotifyTokens.textSubdued,
      outline: SpotifyTokens.decorativeSubdued,
    );

    return ThemeData(
      useMaterial3: true,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: SpotifyTokens.backgroundBase,
      canvasColor: SpotifyTokens.backgroundBase,
      fontFamily: SpotifyTokens.fontFamily,
      splashFactory: InkRipple.splashFactory,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
          color: SpotifyTokens.textBase,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: SpotifyTokens.textBase,
        ),
        headlineSmall: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: SpotifyTokens.textBase,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: SpotifyTokens.textBase,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: SpotifyTokens.textBase,
        ),
        titleSmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: SpotifyTokens.textBase,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: SpotifyTokens.textBase),
        bodyMedium: TextStyle(fontSize: 14, color: SpotifyTokens.textBase),
        bodySmall: TextStyle(fontSize: 12, color: SpotifyTokens.textSubdued),
        labelLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: SpotifyTokens.textBase,
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: SpotifyTokens.textSubdued,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: SpotifyTokens.textSubdued,
        ),
      ),
      iconTheme: const IconThemeData(
        color: SpotifyTokens.textSubdued,
        size: 20,
      ),
      dividerColor: Colors.white12,
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        isDense: true,
        hintStyle: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 16),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: SpotifyTokens.backgroundElevatedHighlight,
          borderRadius: SpotifyTokens.radiusBaseAll,
        ),
        textStyle: const TextStyle(color: SpotifyTokens.textBase, fontSize: 14),
      ),
    );
  }
}
