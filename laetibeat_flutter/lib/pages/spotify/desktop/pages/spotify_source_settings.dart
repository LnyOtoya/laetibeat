import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/lx.dart' as rust_lx;
import 'package:material_ui/material_ui.dart';

import '../../../../features/library/music_library_provider.dart';
import '../../../../features/library/remote_sync_provider.dart';
import '../../../../features/library/subsonic_provider.dart';
import '../../../../features/online/lx_search_provider.dart';
import '../../../../features/online/online_settings.dart';
import '../../../../features/settings/lx_settings.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';

class SpotifyLocalSourceSection extends ConsumerWidget {
  const SpotifyLocalSourceSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(musicLibraryProvider).value;
    final scanning = library?.isLoading ?? false;
    final directory = library?.directoryName ?? library?.directory;
    final hasDirectory = directory != null && directory.trim().isNotEmpty;
    final error = library?.error;
    final progress = library?.scanTotal != null
        ? '${library!.scanProcessed} / ${library.scanTotal}'
        : '${library?.scanProcessed ?? 0} 首';
    final currentName = library?.scanCurrentName ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '本地音乐',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _SourceRow(
          title: '音乐目录',
          subtitle: hasDirectory ? directory : '未选择目录',
          trailing: TextButton(
            onPressed: scanning
                ? null
                : () async {
                    await ref
                        .read(musicLibraryProvider.notifier)
                        .pickDirectory();
                  },
            child: Text(hasDirectory ? '更换目录' : '选择目录'),
          ),
        ),
        _SourceRow(
          title: '音乐库',
          subtitle: error != null
              ? '扫描失败：$error'
              : scanning
              ? '正在扫描 · $progress${currentName.isEmpty ? '' : ' · $currentName'}'
              : '${library?.tracks.length ?? 0} 首歌曲',
          trailing: scanning
              ? TextButton(
                  onPressed: () =>
                      ref.read(musicLibraryProvider.notifier).cancelScan(),
                  child: const Text('取消'),
                )
              : TextButton(
                  onPressed: hasDirectory
                      ? () async {
                          await ref
                              .read(musicLibraryProvider.notifier)
                              .rescan();
                        }
                      : null,
                  child: const Text('重新扫描'),
                ),
        ),
      ],
    );
  }
}

class SpotifySubsonicSourceSection extends ConsumerStatefulWidget {
  const SpotifySubsonicSourceSection({super.key});

  @override
  ConsumerState<SpotifySubsonicSourceSection> createState() =>
      _SpotifySubsonicSourceSectionState();
}

class _SpotifySubsonicSourceSectionState
    extends ConsumerState<SpotifySubsonicSourceSection> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  String? _serverId;
  String? _existingName;
  bool _loadingExisting = true;
  bool _testing = false;
  bool _saving = false;
  bool _obscurePassword = true;
  bool _testPassed = false;
  String? _testedFingerprint;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    unawaited(_loadExisting());
  }

  @override
  void dispose() {
    _urlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    try {
      final servers = await ref.read(subsonicServersProvider.future);
      if (servers.isEmpty || !mounted) {
        if (mounted) setState(() => _loadingExisting = false);
        return;
      }
      final config = servers.first;
      final secret = await ref
          .read(subsonicServersProvider.notifier)
          .readSecret(config.id);
      if (!mounted) return;
      setState(() {
        _serverId = config.id;
        _existingName = config.name;
        _urlController.text = config.baseUrl;
        _usernameController.text = config.username ?? '';
        _passwordController.text = secret ?? '';
        _loadingExisting = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadingExisting = false;
          _error = error.toString();
        });
      }
    }
  }

  String _fingerprint() => [
    _urlController.text.trim(),
    _usernameController.text.trim(),
    _passwordController.text,
  ].join('\u0000');

  bool get _testMatchesInput =>
      _testPassed && _testedFingerprint == _fingerprint();

  void _onChanged(String _) {
    setState(() {
      _testPassed = false;
      _testedFingerprint = null;
      _error = null;
      _info = null;
    });
  }

  SubsonicServerConfig? _buildConfig() {
    final raw = _urlController.text.trim();
    if (raw.isEmpty) {
      _error = '请输入服务器地址';
      return null;
    }
    final withScheme = raw.contains('://') ? raw : 'http://$raw';
    final uri = Uri.tryParse(withScheme);
    if (uri == null || uri.host.isEmpty) {
      _error = '服务器地址格式不正确';
      return null;
    }
    final username = _usernameController.text.trim();
    if (username.isEmpty) {
      _error = '请输入用户名';
      return null;
    }
    if (_passwordController.text.isEmpty) {
      _error = '请输入密码';
      return null;
    }
    final baseUrl = Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : 4533,
      path: uri.path,
    ).toString();
    final id = _serverId ?? SubsonicServersNotifier.newId();
    return SubsonicServerConfig(
      id: id,
      name: _existingName ?? uri.host,
      baseUrl: baseUrl,
      authMode: SubsonicAuthMode.token,
      username: username,
    );
  }

  Future<void> _test() async {
    final config = _buildConfig();
    if (config == null) {
      setState(() {});
      return;
    }
    final fingerprint = _fingerprint();
    setState(() {
      _testing = true;
      _testPassed = false;
      _testedFingerprint = null;
      _error = null;
      _info = null;
    });
    try {
      final info = await ref
          .read(subsonicServersProvider.notifier)
          .test(config: config, secret: _passwordController.text);
      if (!mounted) return;
      final type = info.serverType?.trim();
      setState(() {
        _testPassed = true;
        _testedFingerprint = fingerprint;
        _existingName = (type == null || type.isEmpty) ? uriHost(config) : type;
        _info =
            '连接成功：${type == null || type.isEmpty ? 'Subsonic' : type} '
            '${info.serverVersion ?? ''}'
            '${info.openSubsonic ? ' · OpenSubsonic' : ''}';
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  String uriHost(SubsonicServerConfig config) =>
      Uri.tryParse(config.baseUrl)?.host ?? config.name;

  Future<void> _saveAndScan() async {
    if (!_testMatchesInput || _saving) return;
    final config = _buildConfig();
    if (config == null) {
      setState(() {});
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(subsonicServersProvider.notifier)
          .save(config: config, secret: _passwordController.text);
      if (!mounted) return;
      setState(() {
        _serverId = config.id;
        _existingName = config.name;
      });
      await ref.read(remoteSyncProvider.notifier).start();
      if (mounted) {
        setState(() {
          _saving = false;
          _info = '已保存配置，正在同步音乐库';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(remoteSyncProvider).value;
    final syncing = sync?.isSyncing ?? false;
    final syncFailed = sync?.phase == RemoteSyncPhase.failed;
    final progressText = syncing
        ? (sync?.total != null && sync!.total > 0
              ? '${sync.completed} / ${sync.total}'
              : '${sync?.completed ?? 0}')
        : null;
    final canScan = _testMatchesInput && !_testing && !_saving && !syncing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Subsonic',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (_loadingExisting)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              '正在读取 Subsonic 配置…',
              style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 13),
            ),
          )
        else ...<Widget>[
          _SourceTextField(
            controller: _urlController,
            label: '服务器地址',
            hint: 'http://music.example.com:4533',
            enabled: !_testing && !_saving,
            onChanged: _onChanged,
          ),
          const SizedBox(height: 10),
          _SourceTextField(
            controller: _usernameController,
            label: '用户名',
            enabled: !_testing && !_saving,
            onChanged: _onChanged,
          ),
          const SizedBox(height: 10),
          _SourceTextField(
            controller: _passwordController,
            label: '密码',
            enabled: !_testing && !_saving,
            obscureText: _obscurePassword,
            onChanged: _onChanged,
            suffixIcon: IconButton(
              tooltip: _obscurePassword ? '显示密码' : '隐藏密码',
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
                color: SpotifyTokens.textSubdued,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: const TextStyle(color: Color(0xFFFF7B72), fontSize: 13),
              ),
            ),
          if (_info != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _info!,
                style: const TextStyle(
                  color: SpotifyTokens.green,
                  fontSize: 13,
                ),
              ),
            ),
          if (syncing)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '同步中… $progressText',
                style: const TextStyle(
                  color: SpotifyTokens.textSubdued,
                  fontSize: 13,
                ),
              ),
            ),
          if (syncFailed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '同步失败：${sync?.error ?? '未知错误'}',
                style: const TextStyle(color: Color(0xFFFF7B72), fontSize: 13),
              ),
            ),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton(
                onPressed: _testing || _saving ? null : _test,
                style: _outlinedStyle(),
                child: Text(_testing ? '测试中…' : '测试连接'),
              ),
              TextButton(
                onPressed: canScan ? _saveAndScan : null,
                style: _filledStyle(),
                child: Text(_saving || syncing ? '同步中…' : '保存并同步'),
              ),
              if (syncFailed || (sync?.hasResult ?? false))
                OutlinedButton(
                  onPressed: syncing
                      ? null
                      : () => ref.read(remoteSyncProvider.notifier).start(),
                  style: _outlinedStyle(),
                  child: const Text('重新同步'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class SpotifyLxFallbackSection extends ConsumerWidget {
  const SpotifyLxFallbackSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowFallback = ref.watch(onlineAllowLxFallbackProvider);
    final quality = ref.watch(lxDefaultQualityProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '洛雪后备与解析源',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        _SourceRow(
          title: '洛雪后备',
          subtitle: '无版权或试听时尝试使用洛雪解析完整音源',
          trailing: _SimpleSwitch(
            value: allowFallback,
            onChanged: (value) {
              unawaited(
                ref
                    .read(onlineSettingsProvider.notifier)
                    .setAllowLxFallback(value),
              );
            },
          ),
        ),
        _SourceRow(
          title: '洛雪默认音质',
          subtitle: switch (quality) {
            '320k' => '320K',
            'flac' => 'FLAC',
            'flac24bit' => 'Hi-Res FLAC 24bit',
            _ => '128K',
          },
          trailing: const Icon(
            Icons.chevron_right,
            color: SpotifyTokens.textSubdued,
          ),
          onTap: () => _pickLxQuality(context, ref, quality),
        ),
        _SourceRow(
          title: '解析源管理',
          subtitle: '导入、启用、排序和删除洛雪解析源',
          trailing: const Icon(
            Icons.chevron_right,
            color: SpotifyTokens.textSubdued,
          ),
          onTap: () => showDialog<void>(
            context: context,
            builder: (_) => const _SpotifyLxSourcesDialog(),
          ),
        ),
      ],
    );
  }

  Future<void> _pickLxQuality(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    const labels = <String, String>{
      '128k': '128K',
      '320k': '320K',
      'flac': 'FLAC',
      'flac24bit': 'Hi-Res FLAC 24bit',
    };
    final picked = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return SimpleDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedBase,
          title: const Text(
            '洛雪默认音质',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          children: <Widget>[
            for (final entry in labels.entries)
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop(entry.key),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entry.value,
                        style: const TextStyle(color: SpotifyTokens.textBase),
                      ),
                    ),
                    if (entry.key == current)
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
    if (picked != null) {
      ref.read(lxDefaultQualityProvider.notifier).setQuality(picked);
    }
  }
}

class _SpotifyLxSourcesDialog extends ConsumerStatefulWidget {
  const _SpotifyLxSourcesDialog();

  @override
  ConsumerState<_SpotifyLxSourcesDialog> createState() =>
      _SpotifyLxSourcesDialogState();
}

class _SpotifyLxSourcesDialogState
    extends ConsumerState<_SpotifyLxSourcesDialog> {
  List<rust_lx.UiLxSourceEntry> _sources = const <rust_lx.UiLxSourceEntry>[];
  final Set<String> _busy = <String>{};
  bool _loading = true;
  bool _importing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final sources = await rust_lx.listLxSources();
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _invalidateSearch() {
    ref.invalidate(lxRuntimeProvider);
    ref.invalidate(lxSearchProvider);
  }

  void _toast(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
          ),
        );
    }
  }

  Future<void> _importSource() async {
    final picked = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return SimpleDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedBase,
          title: const Text(
            '导入洛雪解析源',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          children: <Widget>[
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop('file'),
              child: const Text(
                '从本地 JS 文件导入',
                style: TextStyle(color: SpotifyTokens.textBase),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop('url'),
              child: const Text(
                '从 URL 导入',
                style: TextStyle(color: SpotifyTokens.textBase),
              ),
            ),
          ],
        );
      },
    );
    if (!mounted || picked == null) return;
    if (picked == 'file') {
      await _importLocalFile();
    } else {
      await _importFromUrl();
    }
  }

  Future<void> _importLocalFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const <String>['js'],
      );
      if (file == null) return;
      await _importScript(utf8.decode(await file.readAsBytes()));
    } catch (error) {
      _toast('导入失败：$error');
    }
  }

  Future<void> _importFromUrl() async {
    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
          title: const Text(
            '从 URL 导入',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          content: SizedBox(
            width: 380,
            child: TextField(
              controller: controller,
              autofocus: true,
              style: const TextStyle(color: SpotifyTokens.textBase),
              decoration: const InputDecoration(
                hintText: 'https://example.com/source.js',
                hintStyle: TextStyle(color: SpotifyTokens.textSubdued),
              ),
              onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: const Text('导入'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    final trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty) return;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      _toast('URL 格式不正确');
      return;
    }
    final client = HttpClient();
    try {
      setState(() => _importing = true);
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }
      final bytes = await response.fold<List<int>>(
        <int>[],
        (previous, chunk) => previous..addAll(chunk),
      );
      await _importScript(utf8.decode(bytes), showLoading: false);
    } catch (error) {
      _toast('导入失败：$error');
    } finally {
      client.close(force: true);
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _importScript(String script, {bool showLoading = true}) async {
    if (showLoading && mounted) setState(() => _importing = true);
    try {
      await rust_lx.importLxSource(script: script);
      await _reload();
      _invalidateSearch();
      _toast('解析源已导入');
    } catch (error) {
      _toast('导入失败：$error');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _setEnabled(rust_lx.UiLxSourceEntry source, bool enabled) async {
    if (_busy.contains(source.id)) return;
    setState(() => _busy.add(source.id));
    try {
      await rust_lx.setLxSourceEnabled(id: source.id, enabled: enabled);
      await _reload();
    } catch (error) {
      await _reload();
      _toast(error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy.remove(source.id));
        _invalidateSearch();
      }
    }
  }

  Future<void> _setActive(rust_lx.UiLxSourceEntry source, bool active) async {
    if (_busy.contains(source.id)) return;
    setState(() => _busy.add(source.id));
    try {
      await rust_lx.setLxActiveSource(id: source.id, active: active);
      await _reload();
    } catch (error) {
      await _reload();
      _toast(error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy.remove(source.id));
        _invalidateSearch();
      }
    }
  }

  Future<void> _changePriority(
    rust_lx.UiLxSourceEntry source,
    int delta,
  ) async {
    setState(() => _busy.add(source.id));
    try {
      await rust_lx.setLxSourcePriority(
        id: source.id,
        priority: source.priority + delta,
      );
      await _reload();
    } catch (error) {
      _toast(error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy.remove(source.id));
        _invalidateSearch();
      }
    }
  }

  Future<void> _delete(rust_lx.UiLxSourceEntry source) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedHighlight,
          title: const Text(
            '删除解析源',
            style: TextStyle(color: SpotifyTokens.textBase),
          ),
          content: Text(
            '确定删除「${source.name}」吗？',
            style: const TextStyle(color: SpotifyTokens.textSubdued),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || _busy.contains(source.id)) return;
    setState(() => _busy.add(source.id));
    try {
      await rust_lx.removeLxSource(id: source.id);
      await _reload();
    } catch (error) {
      _toast(error.toString());
    } finally {
      if (mounted) {
        setState(() => _busy.remove(source.id));
        _invalidateSearch();
      }
    }
  }

  Future<void> _showSourceActions(rust_lx.UiLxSourceEntry source) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return SimpleDialog(
          backgroundColor: SpotifyTokens.backgroundElevatedBase,
          title: Text(
            source.name,
            style: const TextStyle(color: SpotifyTokens.textBase),
          ),
          children: <Widget>[
            if (source.enabled)
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop('active'),
                child: Text(
                  source.active ? '取消当前解析源' : '设为当前解析源',
                  style: const TextStyle(color: SpotifyTokens.textBase),
                ),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop('raise'),
              child: const Text(
                '提高优先级',
                style: TextStyle(color: SpotifyTokens.textBase),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop('lower'),
              child: const Text(
                '降低优先级',
                style: TextStyle(color: SpotifyTokens.textBase),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop('delete'),
              child: const Text(
                '删除',
                style: TextStyle(color: SpotifyTokens.textBase),
              ),
            ),
          ],
        );
      },
    );
    if (!mounted || picked == null) return;
    switch (picked) {
      case 'active':
        await _setActive(source, !source.active);
      case 'raise':
        await _changePriority(source, 1);
      case 'lower':
        await _changePriority(source, -1);
      case 'delete':
        await _delete(source);
    }
  }

  String _statusLabel(rust_lx.UiLxSourceEntry source) {
    return switch (source.status) {
      'ready' => '可用',
      'initializing' => '初始化中',
      'failed' => '失败',
      _ => '未初始化',
    };
  }

  String _supporting(rust_lx.UiLxSourceEntry source) {
    final parts = <String>[
      if (source.active) '当前',
      if (source.version.isNotEmpty) 'v${source.version}',
      if (source.author.isNotEmpty) source.author,
      _statusLabel(source),
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: SpotifyTokens.backgroundElevatedBase,
      shape: const RoundedRectangleBorder(
        borderRadius: SpotifyTokens.radiusLarger2All,
      ),
      child: SizedBox(
        width: 600,
        height: 620,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 8),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '洛雪解析源',
                      style: TextStyle(
                        color: SpotifyTokens.textBase,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _importing ? null : _importSource,
                    style: _outlinedStyle(),
                    child: Text(_importing ? '导入中…' : '导入解析源'),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: '关闭',
                    icon: const Icon(Icons.close, size: 20),
                    color: SpotifyTokens.textSubdued,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text(
                '解析源由洛雪生态提供，导入后请自行确认来源可信；启用状态与优先级会持久化。',
                style: TextStyle(
                  color: SpotifyTokens.textSubdued,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
            const Divider(height: 1, color: SpotifyTokens.borderSubtle),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: SpotifyTokens.green),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                '解析源加载失败',
                style: TextStyle(
                  color: SpotifyTokens.textBase,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: SpotifyTokens.textSubdued,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _reload,
                style: TextButton.styleFrom(
                  foregroundColor: SpotifyTokens.textBase,
                ),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }
    if (_sources.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            '还没有解析源，点击右上角“导入解析源”添加',
            textAlign: TextAlign.center,
            style: TextStyle(color: SpotifyTokens.textSubdued, fontSize: 14),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _sources.length,
      itemBuilder: (BuildContext context, int index) {
        final source = _sources[index];
        final busy = _busy.contains(source.id);
        return InkWell(
          borderRadius: SpotifyTokens.radiusBaseAll,
          onTap: busy ? null : () => _showSourceActions(source),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: <Widget>[
                Icon(
                  source.active ? Icons.check_circle : Icons.extension_outlined,
                  size: 20,
                  color: source.active
                      ? SpotifyTokens.green
                      : SpotifyTokens.textSubdued,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        source.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SpotifyTokens.textBase,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _supporting(source),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SpotifyTokens.textSubdued,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  'P${source.priority}',
                  style: const TextStyle(
                    color: SpotifyTokens.textSubdued,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 8),
                _SimpleSwitch(
                  value: source.enabled,
                  onChanged: busy
                      ? null
                      : (value) => _setEnabled(source, value),
                ),
                IconButton(
                  tooltip: '删除',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  color: SpotifyTokens.textSubdued,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  onPressed: busy ? null : () => _delete(source),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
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
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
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

class _SourceTextField extends StatelessWidget {
  const _SourceTextField({
    required this.controller,
    required this.label,
    this.hint,
    this.enabled = true,
    this.obscureText = false,
    this.onChanged,
    this.suffixIcon,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool enabled;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      obscureText: obscureText,
      onChanged: onChanged,
      style: const TextStyle(color: SpotifyTokens.textBase, fontSize: 14),
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(
          color: SpotifyTokens.textSubdued,
          fontSize: 13,
        ),
        hintStyle: const TextStyle(
          color: SpotifyTokens.textSubdued,
          fontSize: 13,
        ),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: SpotifyTokens.backgroundElevatedBase,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: SpotifyTokens.radiusBaseAll,
          borderSide: const BorderSide(color: SpotifyTokens.borderSubtle),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: SpotifyTokens.radiusBaseAll,
          borderSide: const BorderSide(color: SpotifyTokens.borderFaint),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: SpotifyTokens.radiusBaseAll,
          borderSide: const BorderSide(color: SpotifyTokens.textBase),
        ),
      ),
    );
  }
}

class _SimpleSwitch extends StatelessWidget {
  const _SimpleSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onChanged == null ? null : () => onChanged!(!value),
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

ButtonStyle _outlinedStyle() {
  return OutlinedButton.styleFrom(
    foregroundColor: SpotifyTokens.textBase,
    side: const BorderSide(color: Color(0x4DFFFFFF)),
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

ButtonStyle _filledStyle() {
  return TextButton.styleFrom(
    foregroundColor: SpotifyTokens.black,
    backgroundColor: SpotifyTokens.green,
    disabledForegroundColor: SpotifyTokens.black.withValues(alpha: .5),
    disabledBackgroundColor: SpotifyTokens.green.withValues(alpha: .35),
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}
