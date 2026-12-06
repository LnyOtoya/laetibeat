import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../app/app_mode.dart';
import '../../../widgets/library_browser.dart';
import '../desktop_navigation.dart';
import '../home/home_content.dart';
import '../search/search_view.dart';
import '../settings/desktop_settings_page.dart';
import 'desktop_placeholder_page.dart';

/// 桌面中间内容区。
///
/// 网易云模式的内容页尚未接入，先显示明确占位；本地 / Subsonic 继续使用
/// 现有桌面内容组件。所有模式都通过这里切换，避免把模式判断散落到 Shell。
class DesktopContent extends StatelessWidget {
  const DesktopContent({
    super.key,
    required this.mode,
    required this.destination,
  });

  final AppMode mode;
  final DesktopDestination destination;

  @override
  Widget build(BuildContext context) {
    if (destination == DesktopDestination.settings) {
      return const DesktopSettingsPage();
    }

    return switch (mode) {
      AppMode.netease || AppMode.qq => DesktopPlaceholderPage(
        mode: mode,
        destination: destination,
      ),
      AppMode.local || AppMode.subsonic => _legacyContent(context),
    };
  }

  Widget _legacyContent(BuildContext context) {
    final theme = M3ETheme.of(context);
    final padding = EdgeInsets.all(theme.spacing.md);

    return switch (destination) {
      DesktopDestination.home => Padding(
        padding: padding,
        child: const HomeContent(),
      ),
      DesktopDestination.search => SearchView(
        layoutBuilder: (context, content) =>
            Padding(padding: padding, child: content),
      ),
      DesktopDestination.library => Padding(
        padding: padding,
        child: const SizedBox.expand(child: LibraryBrowser()),
      ),
      DesktopDestination.settings => const DesktopSettingsPage(),
      _ => DesktopPlaceholderPage(mode: mode, destination: destination),
    };
  }
}
