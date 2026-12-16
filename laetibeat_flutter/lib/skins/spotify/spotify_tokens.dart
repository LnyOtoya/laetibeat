import 'package:material_ui/material_ui.dart';

/// Spotify desktop 皮肤的设计 token。
///
/// 只用于 `SpotifySkin`。移动端继续使用 `lib/skins/expressive/design/` 下的
/// Material 3 Expressive token，两套体系不要互相引用。
abstract final class SpotifyTokens {
  // Colors
  static const Color backgroundBase = Color(0xFF121212);
  static const Color backgroundHighlight = Color(0xFF1F1F1F);
  static const Color backgroundPress = Color(0xFF000000);
  static const Color backgroundElevatedBase = Color(0xFF1F1F1F);
  static const Color backgroundElevatedHighlight = Color(0xFF2A2A2A);
  static const Color textBase = Color(0xFFFFFFFF);
  static const Color textSubdued = Color(0xFFB3B3B3);
  static const Color essentialSubdued = Color(0xFF7C7C7C);
  static const Color decorativeSubdued = Color(0xFF292929);
  static const Color green = Color(0xFF1ED760);
  static const Color greenHover = Color(0xFF3BE477);
  static const Color black = Color(0xFF000000);

  static const Color tintedBase = Color(0x1AFFFFFF);
  static const Color tintedHighlight = Color(0x24FFFFFF);

  // Shape
  static const double radiusBase = 4;
  static const double radiusLarger = 6;
  static const double radiusLarger2 = 8;
  static const BorderRadius radiusBaseAll = BorderRadius.all(
    Radius.circular(radiusBase),
  );
  static const BorderRadius radiusLargerAll = BorderRadius.all(
    Radius.circular(radiusLarger),
  );
  static const BorderRadius radiusLarger2All = BorderRadius.all(
    Radius.circular(radiusLarger2),
  );

  // Layout
  static const double topBarHeight = 64;
  static const double playerBarHeight = 72;
  static const double sidebarWidth = 280;
  static const double sidebarCollapsedWidth = 72;
  static const double rightPanelWidth = 320;
  static const double rightPanelMinWidth = 280;
  static const double rightPanelMaxWidth = 420;
  static const double panelGap = 8;
  static const double mainMinWidth = 400;
  static const double pageHorizontalPadding = 24;

  // Type
  static const String fontFamily = 'Figtree';
}
