import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../features/settings/persistence.dart';
import '../desktop_navigation.dart';

const String _sidebarVisibleKey = 'desktop.sidebar.visible';
const String _sidebarWidthKey = 'desktop.sidebar.width';
const String _dockVisibleKey = 'desktop.dock.visible';
const String _dockWidthKey = 'desktop.dock.width';

const double kDesktopSidebarDefaultWidth = 260;
const double kDesktopSidebarMinWidth = 200;
const double kDesktopSidebarMaxWidth = 360;
const double kDesktopDockDefaultWidth = 380;
const double kDesktopDockMinWidth = 320;
const double kDesktopDockMaxWidth = 560;
const double kDesktopContentMinWidth = 480;
const double kDesktopResizeHandleWidth = 8;

class DesktopShellState {
  const DesktopShellState({
    required this.sidebarVisible,
    required this.sidebarWidth,
    required this.playbackDockVisible,
    required this.playbackDockWidth,
    required this.destination,
  });

  final bool sidebarVisible;
  final double sidebarWidth;
  final bool playbackDockVisible;
  final double playbackDockWidth;
  final DesktopDestination destination;

  DesktopShellState copyWith({
    bool? sidebarVisible,
    double? sidebarWidth,
    bool? playbackDockVisible,
    double? playbackDockWidth,
    DesktopDestination? destination,
  }) {
    return DesktopShellState(
      sidebarVisible: sidebarVisible ?? this.sidebarVisible,
      sidebarWidth: sidebarWidth ?? this.sidebarWidth,
      playbackDockVisible: playbackDockVisible ?? this.playbackDockVisible,
      playbackDockWidth: playbackDockWidth ?? this.playbackDockWidth,
      destination: destination ?? this.destination,
    );
  }
}

class DesktopShellController extends Notifier<DesktopShellState> {
  @override
  DesktopShellState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return DesktopShellState(
      sidebarVisible: prefs.getBool(_sidebarVisibleKey) ?? false,
      sidebarWidth: _clamp(
        prefs.getDouble(_sidebarWidthKey) ?? kDesktopSidebarDefaultWidth,
        kDesktopSidebarMinWidth,
        kDesktopSidebarMaxWidth,
      ),
      playbackDockVisible: prefs.getBool(_dockVisibleKey) ?? false,
      playbackDockWidth: _clamp(
        prefs.getDouble(_dockWidthKey) ?? kDesktopDockDefaultWidth,
        kDesktopDockMinWidth,
        kDesktopDockMaxWidth,
      ),
      destination: DesktopDestination.home,
    );
  }

  Future<void> setSidebarVisible(bool visible) async {
    if (state.sidebarVisible == visible) return;
    state = state.copyWith(sidebarVisible: visible);
    await ref
        .read(sharedPreferencesProvider)
        .setBool(_sidebarVisibleKey, visible);
  }

  Future<void> toggleSidebar() => setSidebarVisible(!state.sidebarVisible);

  Future<void> setPlaybackDockVisible(bool visible) async {
    if (state.playbackDockVisible == visible) return;
    state = state.copyWith(playbackDockVisible: visible);
    await ref.read(sharedPreferencesProvider).setBool(_dockVisibleKey, visible);
  }

  Future<void> togglePlaybackDock() =>
      setPlaybackDockVisible(!state.playbackDockVisible);

  void selectDestination(DesktopDestination destination) {
    if (state.destination == destination) return;
    state = state.copyWith(destination: destination);
  }

  void resizeSidebar(double delta, {required double maxWidth}) {
    final raw = state.sidebarWidth + delta;
    if (raw < kDesktopSidebarMinWidth - 24) {
      state = state.copyWith(sidebarVisible: false);
      return;
    }
    state = state.copyWith(
      sidebarWidth: _clamp(raw, kDesktopSidebarMinWidth, maxWidth),
    );
  }

  void resizePlaybackDock(double delta, {required double maxWidth}) {
    final raw = state.playbackDockWidth + delta;
    if (raw < kDesktopDockMinWidth - 24) {
      state = state.copyWith(playbackDockVisible: false);
      return;
    }
    state = state.copyWith(
      playbackDockWidth: _clamp(raw, kDesktopDockMinWidth, maxWidth),
    );
  }

  Future<void> commitSidebarWidth() async {
    await ref
        .read(sharedPreferencesProvider)
        .setDouble(_sidebarWidthKey, state.sidebarWidth);
  }

  Future<void> commitPlaybackDockWidth() async {
    await ref
        .read(sharedPreferencesProvider)
        .setDouble(_dockWidthKey, state.playbackDockWidth);
  }

  void resetSidebarWidth() {
    state = state.copyWith(sidebarWidth: kDesktopSidebarDefaultWidth);
    unawaited(commitSidebarWidth());
  }

  void resetPlaybackDockWidth() {
    state = state.copyWith(playbackDockWidth: kDesktopDockDefaultWidth);
    unawaited(commitPlaybackDockWidth());
  }
}

final desktopShellProvider =
    NotifierProvider<DesktopShellController, DesktopShellState>(
      DesktopShellController.new,
    );

double _clamp(double value, double min, double max) =>
    value < min ? min : (value > max ? max : value);
