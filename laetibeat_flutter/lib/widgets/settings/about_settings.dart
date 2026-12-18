import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/source_links.dart';
import '../app_update/app_update_dialog.dart';
import '../../features/settings/app_info_provider.dart';
import 'settings_pane.dart';

//关于
class AboutSettings extends ConsumerWidget {
  const AboutSettings({super.key, this.showTitle = true});

  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final version = ref.watch(appVersionLabelProvider);
    final versionLabel = version.value ?? '...';

    return SettingsPane(
      title: '关于',
      showTitle: showTitle,
      children: <Widget>[
        M3ECard(
          variant: M3ECardVariant.filled,
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(28),
          padding: const EdgeInsets.all(20),
          expanded: true,
          elevation: 0,
          child: Row(
            children: <Widget>[
              M3EShapeContainer.cookie12Sided(
                width: 64,
                height: 64,
                color: scheme.primary,
                child: Icon(
                  M3EIcons.music_note,
                  size: 32,
                  color: scheme.onPrimary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Laetibeat',
                      style: theme.typeScale.titleLarge.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '开源音乐播放器',
                      style: theme.typeScale.bodyMedium.copyWith(
                        color: scheme.onPrimaryContainer.withValues(
                          alpha: 0.78,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'v$versionLabel',
                      style: theme.typeScale.labelSmall.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _AboutGroup(
          title: '应用',
          onItemTap: <VoidCallback?>[
            () => checkAppUpdateManually(context, ref),
          ],
          children: <Widget>[
            _AboutAction(
              title: '检查更新',
              supportingText: '检查 GitHub 上的最新版本',
              icon: M3EIcons.system_update,
              color: scheme.primaryContainer,
              onColor: scheme.onPrimaryContainer,
            ),
          ],
        ),
        const SizedBox(height: 20),
        _AboutGroup(
          title: '作者与贡献者',
          onItemTap: <VoidCallback?>[
            () => _openAuthorProfile(context),
            null,
          ],
          children: <Widget>[
            M3EListItem(
              headline: 'LnyOtoya',
              supportingText: '项目作者',
              leading: M3EShapeContainer.circle(
                width: 40,
                height: 40,
                child: Image.asset(
                  'assets/header/LnyOtoya.jpeg',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(M3EIcons.person),
                ),
              ),
              trailing: const Icon(M3EIcons.chevron_right),
            ),
            M3EListItem(
              headline: 'DeepSeek V4 Flash',
              supportingText: '大肥鱼',
              leading: M3EShapeContainer.circle(
                width: 40,
                height: 40,
                color: scheme.tertiaryContainer,
                child: Icon(
                  M3EIcons.auto_awesome,
                  size: 20,
                  color: scheme.onTertiaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _AboutGroup(
          title: '开源信息',
          onItemTap: <VoidCallback?>[
            () => showLicensePage(
              context: context,
              applicationName: 'Laetibeat',
              applicationVersion: version.value ?? '',
            ),
            () => _showSourceDialog(context),
          ],
          children: <Widget>[
            _AboutAction(
              title: '开源许可',
              supportingText: '查看本项目使用的开源组件与许可',
              icon: M3EIcons.description,
              color: scheme.secondaryContainer,
              onColor: scheme.onSecondaryContainer,
            ),
            _AboutAction(
              title: '在线音源源码',
              supportingText: 'QQMusicApi-rs · GPL-3.0 / ncm-api-rs · WTFPL',
              icon: M3EIcons.code,
              color: scheme.tertiaryContainer,
              onColor: scheme.onTertiaryContainer,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openAuthorProfile(BuildContext context) async {
    final opened = await launchUrl(
      Uri.parse('https://github.com/LnyOtoya'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      M3ESnackbar.show(context, message: '无法打开 GitHub 主页');
    }
  }

  Future<void> _showSourceDialog(BuildContext context) async {
    final copy = await M3EDialog.show<bool>(
      context,
      dialog: M3EDialog(
        title: '在线音源源码',
        icon: const Icon(M3EIcons.code),
        content: SingleChildScrollView(
          child: SelectableText(
            'Laetibeat\n'
            '$laetibeatSourceUrl\n\n'
            'QQMusicApi-rs\n$qqMusicApiSourceUrl\n\n'
            'ncm-api-rs\n$ncmApiSourceUrl\n\n'
            'laetibeat_qq_host 为 GPL-3.0-only；laetibeat_netease_host 为 MIT，'
            '依赖 ncm-api-rs（WTFPL）。完整许可文本见「开源许可」。',
          ),
        ),
        actions: <Widget>[
          M3EButton(
            label: const Text('关闭'),
            style: M3EButtonStyle.tonal,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          M3EButton(
            label: const Text('复制项目链接'),
            style: M3EButtonStyle.filled,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (copy != true) return;
    await Clipboard.setData(const ClipboardData(text: laetibeatSourceUrl));
    if (context.mounted) {
      M3ESnackbar.show(context, message: '项目链接已复制');
    }
  }
}

class _AboutGroup extends StatelessWidget {
  const _AboutGroup({
    required this.title, 
    required this.children, 
    required this.onItemTap,
  }) : assert(children.length == onItemTap.length);

  final String title;
  final List<Widget> children;
  final List<VoidCallback?> onItemTap;

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 16, bottom: 8),
          child: Text(
            title,
            style: theme.typeScale.labelLarge.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        M3EList(
          itemCount: children.length,
          itemBuilder: (BuildContext context, int index) => children[index],
          onTap: (index) => onItemTap[index]?.call(),
          outerRadius: 24,
          innerRadius: 4,
          gap: 2,
          color: scheme.surfaceContainer,
          variant: M3ECardVariant.filled,
        ),
      ],
    );
  }
}

class _AboutAction extends StatelessWidget {
  const _AboutAction({
    required this.title,
    required this.supportingText,
    required this.icon,
    required this.color,
    required this.onColor,
  });

  final String title;
  final String supportingText;
  final IconData icon;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return M3EListItem(
      headline: title,
      supportingText: supportingText,
      leading: M3EShapeContainer.square(
        width: 40,
        height: 40,
        color: color,
        child: Icon(icon, size: 20, color: onColor),
      ),
      trailing: const Icon(M3EIcons.chevron_right),
    );
  }
}
