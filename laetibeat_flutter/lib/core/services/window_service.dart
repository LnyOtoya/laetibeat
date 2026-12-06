import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 窗口管理能力。
///
/// Linux 端由 `linux/runner/my_application.cc` 注册 `laetibeat/window`
/// MethodChannel；Flutter 只负责绘制标题栏，原生侧负责真正的窗口操作。
abstract interface class WindowService {
  Future<void> initialize();

  Future<void> minimize();

  Future<void> toggleMaximize();

  Future<void> close();

  Future<void> startDragging();
}

class DesktopWindowService implements WindowService {
  const DesktopWindowService();

  static const MethodChannel _channel = MethodChannel('laetibeat/window');

  @override
  Future<void> initialize() async {}

  @override
  Future<void> minimize() => _channel.invokeMethod<void>('minimize');

  @override
  Future<void> toggleMaximize() =>
      _channel.invokeMethod<void>('toggleMaximize');

  @override
  Future<void> close() => _channel.invokeMethod<void>('close');

  @override
  Future<void> startDragging() => _channel.invokeMethod<void>('startDragging');
}

/// 移动端没有桌面窗口概念，保持空实现。
class NoopWindowService implements WindowService {
  const NoopWindowService();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> minimize() async {}

  @override
  Future<void> toggleMaximize() async {}

  @override
  Future<void> close() async {}

  @override
  Future<void> startDragging() async {}
}

final windowServiceProvider = Provider<WindowService>((ref) {
  throw UnimplementedError('windowServiceProvider 必须在 bootstrap 中注入');
});
