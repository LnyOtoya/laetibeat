import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../src/rust/api/online.dart' as rust_online;
import '../../../../features/online/online_provider.dart';
import '../../../../features/online/online_settings.dart';
import '../../../../skins/spotify/design/tokens/spotify_tokens.dart';

class SpotifyLoginPage extends ConsumerStatefulWidget {
  const SpotifyLoginPage({super.key, required this.source});

  final String source;

  @override
  ConsumerState<SpotifyLoginPage> createState() => _SpotifyLoginPageState();
}

class _SpotifyLoginPageState extends ConsumerState<SpotifyLoginPage> {
  rust_online.UiOnlineQrSession? _session;
  Timer? _timer;
  bool _loading = true;
  bool _polling = false;
  bool _success = false;
  String? _error;
  String _statusMessage = '正在生成二维码…';

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    _timer?.cancel();
    setState(() {
      _loading = true;
      _success = false;
      _error = null;
      _session = null;
      _statusMessage = '正在生成二维码…';
    });

    final baseUrl = ref.read(onlineBaseUrlProvider);
    if (baseUrl.isEmpty) {
      setState(() {
        _loading = false;
        _error = '请先在设置中配置在线音源服务';
      });
      return;
    }

    try {
      final token = await ref.read(onlineTokenProvider.future);
      final session = await rust_online.onlineQrCreate(
        baseUrl: baseUrl,
        token: token,
        source: widget.source,
      );
      if (!mounted) return;
      setState(() {
        _session = session;
        _loading = false;
        _statusMessage = '等待扫码';
      });
      _timer = Timer.periodic(const Duration(seconds: 2), (_) {
        unawaited(_poll());
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '生成二维码失败：$error';
      });
    }
  }

  Future<void> _poll() async {
    final session = _session;
    if (session == null || _polling || _success) return;
    _polling = true;
    try {
      final baseUrl = ref.read(onlineBaseUrlProvider);
      final token = await ref.read(onlineTokenProvider.future);
      final result = await rust_online.onlineQrCheck(
        baseUrl: baseUrl,
        token: token,
        source: widget.source,
        key: session.key,
      );
      if (!mounted) return;

      switch (result.status) {
        case 'waiting':
          setState(() => _statusMessage = '等待扫码');
        case 'scanned':
          setState(() => _statusMessage = '已扫码，请在手机上确认');
        case 'success':
          _timer?.cancel();
          setState(() {
            _success = true;
            _statusMessage = result.cookieSaved ? '登录成功' : '登录成功，但 Cookie 未保存';
          });
          ref.invalidate(onlinePlatformStatusesProvider);
          ref.invalidate(onlineUserPlaylistsProvider);
          ref.invalidate(onlineUserProfileProvider);
        case 'expired':
          _timer?.cancel();
          setState(() => _statusMessage = '二维码已过期，请刷新');
        case 'failed':
          _timer?.cancel();
          setState(
            () => _statusMessage = result.message.isEmpty
                ? '登录失败'
                : '登录失败：${result.message}',
          );
        default:
          setState(() => _statusMessage = result.message);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _statusMessage = '查询登录状态失败：$error');
    } finally {
      _polling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: SpotifyTokens.backgroundBase,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: SpotifyTokens.backgroundHighlight,
                borderRadius: SpotifyTokens.radiusLarger2All,
              ),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _hint,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 24),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: CircularProgressIndicator(
                          color: SpotifyTokens.green,
                        ),
                      )
                    else if (_error != null)
                      _buildError(theme)
                    else if (_success)
                      _buildSuccess(theme)
                    else
                      _buildQr(theme),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQr(ThemeData theme) {
    final session = _session;
    if (session == null) return const SizedBox.shrink();
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: SpotifyTokens.radiusLarger2All,
          ),
          child: _buildQrImage(session),
        ),
        const SizedBox(height: 16),
        Text(_statusMessage, style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        TextButton(onPressed: _start, child: const Text('刷新二维码')),
      ],
    );
  }

  Widget _buildError(ThemeData theme) {
    return Column(
      children: <Widget>[
        const Icon(
          Icons.error_outline,
          color: SpotifyTokens.textSubdued,
          size: 48,
        ),
        const SizedBox(height: 16),
        Text(
          _error!,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        FilledButton(onPressed: _start, child: const Text('重试')),
      ],
    );
  }

  Widget _buildSuccess(ThemeData theme) {
    return Column(
      children: <Widget>[
        const Icon(Icons.check_circle, color: SpotifyTokens.green, size: 64),
        const SizedBox(height: 16),
        Text(_statusMessage, style: theme.textTheme.titleMedium),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('完成'),
        ),
      ],
    );
  }

  Widget _buildQrImage(rust_online.UiOnlineQrSession session) {
    final data = _decodeDataUrl(session.imageUrl);
    if (data != null) {
      return Image.memory(data, width: 220, height: 220, gaplessPlayback: true);
    }
    if (session.imageUrl.startsWith('http://') ||
        session.imageUrl.startsWith('https://')) {
      return Image.network(
        session.imageUrl,
        width: 220,
        height: 220,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => _qrFromUrl(session.url),
      );
    }
    return _qrFromUrl(session.url);
  }

  Widget _qrFromUrl(String url) {
    if (url.isEmpty) {
      return const SizedBox(
        width: 220,
        height: 220,
        child: Center(child: Text('二维码链接为空')),
      );
    }
    return QrImageView(data: url, size: 220, backgroundColor: Colors.white);
  }

  Uint8List? _decodeDataUrl(String value) {
    final comma = value.indexOf(',');
    if (comma < 0) return null;
    try {
      return base64Decode(value.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  String get _title {
    return switch (widget.source) {
      'netease' => '登录网易云音乐',
      'qq' => '登录 QQ 音乐',
      'qq_wx' => '微信扫码登录 QQ 音乐',
      _ => '扫码登录',
    };
  }

  String get _hint {
    return switch (widget.source) {
      'netease' => '请使用网易云音乐 App 扫码',
      'qq' => '请使用 QQ 音乐 App 扫码',
      'qq_wx' => '请使用微信扫码',
      _ => '请使用对应 App 扫码',
    };
  }
}
