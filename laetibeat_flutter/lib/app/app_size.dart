import 'package:flutter/widgets.dart';

/// 窗口尺寸档位。与 [AppFormFactor] 是两个独立维度：
/// - AppFormFactor 决定使用哪套 Shell；
/// - AppSizeClass 决定 Shell 内部如何排版。
///
/// 采用 Material 3 adaptive 的窗口宽度档位，全应用只保留这一套断点定义。
enum AppSizeClass { compact, medium, expanded, large, extraLarge }

/// 桌面单栏折叠阈值。集中在这里，避免各页面散落魔法数字。
const double kSinglePaneBreakpoint = 720;

/// Material 3 window size class 的常用阈值。
const double kCompactMaxWidth = AppBreakpoints.compactMax;
const double kMediumMaxWidth = AppBreakpoints.mediumMax;

/// Material 3 adaptive 窗口宽度断点。
abstract final class AppBreakpoints {
  static const double compactMax = 600;
  static const double mediumMax = 840;
  static const double expandedMax = 1200;
  static const double largeMax = 1600;

  static AppSizeClass fromWidth(double width) {
    if (width < compactMax) return AppSizeClass.compact;
    if (width < mediumMax) return AppSizeClass.medium;
    if (width < expandedMax) return AppSizeClass.expanded;
    if (width < largeMax) return AppSizeClass.large;
    return AppSizeClass.extraLarge;
  }

  static AppSizeClass of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);
}

AppSizeClass appSizeClassOf(BuildContext context) => AppBreakpoints.of(context);

bool isSinglePaneWidth(
  double width, {
  double breakpoint = kSinglePaneBreakpoint,
}) {
  return width < breakpoint;
}
