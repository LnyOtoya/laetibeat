import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../animations.dart';
import '../../../../widgets/settings/settings_provider.dart';
import '../../../../widgets/settings/settings_section.dart';
import '../layout/two_pane_layout.dart';
import 'settings_content.dart';

class DesktopSettingsPage extends ConsumerStatefulWidget {
  const DesktopSettingsPage({super.key});

  @override
  ConsumerState<DesktopSettingsPage> createState() =>
      _DesktopSettingsPageState();
}

class _DesktopSettingsPageState extends ConsumerState<DesktopSettingsPage> {
  /// 窄窗口下分类列表与详情不能同时显示，用内部状态切换。
  bool _showCompactDetail = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (!useSinglePaneLayout(context, constraints.maxWidth)) {
          return const TwoPaneLayout(
            leftFlex: 2,
            rightFlex: 3,
            left: SettingsSection(),
            right: _DesktopSettingsDetail(),
          );
        }

        if (!_showCompactDetail) {
          return _CompactSettingsList(
            onSelected: (_) => setState(() => _showCompactDetail = true),
          );
        }

        return _CompactSettingsDetail(
          onBack: () => setState(() => _showCompactDetail = false),
        );
      },
    );
  }
}

class _CompactSettingsList extends StatelessWidget {
  const _CompactSettingsList({required this.onSelected});

  final ValueChanged<SettingsCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        theme.spacing.md,
        0,
        theme.spacing.md,
        theme.spacing.md,
      ),
      child: SettingsSection(onSelected: onSelected),
    );
  }
}

class _CompactSettingsDetail extends ConsumerWidget {
  const _CompactSettingsDetail({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final category = ref.watch(settingsCategoryProvider);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        theme.spacing.md,
        0,
        theme.spacing.md,
        theme.spacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: M3EIconButton(
              size: M3EIconButtonSize.sm,
              icon: const Icon(M3EIcons.arrow_back),
              tooltip: '返回设置',
              onPressed: onBack,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          Expanded(child: settingsContent(category)),
        ],
      ),
    );
  }
}

class _DesktopSettingsDetail extends ConsumerWidget {
  const _DesktopSettingsDetail();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(settingsCategoryProvider);

    return AnimatedSwitcher(
      duration: kSectionAnimDuration,
      switchInCurve: kSectionAnimCurve,
      switchOutCurve: kSectionAnimCurve,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          fit: StackFit.expand,
          alignment: Alignment.topLeft,
          children: [...previousChildren, ?currentChild],
        );
      },
      child: KeyedSubtree(
        key: ValueKey(category),
        child: settingsContent(category),
      ),
    );
  }
}
