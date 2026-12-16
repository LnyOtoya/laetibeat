import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../skins/expressive/design/design.dart';

export '../../../../../widgets/online_cover.dart';

/// In-page search bar used by follows and collection browsers.
///
/// It only filters the current page's content; it never opens global search.
class OnlineLocalSearchBar extends StatelessWidget {
  const OnlineLocalSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClose,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = M3ETheme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: M3ESearchBar(
            controller: controller,
            hintText: hintText,
            leading: const Icon(M3EIcons.search),
            showClearButton: true,
            expandOnFocus: false,
            autoFocus: true,
            constraints: const BoxConstraints.tightFor(height: 48),
            backgroundColor: WidgetStatePropertyAll<Color?>(
              scheme.surfaceContainerHighest,
            ),
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        M3EIconButton(
          variant: M3EIconButtonVariant.standard,
          size: M3EIconButtonSize.sm,
          icon: const Icon(M3EIcons.close),
          tooltip: '退出搜索',
          onPressed: onClose,
        ),
      ],
    );
  }
}
