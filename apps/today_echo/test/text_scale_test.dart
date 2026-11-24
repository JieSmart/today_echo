/// 文字放大无障碍测试：textScaler 2.0 下主要页面无溢出异常。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/pages/search/search_page.dart';
import 'package:today_echo/ui/pages/segment/segment_detail_page.dart';
import 'package:today_echo/ui/pages/settings/settings_dialog.dart';
import 'package:today_echo/ui/pages/settings/settings_page.dart';
import 'package:today_echo/ui/pages/summary/summary_page.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';

import 'helpers.dart';

/// 用双倍文字缩放 pump 一个页面（环 13：一律 pumpPage，PrismApp 壳；
/// textScale 走 platformDispatcher——外层 MediaQuery textScaler 是假绿）。
Future<void> _pumpScaled(
  WidgetTester tester,
  Widget page,
  List<Override> overrides, {
  Locale? locale,
}) async {
  setWindowSize(tester, const Size(600, 1000));
  tester.platformDispatcher.textScaleFactorTestValue = 2.0;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpPage(tester, page, overrides, locale: locale ?? const Locale('zh'));
}

void main() {
  testWidgets('今日页 textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    await _pumpScaled(tester, const TodayPage(), backend.overrides);
    final ex = tester.takeException();
    expect(ex, isNull);
  });

  testWidgets('今日页（录制中）textScaler 2.0 无溢出：状态卡含「结束本段」', (tester) async {
    final backend = await onboardedBackend();
    // 进录制态再 pump：状态卡出计时与「结束本段」，时间轴置顶 LiveClip。
    // locale 用 zh（产品主语言）：en 下 _LiveClip 的 LiveBadge 会在测试
    // Ahem 字体（每字符 1em 全宽）假性溢出——那是 today_page 的存量问题，
    // 与状态卡无关，真实字体下不溢出，留主分支处理。
    backend.recorder.debugSetStatus(
      RecorderStatus(
        phase: RecorderPhase.recording,
        currentRecordingId: 'live-scale',
        segmentStartedAt: DateTime.now(),
      ),
    );
    await _pumpScaled(tester, const TodayPage(), backend.overrides, locale: const Locale('zh'));
    expect(find.byKey(const Key('card-finish-segment')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 收尾：回到 stopped 取消演示电平/转写定时器，避免悬挂。
    backend.recorder.debugSetStatus(RecorderStatus.stopped);
    await tester.pumpAndSettle();
  });

  testWidgets('总结页 textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 1000));
    // 总结页已迁 Prism：textScale 走 platformDispatcher（helpers.dart 口径，
    // 外层 MediaQuery textScaler 是假绿）；PrismApp 钳制 0.85/1.6。
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(tester, const SummaryPage(), backend.overrides);
    expect(tester.takeException(), isNull);
  });

  testWidgets('搜索页 textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(600, 1000));
    // 搜索页已迁 Prism（环 8）：SearchField 需要 PrismApp + UiLocalizations，
    // textScale 走 platformDispatcher（helpers.dart 口径，外层 MediaQuery
    // textScaler 是假绿）；PrismApp 钳制 0.85/1.6。
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(tester, const SearchPage(), backend.overrides);
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置页 textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    // 设置页已迁 Prism（环 9）：SecretTextFormField 需要 PrismApp +
    // UiLocalizations，textScale 走 platformDispatcher（helpers.dart 口径，
    // 外层 MediaQuery textScaler 是假绿）；PrismApp 钳制 0.85/1.6。
    setWindowSize(tester, const Size(600, 1000));
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(tester, const SettingsPage(), backend.overrides);
    expect(tester.takeException(), isNull);
  });

  testWidgets('片段详情页 textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    // 详情页已迁 Prism（环 11）：PrismScaffold 需要 PrismApp 壳 + ViewScope
    //（helpers.pumpPage 口径），textScale 走 platformDispatcher（外层
    // MediaQuery textScaler 是假绿）；PrismApp 钳制 0.85/1.6。
    setWindowSize(tester, const Size(600, 1000));
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(
      tester,
      const SegmentDetailPage(recordingId: 'demo-20260101-090000-000'),
      backend.overrides,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面设置弹窗（960×640 双栏）textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(1536, 1050));
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(tester, const Center(child: Text('主页')), backend.overrides);
    // 环 10 弹窗 = showFloatingDialog；PrismApp 钳制后实际 1.6 倍。
    // ignore: unawaited_futures
    showSettingsDialog(tester.element(find.text('主页')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(tester.takeException(), isNull, reason: '弹窗 textScaler 2.0 不得溢出');
  });
}
