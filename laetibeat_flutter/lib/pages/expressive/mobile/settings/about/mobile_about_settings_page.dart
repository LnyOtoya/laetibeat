import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/components/navigation/app_page_bar.dart';
import '../../../../../shared/layout/app_bottom_inset.dart';
import '../../../../../widgets/settings/about_settings.dart';

/// 移动端「关于」页：版本、开源许可、第三方声明入口。
class MobileAboutSettingsPage extends StatelessWidget {
  const MobileAboutSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final bottomInset = AppBottomInsetScope.bottomInsetOf(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppPageBar.settings(
        title: '关于',
        backgroundColor: theme.colorScheme.surface,
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(0, 0, 0, 16 + bottomInset),
          child: const AboutSettings(showTitle: false),
        ),
      ),
    );
  }
}
