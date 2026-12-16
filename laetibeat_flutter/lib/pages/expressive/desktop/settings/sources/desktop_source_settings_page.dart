import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../app/app_mode.dart';
import '../../../../../src/rust/api/online.dart' as rust_online;
import '../../../../../features/settings/mode_host.dart';
import '../../../../../features/online/online_provider.dart';
import '../../../../../features/online/online_settings.dart';
import '../../../../../widgets/settings/settings_pane.dart';
import '../../../../../widgets/settings/subsonic_connection_sheet.dart';
import '../../../../../features/library/subsonic_provider.dart';
import '../../../mobile/settings/online/mobile_online_login_page.dart';

/// 桌面端音源模式、账号和在线播放设置。
class DesktopSourceSettingsPage extends ConsumerStatefulWidget {
  const DesktopSourceSettingsPage({super.key});

  @override
  ConsumerState<DesktopSourceSettingsPage> createState() =>
      _DesktopSourceSettingsPageState();
}

class _DesktopSourceSettingsPageState
    extends ConsumerState<DesktopSourceSettingsPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _switchMode(AppMode nextMode) async {
    if (_busy || nextMode == ref.read(appModeProvider)) return;
    try {
      await _run(() => ref.read(modeHostProvider.notifier).switchTo(nextMode));
      if (!mounted) return;
      final host = ref.read(modeHostProvider);
      if (host.hasError) {
        M3ESnackbar.show(context, message: host.error ?? '音源服务启动失败');
      }
      ref.invalidate(onlinePlatformStatusesProvider);
    } catch (error) {
      if (mounted) {
        M3ESnackbar.show(context, message: '切换音源失败：$error');
      }
    }
  }

  Future<void> _openLogin() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const MobileOnlineLoginPage(source: 'netease'),
      ),
    );
    if (!mounted) return;
    ref.invalidate(onlinePlatformStatusesProvider);
    if (ok == true) {
      ref.invalidate(onlineUserPlaylistsProvider);
      ref.invalidate(onlineUserProfileProvider);
      M3ESnackbar.show(context, message: '登录成功');
    }
  }

  Future<void> _logout() async {
    final baseUrl = ref.read(onlineBaseUrlProvider);
    if (baseUrl.isEmpty) return;
    try {
      final token = await ref.read(onlineTokenProvider.future);
      await rust_online.onlineLogout(
        baseUrl: baseUrl,
        token: token,
        source: 'netease',
      );
      ref.invalidate(onlinePlatformStatusesProvider);
      ref.invalidate(onlineUserPlaylistsProvider);
      ref.invalidate(onlineUserProfileProvider);
      if (mounted) {
        M3ESnackbar.show(context, message: '已退出登录');
      }
    } catch (error) {
      if (mounted) {
        M3ESnackbar.show(context, message: '退出失败：$error');
      }
    }
  }

  Future<void> _pickQuality() async {
    const labels = <String, String>{
      '自动': 'auto',
      '标准 128k': 'standard',
      '高品质 320k': 'high',
      '无损': 'lossless',
      'Hi-Res': 'hires',
      '母带': 'master',
    };
    final current = ref.read(onlineSettingsProvider).defaultQuality;
    String? selected;
    for (final entry in labels.entries) {
      if (entry.value == current) {
        selected = entry.key;
        break;
      }
    }
    final picked = await M3EDialog.showSelectionScreen(
      context,
      title: '默认音质',
      options: labels.keys.toList(growable: false),
      initialSelection: <String>[?selected],
      icon: const Icon(M3EIcons.graphic_eq),
    );
    if (picked == null || picked.isEmpty) return;
    final value = labels[picked.first];
    if (value == null) return;
    await ref.read(onlineSettingsProvider.notifier).setDefaultQuality(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = M3ETheme.of(context);
    final scheme = theme.colorScheme;
    final mode = ref.watch(appModeProvider);
    final host = ref.watch(modeHostProvider);
    final statuses = ref.watch(onlinePlatformStatusesProvider);
    final neteaseLoggedIn = onlineHasCookie(
      statuses.value ?? const <rust_online.UiOnlinePlatformStatus>[],
      'netease',
    );
    final subsonicServers =
        ref.watch(subsonicServersProvider).value ??
        const <SubsonicServerConfig>[];
    final quality = ref.watch(onlineSettingsProvider).defaultQuality;

    Widget group(String title, List<Widget> children) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: theme.typeScale.labelMedium.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          ...children,
        ],
      );
    }

    return SettingsPane(
      title: '音源与账号',
      children: <Widget>[
        group('当前音源', <Widget>[
          M3EList(
            itemCount: AppMode.values.length,
            onTap: (index) {
              final option = AppMode.values[index];
              if (_busy || option == AppMode.qq) return;
              _switchMode(option);
            },
            itemBuilder: (BuildContext context, int index) {
              final option = AppMode.values[index];
              return M3EListItem(
                selected: option == mode,
                enabled: !_busy && option != AppMode.qq,
                headline: option == AppMode.qq
                    ? '${option.label}（暂缓接入）'
                    : option.label,
                supportingText: switch (option) {
                  AppMode.local => '播放设备上的本地音乐',
                  AppMode.subsonic => '连接 Subsonic 或 Navidrome 服务',
                  AppMode.qq => '大后期再考虑',
                  AppMode.netease => '使用网易云音乐账号与在线曲库',
                },
                leading: Icon(switch (option) {
                  AppMode.local => M3EIcons.library_music,
                  AppMode.subsonic => M3EIcons.cloud,
                  AppMode.qq => M3EIcons.audiotrack,
                  AppMode.netease => M3EIcons.album,
                }),
              );
            },
          ),
        ]),
        SizedBox(height: theme.spacing.lg),
        group('账号与在线服务', <Widget>[
          M3EListItem(
            headline: '网易云音乐',
            supportingText: neteaseLoggedIn ? '已登录' : '未登录',
            leading: const Icon(M3EIcons.music_note),
            trailing: M3EButton(
              label: Text(neteaseLoggedIn ? '退出' : '登录'),
              style: M3EButtonStyle.tonal,
              size: M3EButtonSize.sm,
              onPressed: _busy
                  ? null
                  : neteaseLoggedIn
                  ? _logout
                  : _openLogin,
            ),
          ),
          SizedBox(height: theme.spacing.sm),
          M3EListItem(
            headline: '默认音质',
            supportingText: _qualityLabel(quality),
            leading: const Icon(M3EIcons.equalizer),
            onTap: _pickQuality,
          ),
          SizedBox(height: theme.spacing.sm),
          M3EListItem(
            headline: '在线服务状态',
            supportingText: host.isStarting
                ? '正在启动…'
                : host.isRunning
                ? '运行中 · ${host.baseUrl ?? ''}'
                : host.hasError
                ? (host.error ?? '启动失败')
                : '未启动',
            leading: Icon(
              host.isRunning
                  ? M3EIcons.check_circle
                  : host.hasError
                  ? M3EIcons.error
                  : M3EIcons.cloud_off,
            ),
          ),
          if (mode == AppMode.subsonic) ...<Widget>[
            SizedBox(height: theme.spacing.sm),
            M3EListItem(
              headline: 'Subsonic 配置',
              supportingText: subsonicServers.isEmpty
                  ? '尚未配置服务器'
                  : '${subsonicServers.first.name} · ${subsonicServers.first.baseUrl}',
              leading: const Icon(M3EIcons.link),
              onTap: () => showSubsonicConnectionSheet(context, ref),
            ),
          ],
        ]),
        SizedBox(height: theme.spacing.lg),
        Text(
          mode == AppMode.qq
              ? 'QQ 音乐模式暂不启用。'
              : '切换模式会先暂停播放并停止当前在线服务；各模式的登录信息分别保存。',
          style: theme.typeScale.bodySmall.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

String _qualityLabel(String value) {
  return switch (value) {
    'auto' => '自动',
    'standard' => '标准 128k',
    'high' => '高品质 320k',
    'lossless' => '无损',
    'hires' => 'Hi-Res',
    'master' => '母带',
    _ => value,
  };
}
