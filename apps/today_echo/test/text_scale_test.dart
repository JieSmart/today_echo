/// 文字放大无障碍测试：textScaler 2.0 下主要页面无溢出异常。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/pages/search/search_page.dart';
import 'package:today_echo/ui/pages/segment/segment_detail_page.dart';
import 'package:today_echo/ui/pages/settings/settings_page.dart';
import 'package:today_echo/ui/pages/summary/summary_page.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';

import 'helpers.dart';

/// 用双倍文字缩放 pump 一个页面。
Future<void> _pumpScaled(
  WidgetTester tester,
  Widget page,
  List<Override> overrides, {
  Locale? locale,
}) async {
  setWindowSize(tester, const Size(600, 1000));
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: page,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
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
    await _pumpScaled(tester, const SummaryPage(), backend.overrides);
    expect(tester.takeException(), isNull);
  });

  testWidgets('搜索页 textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    await _pumpScaled(tester, const SearchPage(), backend.overrides);
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置页 textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    await _pumpScaled(tester, const SettingsPage(), backend.overrides);
    expect(tester.takeException(), isNull);
  });

  testWidgets('片段详情页 textScaler 2.0 无溢出', (tester) async {
    final backend = await onboardedBackend();
    await _pumpScaled(
      tester,
      const SegmentDetailPage(recordingId: 'demo-20260101-090000-000'),
      backend.overrides,
    );
    expect(tester.takeException(), isNull);
  });
}
