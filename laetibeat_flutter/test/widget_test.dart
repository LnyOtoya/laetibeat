import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laetibeat/app/app_form_factor.dart';
import 'package:laetibeat/app/app_size.dart';

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('android/iOS map to mobile form factor', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(detectAppFormFactor(), AppFormFactor.mobile);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(detectAppFormFactor(), AppFormFactor.mobile);
  });

  test('desktop platforms map to desktop form factor', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(detectAppFormFactor(), AppFormFactor.desktop);

    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(detectAppFormFactor(), AppFormFactor.desktop);

    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(detectAppFormFactor(), AppFormFactor.desktop);
  });

  test('single pane policy depends only on width', () {
    expect(isSinglePaneWidth(400), isTrue);
    expect(isSinglePaneWidth(kSinglePaneBreakpoint), isFalse);
    expect(isSinglePaneWidth(1200), isFalse);
  });

  test('window size classes use canonical Material 3 breakpoints', () {
    expect(AppBreakpoints.fromWidth(599), AppSizeClass.compact);
    expect(AppBreakpoints.fromWidth(600), AppSizeClass.medium);
    expect(AppBreakpoints.fromWidth(839), AppSizeClass.medium);
    expect(AppBreakpoints.fromWidth(840), AppSizeClass.expanded);
    expect(AppBreakpoints.fromWidth(1199), AppSizeClass.expanded);
    expect(AppBreakpoints.fromWidth(1200), AppSizeClass.large);
    expect(AppBreakpoints.fromWidth(1600), AppSizeClass.extraLarge);
  });
}
