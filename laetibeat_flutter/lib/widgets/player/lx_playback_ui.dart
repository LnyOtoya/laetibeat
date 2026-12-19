import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:laetibeat/src/rust/api/simple.dart' as rust;
import 'package:material_3_expressive/material_3_expressive.dart';

import '../../features/online/lx_search_provider.dart';
import '../../features/online/lx_track.dart';
import '../../l10n/generated/app_localizations.dart';

/// 播放能力三态。
enum LxPlaybackStatus {
  /// 已就绪且该平台有可用源。
  ready,

  /// 运行时还在初始化（源脚本可能十几秒），可以等待。
  preparing,

  /// 没有启用源 / 初始化失败：需要用户去设置页处理。
  unavailable,
}

/// 当前平台的可播状态。
///
/// 关键点：**"还在初始化"不等于"不可用"**。以前把二者混在一起，导致首次
/// 启动时点播放会误报"请先导入音源"。
LxPlaybackStatus lxPlaybackStatus(WidgetRef ref, String? platform) {
  if (platform == null || platform.isEmpty) return LxPlaybackStatus.unavailable;
  final runtime = ref.read(lxRuntimeProvider);
  if (runtime.isLoading && !runtime.hasValue) return LxPlaybackStatus.preparing;
  if (runtime.hasError) return LxPlaybackStatus.unavailable;
  final snapshot = runtime.value;
  if (snapshot == null) return LxPlaybackStatus.unavailable;
  if (snapshot.playablePlatforms.contains(platform)) {
    return LxPlaybackStatus.ready;
  }
  // 还有已启用源未加载：此时"不可播"只是未知，值得等一等。
  if (snapshot.warming) return LxPlaybackStatus.preparing;
  return LxPlaybackStatus.unavailable;
}

/// 播放前确保平台可播。
///
/// - 已就绪：直接返回 true；
/// - 初始化中：提示"正在准备音源"并等待（最长 60s），就绪后返回 true；
/// - 仍不可用：提示需要导入/启用源，返回 false。
Future<bool> ensureLxPlayable(
  BuildContext context,
  WidgetRef ref,
  String? platform,
  AppLocalizations l10n,
) async {
  final status = lxPlaybackStatus(ref, platform);
  if (status == LxPlaybackStatus.ready) return true;

  if (status == LxPlaybackStatus.preparing) {
    M3ESnackbar.show(context, message: l10n.lxSourcePreparing);
    final ready = await ref
        .read(lxRuntimeProvider.notifier)
        .ensurePlayable(platform ?? '');
    if (ready) return true;
    if (!context.mounted) return false;
    M3ESnackbar.show(context, message: l10n.lxSearchSourceRequired);
    return false;
  }

  // 之前初始化失败过：先给一次重试机会，避免一次失败就一直判定不可用。
  if (ref.read(lxRuntimeProvider).hasError) {
    ref.invalidate(lxRuntimeProvider);
    final ready = await ref
        .read(lxRuntimeProvider.notifier)
        .ensurePlayable(platform ?? '');
    if (ready) return true;
    if (!context.mounted) return false;
  }

  M3ESnackbar.show(context, message: l10n.lxSearchSourceRequired);
  return false;
}

String lxPlatformLabel(AppLocalizations l10n, String platform) =>
    switch (platform) {
      'kw' => l10n.lxPlatformKw,
      'kg' => l10n.lxPlatformKg,
      'tx' => l10n.lxPlatformTx,
      'wy' => l10n.lxPlatformWy,
      'mg' => l10n.lxPlatformMg,
      _ => platform,
    };

/// 列表中展示用的音质标签；没有音质信息时返回 null。
String? lxQualityLabel(AppLocalizations l10n, rust.UiTrack track) {
  final types = lxAvailableQualities(track.sourceExtraJson);
  if (types.isEmpty) return null;
  return switch (types.first) {
    'flac24bit' => l10n.lxQualityFlac24Bit,
    'flac' => l10n.lxQualityFlac,
    '320k' => l10n.lxQuality320,
    '128k' => l10n.lxQuality128,
    _ => types.first,
  };
}
