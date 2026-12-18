import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/settings/app_update_service.dart';

bool _startupChecked = false;

Future<void> maybeCheckAppUpdate(BuildContext context, WidgetRef ref) async {
  if (_startupChecked || !Platform.isAndroid) return;
  if (Platform.environment['FLUTTER_TEST'] == 'true') return;
  _startupChecked = true;
  try {
    final info = await ref.read(appUpdateServiceProvider).fetch();
    if (info == null || !context.mounted) return;
    await showAppUpdateDialog(context, info);
  } catch (error) {
    debugPrint('检查更新失败: $error');
  }
}

Future<void> checkAppUpdateManually(BuildContext context, WidgetRef ref) async {
  try {
    final info = await ref.read(appUpdateServiceProvider).fetch();
    if (!context.mounted) return;
    if (info == null) {
      await M3EDialog.show<void>(
        context,
        dialog: M3EDialog(
          title: '已是最新版本',
          content: const Text('当前已经是最新版本。'),
          actions: <Widget>[
            M3EButton(
              label: const Text('好'),
              style: M3EButtonStyle.filled,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
      return;
    }
    await showAppUpdateDialog(context, info);
  } catch (error) {
    debugPrint('手动检查更新失败: $error');
    if (!context.mounted) return;
    await M3EDialog.show<void>(
      context,
      dialog: M3EDialog(
        title: '检查更新失败',
        content: const Text('请稍后重试。'),
        actions: <Widget>[
          M3EButton(
            label: const Text('好'),
            style: M3EButtonStyle.filled,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

Future<void> showAppUpdateDialog(
  BuildContext context,
  AppUpdateInfo info,
) async {
  final notes = info.notes.trim().isEmpty ? '暂无更新说明。' : info.notes;
  final download = await M3EDialog.show<bool>(
    context,
    dialog: M3EDialog(
      title: '发现新版本 ${info.version}',
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: SingleChildScrollView(
          child: SelectableText(
            notes,
            style: M3ETheme.of(context).typeScale.bodyMedium,
          ),
        ),
      ),
      actions: <Widget>[
        M3EButton(
          label: const Text('稍后'),
          style: M3EButtonStyle.tonal,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        M3EButton(
          label: const Text('下载'),
          style: M3EButtonStyle.filled,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  if (download == true) {
    await openAppUpdate(info);
  }
}
