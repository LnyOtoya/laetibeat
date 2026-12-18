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
  static const Color backgroundCard = Color(0xFF181818);
  static const Color backgroundCardHover = Color(0xFF282828);
  static const Color homeChipsScrolled = Color(0xFF292932);
  static const Color lyricsBackground = Color(0xFF535353);
  static const Color sliderTrack = Color(0xFF4D4D4D);
  static const Color toggleOff = Color(0xFF535353);
  static const Color toggleOffHover = Color(0xFFB3B3B3);
  static const Color toggleOn = Color(0xFF1DB954);
  static const Color toggleOnHover = green;
  static const Color borderSubtle = Color(0x1AFFFFFF);
  static const Color borderFaint = Color(0x0DFFFFFF);
  static const Color tileDecoration = Color(0x26FFFFFF);

  // Shadows
  static const BoxShadow cardShadow = BoxShadow(
    color: Color(0x80000000),
    blurRadius: 24,
    offset: Offset(0, 8),
  );
  static const BoxShadow heroShadow = BoxShadow(
    color: Color(0x80000000),
    blurRadius: 60,
    offset: Offset(0, 4),
  );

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
  static const double pagePaddingTop = 8;
  static const double pagePaddingBottom = 32;

  // Shared chrome (reference/ytspot styles.css)
  static const double topBarPaddingLeft = 80;
  static const double topBarNavWidth = 120;
  static const double topBarCenterMaxWidth = 546;
  static const double searchBoxHeight = 48;
  static const double homeButtonSize = 48;
  static const double avatarSize = 48;
  static const double iconButtonSize = 32;

  // Library
  static const double libraryHeaderHeight = 56;
  static const double chipHeight = 32;
  static const double librarySearchHeight = 32;
  static const double libraryItemArtworkSize = 48;
  static const double libraryItemPadding = 8;
  static const double libraryCompactMinHeight = 32;
  static const double libraryGridMinTileWidth = 112;
  static const double shelfCardPadding = 12;
  // Card = artwork (column - 24) + padding (24) + gap (8) + title (20) +
  // gap (4) + two subtitle lines (2 * 20 rendered with test font metrics).
  static const double shelfCardExtraHeight = 72;

  // Track table
  static const double trackHeaderHeight = 36;
  static const double trackHeaderMarginBottom = 16;
  static const double trackRowHeight = 56;
  static const double trackRowHorizontalPadding = 16;
  static const double trackNumWidth = 16;
  static const double trackArtworkSize = 40;
  static const double trackLikeWidth = 24;
  static const double trackDurationWidth = 48;
  static const double trackMoreWidth = 24;
  static const double trackColumnGap = 16;

  // Now Playing / Queue
  static const double rightPanelHeaderHeight = 56;
  static const double npCardPadding = 16;
  static const double npLyricsMaxHeight = 177;
  static const double npTitleSize = 24;
  static const double queueRowArtworkSize = 48;

  // Player bar
  static const double playerArtworkSize = 56;
  static const double playerTimeWidth = 50;
  static const double playerVolumeSliderWidth = 93;
  static const double playerVolumeHideWidth = 1080;

  // Settings
  static const double settingsMaxWidth = 900;

  // Type
  static const String fontFamily = 'Figtree';
}
