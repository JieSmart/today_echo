/// 测试公共工具：DemoBackend + ProviderScope 包装、直接 pump 页面的 l10n 包装。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/adaptive/app_view_scope.dart';
import 'package:today_echo/ui/app.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/l10n/app_ui_localizations.dart';
import 'package:today_echo/ui/theme/theme.dart';

/// PrismApp 全套委托（与 app.dart 一致；环 13 起无 Material 本地化委托）。
const _appDelegates = [
  AppLocalizations.delegate,
  AppUiLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];

/// 构造一个已完成引导的演示 backend（可直接进入主界面）。
Future<DemoBackend> onboardedBackend({AppSettings? settings, UpdateChecker? updateChecker}) async {
  final backend = DemoBackend(updateChecker: updateChecker);
  await backend.settings.save((settings ?? const AppSettings()).copyWith(onboardingDone: true));
  return backend;
}

/// pump 完整 App（TodayEchoApp，内部已是 PrismApp）。语言跟随系统的设置在
/// 测试里固定为中文。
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

/// PrismApp 的 builder（与 app.dart 一致，环 13 起无 Material 桥）：注入
/// 840 断点（ViewScope）与按钮主题档（P2b + 换蓝复检 P2a：ButtonTheme
/// filled = recordingDeep 实心底、text = 亮色 recordingInk / 暗色
/// recording，亮度按当前 Theme 取）——树内组件全部走 prism.ColorScheme.of /
/// AppTextStyle，无 Material ThemeData 依赖。
Widget _viewScopeBuilder(BuildContext context, Widget? child) => prism.ButtonTheme.merge(
  data: EchoPrismTheme.buttonTheme(prism.Theme.brightnessOf(context)),
  // 与 app.dart 同构：覆盖 PrismApp 的 WidgetsApp 诊断 fallback 样式
  // （红字黄双下划线——裸手写样式文本会继承），裸文本走主题 body 默认。
  child: DefaultTextStyle(
    style: prism.AppTextStyle.body.of(context),
    child: LayoutBuilder(builder: (context, constraints) => AppViewScope(child: child!)),
  ),
);

/// pump 单个页面（带 l10n），默认中文。PrismApp 包装（TECH §6.1）：
/// theme=EchoPrismTheme.light、darkTheme=dark、delegates 全套含
/// AppUiLocalizations、builder 内 AppViewScope 840。`themeMode` 用于明暗
/// 各验一次的用例（如 gpt_markdown 显式配色 M5 验收）。
///
/// textScaler 验收口径与 adaptive_test 一致（「系统 2.0 输入 → 实际渲染
/// 1.6」）：PrismApp 的 `_TextScale` 在 textScale==null 时读
/// `platformDispatcher.textScaleFactor`（**不读继承的 MediaQuery**，且
/// `_TextScaler` 会重新注入 `TextScaler.linear(factor)` 覆盖外层，见 prism
/// app.dart）——外层包 MediaQuery textScaler 是假绿，用例必须设
/// `tester.platformDispatcher.textScaleFactorTestValue = 2.0`（addTearDown
/// 复位）；min/max 钳制 0.85/1.6 与 app.dart 对齐（TECH §2.1）。
Future<void> pumpPage(
  WidgetTester tester,
  Widget page,
  List<Override> overrides, {
  Locale locale = const Locale('zh'),
  prism.ThemeMode themeMode = prism.ThemeMode.light,
}) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: prism.PrismApp(
        locale: locale,
        theme: EchoPrismTheme.light(),
        darkTheme: EchoPrismTheme.dark(),
        themeMode: themeMode,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: _appDelegates,
        minTextScale: 0.85,
        maxTextScale: 1.6,
        builder: _viewScopeBuilder,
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
      child: prism.PrismApp(
        locale: locale,
        theme: EchoPrismTheme.light(),
        darkTheme: EchoPrismTheme.dark(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: _appDelegates,
        // 与 pumpPage 同口径 0.85/1.6（BACKLOG 环 6 P3：原缺 min/max，
        // 未来该路径做 textScale 测试会与真 app 行为不符）。
        minTextScale: 0.85,
        maxTextScale: 1.6,
        builder: _viewScopeBuilder,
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
