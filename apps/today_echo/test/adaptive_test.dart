/// 平台适配测试：窄屏底部 NavigationBar，宽屏（≥ 840）自绘行式侧边栏
/// （原型 .side-nav：图标 + 文字同行、选中浅底圆角、琥珀数字角标、底部隐私注记）。
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('窄屏使用底部 NavigationBar', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('今天'), findsWidgets);
  });

  testWidgets('宽屏使用自绘行式侧边栏（不是 NavigationRail / NavigationBar）', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // 结构断言：宽屏是自绘行式导航，不再有 NavigationRail 的胶囊形态。
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    // 五个导航行都在（图标 + 文字同行）。
    expect(find.byKey(const Key('side-nav-今天')), findsOneWidget);
    expect(find.byKey(const Key('side-nav-归置')), findsOneWidget);
    expect(find.byKey(const Key('side-nav-总结')), findsOneWidget);
    expect(find.byKey(const Key('side-nav-搜索')), findsOneWidget);
    expect(find.byKey(const Key('side-nav-设置')), findsOneWidget);
    // 底部常驻隐私注记。
    expect(find.text('降噪与说话人分离在本机完成；正式转写默认本机，可选发你自部署的服务，不出第三方。'), findsOneWidget);
    // 侧栏行可点击切换页面。
    await tester.tap(find.byKey(const Key('side-nav-设置')));
    await tester.pumpAndSettle();
    expect(find.text('静音停止时长'), findsOneWidget);
  });

  testWidgets('840 临界宽度：839 走底栏、840 走侧栏', (tester) async {
    final backend = await onboardedBackend();

    setWindowSize(tester, const Size(839, 900));
    await pumpApp(tester, backend);
    expect(find.byType(NavigationBar), findsOneWidget, reason: '839 应仍是底栏');
    expect(find.byKey(const Key('side-nav-今天')), findsNothing);

    setWindowSize(tester, const Size(840, 900));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing, reason: '840 应切到侧栏');
    expect(find.byKey(const Key('side-nav-今天')), findsOneWidget);
  });

  testWidgets('宽屏重复点击当前 tab 回到分支初始位置', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // 进入设置：桌面宽屏点侧栏「设置」弹设置弹窗（不走 /settings tab）。
    await tester.tap(find.byKey(const Key('side-nav-设置')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(find.text('静音停止时长'), findsOneWidget);

    // 关闭弹窗回到分支根；重按「设置」再弹一次（核心契约：不抛错、
    // 弹窗可反复打开）。
    await tester.tap(find.byKey(const Key('settings-dialog-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('side-nav-设置')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('待确认清零后侧栏角标消失', (tester) async {
    final backend = await onboardedBackend();
    // 种子里有一段 pending（40 天前）→ 角标显示 1。
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);
    expect(find.text('1'), findsWidgets);

    // 清掉全部片段（包括 pending）→ 徽标消失。
    for (final r in await backend.recordings.all()) {
      await backend.recordings.delete(r.id);
    }
    await tester.pumpAndSettle();
    expect(find.text('1'), findsNothing);
  });

  testWidgets('底部导航切换 Tab', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('静音停止时长'), findsOneWidget);

    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    // 空查询态显示建议行（旧版提示文案已由建议 chips 取代）。
    expect(find.text('试一试：'), findsOneWidget);
  });

  testWidgets('侧栏角标：有待确认片段时「归置」行显示琥珀数字角标', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // demo 种子数据含 1 段待确认（40 天前）→「归置」行角标显示 1。
    final sortRow = find.byKey(const Key('side-nav-归置'));
    expect(sortRow, findsOneWidget);
    expect(find.descendant(of: sortRow, matching: find.text('1')), findsOneWidget);
    // 今天已有总结（种子数据）→「总结」行不显示已确认角标。
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('底栏徽标：窄屏同样显示待确认数字徽标', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 900));
    await pumpApp(tester, backend);

    expect(find.descendant(of: find.byType(Badge), matching: find.text('1')), findsOneWidget);
    expect(find.byType(Badge), findsOneWidget);
  });

  testWidgets('角标：当天没有总结时「总结」行显示已确认段数角标', (tester) async {
    final backend = await onboardedBackend();
    // 清掉种子总结 →「总结」行显示已确认段数（demo 有 1 段已确认）。
    backend.summaries.debugClear();
    setWindowSize(tester, const Size(1200, 800));
    await pumpApp(tester, backend);

    // 待确认 1 + 已确认 1（当天无总结）→「归置」「总结」两行都有角标 1。
    expect(
      find.descendant(of: find.byKey(const Key('side-nav-总结')), matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const Key('side-nav-归置')), matching: find.text('1')),
      findsOneWidget,
    );
  });
}
