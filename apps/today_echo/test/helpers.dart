/// 测试公共工具：DemoBackend + ProviderScope 包装、直接 pump 页面的 l10n 包装。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/app.dart';
import 'package:today_echo/ui/demo/demo.dart';

/// 构造一个已完成引导的演示 backend（可直接进入主界面）。
Future<DemoBackend> onboardedBackend({AppSettings? settings}) async {
  final backend = DemoBackend();
  await backend.settings.save((settings ?? const AppSettings()).copyWith(onboardingDone: true));
  return backend;
}

/// pump 完整 App（TodayEchoApp）。语言跟随系统的设置在测试里固定为中文。
Future<void> pumpApp(
  WidgetTester tester,
  DemoBackend backend, {
  List<Override> extra = const [],
}) async {
  tester.platformDispatcher
    ..localeTestValue = const Locale('zh')
    ..localesTestValue = const [Locale('zh')]
    // 波形等常驻动画在「减少动态效果」下不转，pumpAndSettle 才能结束。
    ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(overrides: [...backend.overrides, ...extra], child: const TodayEchoApp()),
  );
  await tester.pumpAndSettle();
}

/// pump 单个页面（带 l10n），默认中文。
Future<void> pumpPage(
  WidgetTester tester,
  Widget page,
  List<Override> overrides, {
  Locale locale = const Locale('zh'),
}) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: page,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// pump 单个页面但不做 pumpAndSettle（页面含常驻动画——spinner/波形——时用）。
Future<void> pumpPageNoSettle(
  WidgetTester tester,
  Widget page,
  List<Override> overrides, {
  Locale locale = const Locale('zh'),
}) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: page,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

/// 设置测试窗口尺寸。
void setWindowSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// 点击可能被长内容（如下载清单）推出一屏之外的控件：先滚动到可见再点。
/// 点完不额外 pump，由调用方决定推进多少时间。
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}
