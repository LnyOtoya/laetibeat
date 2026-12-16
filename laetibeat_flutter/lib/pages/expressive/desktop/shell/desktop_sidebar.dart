import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../app/app_mode.dart';
import '../desktop_navigation.dart';

/// 桌面左侧栏：按当前模式展示分组目的地。
class DesktopSidebar extends ConsumerWidget {
  const DesktopSidebar({
    super.key,
    required this.mode,
    required this.selectedDestination,
    required this.onSelect,
  });

  final AppMode mode;
  final DesktopDestination selectedDestination;
  final ValueChanged<DesktopDestination> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final groups = desktopSidebarGroupsFor(mode);

    return ColoredBox(
      color: scheme.surfaceContainerLow,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            theme.spacing.sm,
            theme.spacing.sm,
            theme.spacing.sm,
            theme.spacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (
                var groupIndex = 0;
                groupIndex < groups.length;
                groupIndex++
              ) ...<Widget>[
                if (groupIndex > 0) SizedBox(height: theme.spacing.md),
                if (groups[groupIndex].title.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      theme.spacing.sm,
                      theme.spacing.xs,
                      theme.spacing.sm,
                      theme.spacing.xs,
                    ),
                    child: Text(
                      groups[groupIndex].title,
                      style: theme.typeScale.labelSmall.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                for (final item in groups[groupIndex].items)
                  M3EListItem(
                    selected: item.destination == selectedDestination,
                    onTap: () => onSelect(item.destination),
                    leading: Icon(
                      item.icon,
                      size: 20,
                      color: item.destination == selectedDestination
                          ? scheme.onSecondaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                    headline: item.label,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
