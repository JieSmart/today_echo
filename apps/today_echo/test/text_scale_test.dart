/// 文字放大无障碍测试：textScaler 2.0 下主要页面无溢出异常。
library;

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
Future<void> _pumpScaled(WidgetTester tester, Widget page, List<Override> overrides) async {
  setWindowSize(tester, const Size(600, 1000));
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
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
