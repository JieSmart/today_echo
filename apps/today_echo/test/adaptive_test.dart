/// 平台适配测试（环 3b 改测 Prism 壳，TECH §2.2.2 / §6.1）：
/// 窄屏浮动玻璃 NavigationDock；宽屏（≥840）Prism NavigationSidebar
/// （品牌区 / 隐私注记 / 可收缩 / 计数角标）；840 临界；设置入口分流；
/// textScaler 2.0（钳制上限 1.6）下壳层不溢出。
library;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
    // 用户报障回归（品牌名黄色双下划线）：品牌名是裸手写 TextStyle，
    // 原先继承 PrismApp 的 WidgetsApp 诊断 fallback（红字 + 黄双下划线）。
    // app.dart builder 现以主题 body 样式覆盖默认文本样式，渲染出的
    // 样式须无下划线、非警示色。
    final brandStyle = tester.renderObject<RenderParagraph>(find.text('今日回响')).text.style;
    expect(brandStyle?.decoration, TextDecoration.none, reason: '品牌名不得继承诊断 fallback 的黄双下划线');
    expect(brandStyle?.decorationStyle, isNull);
    expect(brandStyle?.decorationColor, isNot(const Color(0xFFFFFF00)));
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

  testWidgets('收缩态侧栏宽度与库同口径 max(48, windowControls.width)，品牌图标完整可见（用户报障回归）', (tester) async {
    // 用户真机报障：外层宽度动画收缩端仍按 48，而库内收缩宽是
    // max(48, windowControls.width)=70（macOS 红绿灯占位 70 宽，
    // sidebar.dart:280）→ 库内容被外层裁掉右侧 22px，图标只剩左半。
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    await tester.tap(find.byTooltip('收起'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 测试跑在 macOS host（本项目 flutter test 只在 macOS 跑）：
    // AppViewScope 喂 windowControls=Size(70,28) → 收缩宽 = max(48, 70) = 70。
    final sidebarRect = tester.getRect(find.byType(prism.NavigationSidebar));
    expect(sidebarRect.width, 70, reason: '收缩态外层宽应等于 max(48, windowControls.width)=70');

    // 库内容按收缩宽 70 布局：导航图标（切换钮 + 目的地行）中心应与侧栏
    // 中心重合。旧实现外层只给 48，库内 Padding/ClipRect 仍按 70 算
    // （左 inset 12 → 图标 23..47，可见区只到 36），图标中心右偏约 11px、
    // 右半被裁——用户报障「所有图标只剩左半」。
    final navIconCenter = tester.getCenter(find.byType(GlyphIcon).first).dx;
    expect(
      navIconCenter,
      closeTo(sidebarRect.center.dx, 2),
      reason: '收缩态导航图标应居中于侧栏（旧实现被外层窄宽裁右半、中心偏右）',
    );

    // 品牌图标（自绘、按实际宽居中）同样完整可见。
    final brandIcon = find.byIcon(LucideIcons.audioWaveform);
    expect(brandIcon, findsOneWidget);
    final brandRect = tester.getRect(brandIcon);
    expect(brandRect.left, greaterThanOrEqualTo(sidebarRect.left), reason: '品牌图标左缘不得越出侧栏');
    expect(brandRect.right, lessThanOrEqualTo(sidebarRect.right), reason: '品牌图标右缘不得越出侧栏');
    expect(tester.takeException(), isNull);
  });

  testWidgets('展开动画任意中间帧不溢出：首帧（收缩宽）品牌区只留图标', (tester) async {
    // 真机启动日志回归：动画首帧侧栏宽仍是收缩宽 max(48,
    // windowControls.width)（macOS 70，padding 14×2 后内容宽 42；无窗口
    // 控件 48 / 20），而 expanded 标志已翻转——旧实现按布尔渲染 30px 的
    // 图标+间距在 48 档即右溢出 10px。修复后按 LayoutBuilder 实际宽度决定：
    // 内容宽 <90 只渲染居中图标（无文字），任意中间宽度都不溢出。
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // 收缩再展开，让侧栏从收缩宽 max(48, windowControls.width)（macOS 70）
    // 动画到 220（启动即展开的首帧直接是 220，只有收缩→展开路径会经过
    // 收缩宽起点帧）。
    await tester.tap(find.byTooltip('收起'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('展开'));
    // 首帧：动画起点，侧栏宽仍 ≈70（macOS，max(48, windowControls.width)）
    // ——旧实现在 48 档此帧即溢出。
    await tester.pump(Duration.zero);
    expect(tester.takeException(), isNull, reason: '展开动画首帧（收缩宽）不得 RenderFlex overflow');
    expect(find.text('今日回响'), findsNothing, reason: '首帧宽度不足，品牌文字应隐藏');
    expect(
      find.text('降噪与说话人分离在本机完成；正式转写默认本机，可选发你自部署的服务，不出第三方。'),
      findsNothing,
      reason: '首帧宽度不足，隐私注记文字应隐藏（避免「每行一个字」）',
    );

    // 逐帧推进动画（250ms / standard），任一时间点都不得溢出。
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 32));
      expect(tester.takeException(), isNull, reason: '展开动画第 ${i + 1} 帧不得溢出');
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('今日回响'), findsOneWidget, reason: '展开完成后品牌文字恢复');
    expect(
      find.text('降噪与说话人分离在本机完成；正式转写默认本机，可选发你自部署的服务，不出第三方。'),
      findsOneWidget,
      reason: '展开完成后隐私注记文字恢复',
    );
  });

  testWidgets('宽屏点侧栏左下角「设置」弹设置弹窗；可反复打开（桌面分流保留）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    await tester.tap(find.byKey(const Key('sidebar-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(find.text('静音停止时长'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-dialog-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sidebar-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面侧栏导航收为 4 个 destination（设置不占 Tab），左下角有设置入口', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // 4 个 destination：今天 / 归置 / 总结 / 搜索；设置改为侧栏左下角
    // 常驻入口（点开设置弹窗），不再是导航位。
    for (final label in ['今天', '归置', '总结', '搜索']) {
      expect(find.byKey(ValueKey(label)), findsOneWidget, reason: '侧栏应有「$label」destination');
    }
    expect(find.byKey(const ValueKey('设置')), findsNothing, reason: '桌面侧栏不再有设置 destination');

    // 设置入口：图标 + 文字，位于导航列表之下的侧栏左下角。
    final settingsButton = find.byKey(const Key('sidebar-settings'));
    expect(settingsButton, findsOneWidget);
    expect(find.descendant(of: settingsButton, matching: find.text('设置')), findsOneWidget);
    final navRect = tester.getRect(find.byType(prism.NavigationSidebar));
    final buttonRect = tester.getRect(settingsButton);
    expect(buttonRect.top, greaterThanOrEqualTo(navRect.bottom - 0.01), reason: '设置入口应在导航列表之下');
    expect(buttonRect.right, lessThanOrEqualTo(navRect.right), reason: '设置入口不应越出侧栏');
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
