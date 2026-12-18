import 'package:flutter/widgets.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../../../app/app_mode.dart';
import '../desktop_navigation.dart';

/// 尚未接入桌面内容的目的地占位页。
class DesktopPlaceholderPage extends StatelessWidget {
  const DesktopPlaceholderPage({
    super.key,
    required this.mode,
    required this.destination,
  });

  final AppMode mode;
  final DesktopDestination destination;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: EdgeInsets.all(theme.spacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              M3EShapeContainer.circle(
                width: 64,
                height: 64,
                color: scheme.secondaryContainer,
                child: Icon(
                  destination.icon,
                  size: 30,
                  color: scheme.onSecondaryContainer,
                ),
              ),
              SizedBox(height: theme.spacing.lg),
              Text(
                destination.label,
                style: theme.typeScale.titleLarge,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: theme.spacing.sm),
              Text(
                '${mode.label}模式的桌面内容正在接入。',
                style: theme.typeScale.bodyMedium.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
