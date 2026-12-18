import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/app_mode.dart';
import '../../../../app/skin/app_skin.dart';
import '../../../../app/skin/app_skin_provider.dart';
import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../features/settings/display_settings.dart';
import '../../../../features/settings/fade_settings.dart';
import '../../../../features/settings/mode_host.dart';
import '../../../../features/settings/spotify_preview_settings.dart';
import '../../../../features/online/online_provider.dart';
import '../../../../features/online/online_settings.dart';
import '../widgets/spotify_shortcuts_dialog.dart';
import 'spotify_login_page.dart';
import 'spotify_source_settings.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';

class SpotifySettingsPage extends ConsumerStatefulWidget {
  const SpotifySettingsPage({super.key, this.onImport, this.onDownloads});

  final VoidCallback? onImport;
  final VoidCallback? onDownloads;

  @override
  ConsumerState<SpotifySettingsPage> createState() =>
      _SpotifySettingsPageState();
}

class _SpotifySettingsPageState extends ConsumerState<SpotifySettingsPage> {
  bool _busy = false;

  Future<void> _switchMode(AppMode next) async {
    if (_busy || next == ref.read(appModeProvider)) return;
    setState(() => _busy = true);
    try {
      await ref.read(modeHostProvider.notifier).switchTo(next);
      if (!mounted) return;
      final host = ref.read(modeHostProvider);
      if (host.hasError) {
        _toast(host.error ?? '音源服务启动失败');
      }
      ref.invalidate(onlinePlatformStatusesProvider);
    } catch (error) {
      if (mounted) _toast('切换音源失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLogin() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const SpotifyLoginPage(source: 'netease'),
      ),
    );
    if (!mounted) return;
    ref.invalidate(onlinePlatformStatusesProvider);
    if (ok == true) {
      ref.invalidate(onlineUserPlaylistsProvider);
      ref.invalidate(onlineUserProfileProvider);
      _toast('登录成功');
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
      if (mounted) _toast('已退出登录');
    } catch (error) {
      if (mounted) _toast('退出失败：$error');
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
    final currentLabel = labels.entries
        .where((entry) => entry.value == current)
        .map((entry) => entry.key)
        .firstOrNull;
    final picked = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedBase,
          title: const Text(
            '默认音质',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          children: <Widget>[
            for (final entry in labels.entries)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(entry.key),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entry.key,
                        style: const TextStyle(color: SpotifyTokens.textBase),
                      ),
                    ),
                    if (entry.key == currentLabel)
                      const Icon(
                        Icons.check,
                        color: SpotifyTokens.green,
                        size: 18,
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    if (picked == null) return;
    final value = labels[picked];
    if (value == null) return;
    await ref.read(onlineSettingsProvider.notifier).setDefaultQuality(value);
  }

  Future<void> _pickFadeSeconds({required bool fadeIn}) async {
    const options = <int>[1, 2, 3, 5, 8];
    final fade = ref.read(fadeSettingsProvider);
    final current = fadeIn ? fade.fadeInSeconds : fade.fadeOutSeconds;
    final picked = await showDialog<int>(
      context: context,
      builder: (BuildContext context) {
        return SimpleDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedBase,
          title: Text(
            fadeIn ? '淡入时长' : '淡出时长',
            style: const TextStyle(color: SpotifyTokens.textBase),
          ),
          children: <Widget>[
            for (final seconds in options)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(seconds),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '$seconds 秒',
                        style: const TextStyle(color: SpotifyTokens.textBase),
                      ),
                    ),
                    if (current == seconds)
                      const Icon(
                        Icons.check,
                        color: SpotifyTokens.green,
                        size: 18,
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    if (picked == null) return;
    final notifier = ref.read(fadeSettingsProvider.notifier);
    if (fadeIn) {
      notifier.setFadeInSeconds(picked.toDouble());
    } else {
      notifier.setFadeOutSeconds(picked.toDouble());
    }
  }

  Future<void> _clearCache() async {
    try {
      await ref.read(onlineActionsProvider).clearCache();
      if (mounted) _toast('在线缓存已清除');
    } catch (error) {
      if (mounted) _toast('清除缓存失败：$error');
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentSkin = ref.watch(appSkinProvider);
    final mode = ref.watch(appModeProvider);
    final host = ref.watch(modeHostProvider);
    final statuses = ref.watch(onlinePlatformStatusesProvider);
    final loggedIn = onlineHasCookie(
      statuses.value ?? const <rust_online.UiOnlinePlatformStatus>[],
      'netease',
    );
    final quality = ref.watch(onlineSettingsProvider).defaultQuality;
    final fade = ref.watch(fadeSettingsProvider);
    final highRefreshRate = ref.watch(highRefreshRateProvider);
    final useMockPreview = ref.watch(spotifyMockPreviewProvider);

    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(32, 28, 32, 40),
        children: <Widget>[
          Text('设置', style: theme.textTheme.headlineLarge),
          const SizedBox(height: 28),
          _SettingsSection(
            title: '主题',
            children: <Widget>[
              for (final option in AppSkinId.values)
                _SettingsRow(
                  title: option.label,
                  subtitle: currentSkin == option ? '当前主题' : option.description,
                  trailing: currentSkin == option
                      ? const Icon(
                          Icons.check_circle,
                          color: SpotifyTokens.green,
                          size: 20,
                        )
                      : null,
                  onTap: () =>
                      ref.read(appSkinProvider.notifier).setSkin(option),
                ),
            ],
          ),
          const SizedBox(height: 24),
          _SettingsSection(
            title: '音源与账号',
            children: <Widget>[
              for (final option in AppMode.values)
                _ModeRow(
                  mode: option,
                  selected: option == mode,
                  enabled: !_busy && option != AppMode.qq,
                  onTap: () => _switchMode(option),
                ),
              const Divider(color: Colors.white12, height: 24),
              _SettingsRow(
                title: '网易云音乐',
                subtitle: loggedIn ? '已登录' : '未登录',
                trailing: TextButton(
                  onPressed: _busy ? null : (loggedIn ? _logout : _openLogin),
                  child: Text(loggedIn ? '退出' : '登录'),
                ),
              ),
              _SettingsRow(
                title: '默认音质',
                subtitle: _qualityLabel(quality),
                onTap: _pickQuality,
              ),
              _SettingsRow(
                title: '在线服务',
                subtitle: host.isStarting
                    ? '正在启动…'
                    : host.isRunning
                    ? '运行中'
                    : host.hasError
                    ? (host.error ?? '启动失败')
                    : '未启动',
              ),
            ],
          ),
          if (mode == AppMode.local) ...<Widget>[
            const SizedBox(height: 24),
            const SpotifyLocalSourceSection(),
          ],
          if (mode == AppMode.subsonic) ...<Widget>[
            const SizedBox(height: 24),
            const SpotifySubsonicSourceSection(),
          ],
          if (mode.usesOnlineHost) ...<Widget>[
            const SizedBox(height: 24),
            const SpotifyLxFallbackSection(),
          ],
          const SizedBox(height: 24),
          _SettingsSection(
            title: '播放',
            children: <Widget>[
              _SettingsRow(
                title: '淡入淡出',
                subtitle: '切歌和暂停时平滑调整音量',
                trailing: _SpotifySwitch(
                  value: fade.enabled,
                  onChanged: ref.read(fadeSettingsProvider.notifier).setEnabled,
                ),
              ),
              _SettingsRow(
                title: '淡入时长',
                subtitle:
                    '${fade.fadeInSeconds.toStringAsFixed(fade.fadeInSeconds == fade.fadeInSeconds.roundToDouble() ? 0 : 1)} 秒',
                trailing: const Icon(
                  Icons.chevron_right,
                  color: SpotifyTokens.textSubdued,
                ),
                onTap: () => _pickFadeSeconds(fadeIn: true),
              ),
              _SettingsRow(
                title: '淡出时长',
                subtitle:
                    '${fade.fadeOutSeconds.toStringAsFixed(fade.fadeOutSeconds == fade.fadeOutSeconds.roundToDouble() ? 0 : 1)} 秒',
                trailing: const Icon(
                  Icons.chevron_right,
                  color: SpotifyTokens.textSubdued,
                ),
                onTap: () => _pickFadeSeconds(fadeIn: false),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SettingsSection(
            title: '显示',
            children: <Widget>[
              _SettingsRow(
                title: '高刷新率',
                subtitle: '请求设备支持的最高刷新率（部分平台不生效）',
                trailing: _SpotifySwitch(
                  value: highRefreshRate,
                  onChanged: ref
                      .read(highRefreshRateProvider.notifier)
                      .setEnabled,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SettingsSection(
            title: '导入与存储',
            children: <Widget>[
              _SettingsRow(
                title: '从 Spotify 导入',
                subtitle: '导入喜欢的歌曲、歌单、专辑和关注的艺术家',
                trailing: const Icon(
                  Icons.chevron_right,
                  color: SpotifyTokens.textSubdued,
                ),
                onTap: widget.onImport,
              ),
              _SettingsRow(
                title: '下载管理',
                subtitle: '管理已下载的歌曲',
                trailing: const Icon(
                  Icons.chevron_right,
                  color: SpotifyTokens.textSubdued,
                ),
                onTap: widget.onDownloads,
              ),
              _SettingsRow(
                title: '在线缓存',
                subtitle: '清除 sidecar 持久化的接口缓存',
                trailing: TextButton(
                  onPressed: _clearCache,
                  child: const Text('清除'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SettingsSection(
            title: '快捷键',
            children: <Widget>[
              _SettingsRow(
                title: '键盘快捷键',
                subtitle: '查看并自定义所有快捷键',
                trailing: const Icon(
                  Icons.chevron_right,
                  color: SpotifyTokens.textSubdued,
                ),
                onTap: () =>
                    showSpotifyShortcutsDialog(context, editable: true),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SettingsSection(
            title: '预览',
            children: <Widget>[
              _SettingsRow(
                title: 'Mock 预览',
                subtitle: useMockPreview
                    ? '桌面端当前显示假数据 Mock 页面'
                    : '桌面端当前显示真实数据页面',
                trailing: _SpotifySwitch(
                  value: useMockPreview,
                  onChanged: ref
                      .read(spotifyMockPreviewProvider.notifier)
                      .setEnabled,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SettingsSection(
            title: '关于',
            children: <Widget>[
              const _SettingsRow(
                title: 'Laetibeat',
                subtitle: 'Spotify Desktop Skin',
              ),
              const _SettingsRow(title: '播放器', subtitle: 'Rust + Flutter'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Column(children: children),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

class _ModeRow extends StatelessWidget {
  const _ModeRow({
    required this.mode,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final AppMode mode;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    mode == AppMode.qq ? '${mode.label}（暂缓接入）' : mode.label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: enabled
                          ? SpotifyTokens.textBase
                          : SpotifyTokens.textSubdued,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _modeDescription(mode),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_circle,
                color: SpotifyTokens.green,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}

String _modeDescription(AppMode mode) {
  return switch (mode) {
    AppMode.local => '播放设备上的本地音乐',
    AppMode.subsonic => '连接 Subsonic 或 Navidrome 服务',
    AppMode.qq => '大后期再考虑',
    AppMode.netease => '使用网易云音乐账号与在线曲库',
  };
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

class _SpotifySwitch extends StatelessWidget {
  const _SpotifySwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 42,
        height: 24,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: value ? SpotifyTokens.green : SpotifyTokens.essentialSubdued,
          borderRadius: BorderRadius.circular(24),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              color: SpotifyTokens.textBase,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
