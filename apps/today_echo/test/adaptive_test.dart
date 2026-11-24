/// 平台适配测试（环 3b 改测 Prism 壳，TECH §2.2.2 / §6.1）：
/// 窄屏浮动玻璃 NavigationDock；宽屏（≥840）Prism NavigationSidebar
/// （品牌区 / 隐私注记 / 可收缩 / 计数角标）；840 临界；设置入口分流；
/// textScaler 2.0（钳制上限 1.6）下壳层不溢出。
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/icons/icons.dart' show GlyphIcon;
import 'package:prism_ui/prism_ui.dart' as prism;

import 'helpers.dart';

void main() {
  testWidgets('窄屏使用浮动 NavigationDock（不是侧栏 / Material 底栏）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    expect(find.byType(prism.NavigationDock), findsOneWidget);
    expect(find.byType(prism.NavigationSidebar), findsNothing);
    expect(find.byType(prism.NavigationBar), findsNothing);
    expect(find.text('今天'), findsWidgets);
  });

  testWidgets('宽屏使用 Prism NavigationSidebar（不是 dock / Material 侧栏）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    expect(find.byType(prism.NavigationSidebar), findsOneWidget);
    expect(find.byType(prism.NavigationDock), findsNothing);
    // 品牌区与底部常驻隐私注记保留。
    expect(find.text('今日回响'), findsOneWidget);
    expect(find.text('降噪与说话人分离在本机完成；正式转写默认本机，可选发你自部署的服务，不出第三方。'), findsOneWidget);
  });

  testWidgets('840 临界宽度：839 走 dock、840 走侧栏', (tester) async {
    final backend = await onboardedBackend();

    setWindowSize(tester, const Size(839, 900));
    await pumpApp(tester, backend);
    expect(find.byType(prism.NavigationDock), findsOneWidget, reason: '839 应仍是 dock');
    expect(find.byType(prism.NavigationSidebar), findsNothing);

    setWindowSize(tester, const Size(840, 900));
    await tester.pumpAndSettle();
    expect(find.byType(prism.NavigationDock), findsNothing, reason: '840 应切到侧栏');
    expect(find.byType(prism.NavigationSidebar), findsOneWidget);
  });

  testWidgets('侧栏可收缩/展开：收缩态只剩图标条，品牌文字隐藏', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // 收缩：点切换钮（库内 tooltip 用 UiLocalizations.showLess，按下前
    // 是「收起」语义的切换钮）。直接断言品牌文字随收缩消失。
    expect(find.text('今日回响'), findsOneWidget);
    // 切换钮没有稳定 key，用 NavigationSidebar 内部展开开关的语义行为：
    // 点击侧栏第一行的切换钮（showLess tooltip）后品牌文字消失。
    final toggle = find.byTooltip('收起');
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('今日回响'), findsNothing, reason: '收缩态品牌文字隐藏');
    expect(find.byType(prism.NavigationSidebar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宽屏点侧栏「设置」弹设置弹窗；可反复打开（桌面分流保留）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    await tester.tap(find.byKey(const ValueKey('设置')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(find.text('静音停止时长'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-dialog-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('设置')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏 dock 点「设置」切 settings Tab（不分流弹窗）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-dialog-content')), findsNothing);
    expect(find.text('静音停止时长'), findsOneWidget);

    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    expect(find.text('试一试：'), findsOneWidget);
  });

  testWidgets('侧栏计数角标：待确认 1 →「归置」行叠自绘角标；清零后消失', (tester) async {
    final backend = await onboardedBackend();
    // 种子里有一段 pending（40 天前）→ 角标显示 1。
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);
    expect(find.byKey(const ValueKey('side-nav-badge-1')), findsOneWidget);
    expect(find.text('1'), findsWidgets);

    // 清掉全部片段（包括 pending）→ 角标消失。
    for (final r in await backend.recordings.all()) {
      await backend.recordings.delete(r.id);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('side-nav-badge-1')), findsNothing);
  });

  testWidgets('侧栏计数角标：当天没有总结时「总结」行显示已确认段数', (tester) async {
    final backend = await onboardedBackend();
    // 清掉种子总结 →「总结」行显示已确认段数（demo 有 1 段已确认）。
    backend.summaries.debugClear();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    expect(find.byKey(const ValueKey('side-nav-badge-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('side-nav-badge-1')), findsOneWidget);
  });

  testWidgets('dock 计数角标：窄屏同样显示待确认数字角标', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    expect(find.byKey(const ValueKey('dock-badge-1')), findsOneWidget);
  });

  testWidgets('dock 计数角标：600 与 839 档角标中心对齐对应 item（P2-1 回归）', (tester) async {
    // 锁 ref 6c47901 实际布局：item 中心 = 29 + (i+0.5)×(W-58)/5（实测
    // 0.00 偏差，见 adaptive_scaffold.dart _DockBadges 推算注释）。旧封顶
    // 模型在 600px 偏 41–49px、839px 角标落到相邻 item 上。
    final backend = await onboardedBackend();
    for (final w in [600.0, 839.0]) {
      setWindowSize(tester, Size(w, 900));
      await pumpApp(tester, backend);

      // 种子有 1 段 pending → 归置角标（badge-1）存在；dock 内 5 个
      // GlyphIcon 顺序与 destinations 一致，item 1 即「归置」。
      final badge = find.byKey(const ValueKey('dock-badge-1'));
      expect(badge, findsOneWidget, reason: 'W=$w 归置角标应存在');
      final badgeCenter = tester.getCenter(badge).dx;
      final itemCenter = tester.getCenter(find.byType(GlyphIcon).at(1)).dx;
      // 角标半宽随 '1' 字符实际宽度（约 10px），中心与 item 中心差 ≤4px。
      expect(
        (badgeCenter - itemCenter).abs(),
        lessThan(4),
        reason: 'W=$w 归置角标中心应落在「归置」item 中心附近（实测 $badgeCenter vs $itemCenter）',
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('textScaler 2.0（PrismApp 钳制 1.6）下壳层不溢出', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    // PrismApp 的 _TextScale 读 platformDispatcher.textScaleFactor 并
    // 钳制到 [0.85, 1.6]（TECH §2.1）——系统 2.0 实际渲染 1.6。
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, backend);

    expect(tester.takeException(), isNull);
    expect(find.byType(prism.NavigationSidebar), findsOneWidget);

    // 窄屏 dock 同验。
    setWindowSize(tester, const Size(600, 900));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(prism.NavigationDock), findsOneWidget);
  });
}
