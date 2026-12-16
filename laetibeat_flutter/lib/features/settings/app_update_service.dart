import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_info_provider.dart';

const String _releaseApi =
    'https://api.github.com/repos/LnyOtoya/laetibeat/releases/latest';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.version,
    required this.releaseUrl,
    required this.notes,
    required this.apkUrl,
  });

  final String version;
  final String releaseUrl;
  final String notes;
  final String? apkUrl;
}

class AppUpdateService {
  const AppUpdateService(this._ref);

  final Ref _ref;

  Future<AppUpdateInfo?> fetch() async {
    final package = await _ref.read(packageInfoProvider.future);
    final current = _normalizeVersion(package.version);
    final client = HttpClient();
    try {
      final request = await client
          .getUrl(Uri.parse(_releaseApi))
          .timeout(const Duration(seconds: 8));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Laetibeat/${package.version}',
      );
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      final response = await request.close().timeout(
        const Duration(seconds: 8),
      );
      if (response.statusCode != HttpStatus.ok) return null;
      final body = await utf8.decoder.bind(response).join();
      final json = jsonDecode(body);
      if (json is! Map) return null;
      final tag = (json['tag_name'] as String? ?? '').trim();
      final latest = _normalizeVersion(tag);
      if (!_isNewer(latest, current)) return null;
      final assets = json['assets'];
      final assetList = assets is List ? assets : const <dynamic>[];
      final variant = _abiAssetName();
      String? apkUrl;
      if (variant != null) {
        for (final asset in assetList) {
          if (asset is! Map) continue;
          final name = asset['name'] as String? ?? '';
          final url = asset['browser_download_url'] as String? ?? '';
          if (name.endsWith('-$variant.apk') && url.isNotEmpty) {
            apkUrl = url;
            break;
          }
        }
      }
      return AppUpdateInfo(
        version: latest,
        releaseUrl: json['html_url'] as String? ?? '',
        notes: (json['body'] as String? ?? '').trim(),
        apkUrl: apkUrl,
      );
    } finally {
      client.close(force: true);
    }
  }
}

final appUpdateServiceProvider = Provider<AppUpdateService>(
  (ref) => AppUpdateService(ref),
);

Future<void> openAppUpdate(AppUpdateInfo info) async {
  final target = Uri.tryParse(info.apkUrl ?? info.releaseUrl);
  if (target == null) return;
  await launchUrl(target, mode: LaunchMode.externalApplication);
}

String _normalizeVersion(String value) {
  var text = value.trim();
  if (text.startsWith('v') || text.startsWith('V')) {
    text = text.substring(1);
  }
  final dash = text.indexOf('-');
  return dash >= 0 ? text.substring(0, dash) : text;
}

bool _isNewer(String latest, String current) {
  final a = _versionParts(latest);
  final b = _versionParts(current);
  final length = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < length; i++) {
    final av = i < a.length ? a[i] : 0;
    final bv = i < b.length ? b[i] : 0;
    if (av != bv) return av > bv;
  }
  return false;
}

List<int> _versionParts(String value) {
  return value
      .split('.')
      .map((part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList(growable: false);
}

String? _abiAssetName() {
  try {
    final abi = Abi.current();
    if (abi == Abi.androidArm64) return 'arm64-v8a';
    if (abi == Abi.androidArm) return 'armeabi-v7a';
    if (abi == Abi.androidX64) return 'x86_64';
  } catch (_) {}
  return null;
}
