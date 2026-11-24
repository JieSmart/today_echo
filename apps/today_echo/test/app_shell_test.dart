/// 根切换冒烟（TECH §6.2）：PrismApp 三态（loading / onboarding / 主壳）
/// 可渲染；主壳 5 Tab 切换保状态（IndexedStack，等价旧路由 indexedStack
/// 语义）；子页 push/pop 走 CardPageRoute。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/app.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/onboarding/onboarding_page.dart';
import 'package:today_echo/ui/pages/segment/segment_detail_page.dart';
import 'package:today_echo/ui/pages/sort/sort_page.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';
import 'package:today_echo/ui/providers/providers.dart';
import 'package:today_echo/ui/theme/theme.dart';

import 'helpers.dart';

void main() {
  testWidgets('loading 态：设置未就绪时渲染 Prism 加载页', (tester) async {
    final backend = DemoBackend();
    setWindowSize(tester, const Size(1200, 900));
    // 覆盖 settingsProvider 为永不发数据的流 → 一直 loading。
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...backend.overrides,
          settingsProvider.overrideWith((ref) => const Stream<AppSettings>.empty()),
        ],
        child: const TodayEchoApp(),
      ),
    );
    await tester.pump();
    expect(find.byType(prism.ActivityIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding 态：未完成引导时渲染引导页（混排期 Material 桥）', (tester) async {
    final backend = DemoBackend();
    setWindowSize(tester, const Size(1280, 900));
    await pumpApp(tester, backend);
    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(find.text('隐私说明'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('主壳：5 Tab 切换保状态（IndexedStack）——搜索词跨 Tab 保留', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 900));
    await pumpApp(tester, backend);

    // 进搜索 Tab 输入查询词。
    await tester.tap(find.byKey(const ValueKey('搜索')));
    await tester.pumpAndSettle();
    // 环 8 起搜索框为 prism.SearchField（内部 prism.TextField，非 Material）。
    final field = find.byType(prism.TextField);
    expect(field, findsOneWidget, reason: '搜索页应有输入框');
    await tester.enterText(field, '站会');
    await tester.pump(const Duration(milliseconds: 350)); // 越过 300ms 防抖

    // 切走再切回：IndexedStack 保各 Tab 的 State，查询词不丢。
    //（桌面 macOS 点「设置」走弹窗分流、不切 Tab，这里用「归置」验证。）
    await tester.tap(find.byKey(const ValueKey('归置')));
    await tester.pumpAndSettle();
    expect(find.byType(SortPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('搜索')));
    await tester.pumpAndSettle();
    final restored = tester.widget<prism.TextField>(find.byType(prism.TextField));
    expect(restored.controller?.text, '站会');
    expect(tester.takeException(), isNull);
  });

  testWidgets('主壳：壳层为 Prism 形态（PrismApp 树内无 Material 壳）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 900));
    await pumpApp(tester, backend);
    expect(find.byType(prism.PrismApp), findsOneWidget);
    expect(find.byType(prism.NavigationSidebar), findsOneWidget);
  });

  testWidgets('明暗切换：themeMode 直达 Prism 主题（内置 ThemeCrossFade 淡入淡出）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 900));
    // 亮色入口（TodayEchoApp 默认 system，测试环境为亮）。
    await pumpApp(tester, backend);
    expect(prism.Theme.brightnessOf(tester.element(find.byType(TodayPage))), Brightness.light);

    // 暗色入口（PrismApp themeMode 直接生效；淡入淡出是库内 ThemeCrossFade）。
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: const TodayEchoApp(themeMode: prism.ThemeMode.dark),
      ),
    );
    await tester.pumpAndSettle();
    expect(prism.Theme.brightnessOf(tester.element(find.byType(TodayPage))), Brightness.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Prism 主题覆盖 root Navigator：推入子页与弹窗取 Prism 主题，不吃 fallback 紫（明暗各一遍）', (tester) async {
    // P1 回归（环 3a+3b 审查，环 13 清零后更新）：Material 桥已删，PrismApp
    // 的 Theme（Prism ThemeData）覆盖整个 Navigator——推入的子页
    // （CardPageRoute）与弹窗都应解析到 EchoPrismTheme，不落 Flutter SDK
    // fallback 主题（primary=0xFF6750A4 紫）。
    final backend = await onboardedBackend();
    // 侧栏 destination 的 ValueKey 是本地化 label：固定中文（与 pumpApp 一致）。
    tester.platformDispatcher
      ..localeTestValue = const Locale('zh')
      ..localesTestValue = const [Locale('zh')];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final dark in [false, true]) {
      setWindowSize(tester, const Size(1200, 900));
      await tester.pumpWidget(
        ProviderScope(
          overrides: backend.overrides,
          child: TodayEchoApp(themeMode: dark ? prism.ThemeMode.dark : prism.ThemeMode.light),
        ),
      );
      await tester.pumpAndSettle();

      final expected = (dark ? EchoPrismTheme.dark() : EchoPrismTheme.light()).colorScheme.primary;
      expect(
        expected,
        isNot(equals(const Color(0xFF6750A4))),
        reason: 'Prism 主题 primary 应为蓝档而非 M3 fallback 紫',
      );

      // 推入的子页：时间轴片段卡 → SegmentDetailPage（CardPageRoute）。
      await tester.tap(find.byKey(const Key('play-demo-20260101-090000-000')));
      await tester.pumpAndSettle();
      final pageCtx = tester.element(find.byType(SegmentDetailPage));
      final pagePrimary = prism.ColorScheme.of(pageCtx).primary;
      expect(pagePrimary, expected, reason: '推入子页应解析到 Prism 主题（暗=$dark）');
      expect(
        pagePrimary,
        isNot(equals(const Color(0xFF6750A4))),
        reason: '推入子页不得落 fallback 紫（暗=$dark）',
      );

      // 弹窗：桌面侧栏左下角「设置」→ 设置弹窗。
      Navigator.of(pageCtx).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sidebar-settings')));
      await tester.pumpAndSettle();
      final dialogCtx = tester.element(find.byKey(const Key('settings-dialog-content')));
      final dialogPrimary = prism.ColorScheme.of(dialogCtx).primary;
      expect(dialogPrimary, expected, reason: '弹窗应解析到 Prism 主题（暗=$dark）');
      expect(
        dialogPrimary,
        isNot(equals(const Color(0xFF6750A4))),
        reason: '弹窗不得落 fallback 紫（暗=$dark）',
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('settings-dialog-close')));
      await tester.pumpAndSettle();
    }
  });
}
