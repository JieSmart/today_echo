/// 搜索页测试：防抖、结果高亮与跳转定位、空结果。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/search/search_page.dart';

import 'helpers.dart';

Future<void> _pumpWithRouter(WidgetTester tester, DemoBackend backend) async {
  // 用完整 App（含 go_router）验证点击结果跳转。
  setWindowSize(tester, const Size(900, 1000));
  await pumpApp(tester, backend);
  // 进入搜索 Tab。
  await tester.tap(find.text('搜索'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('输入未满 300ms 时不触发检索，防抖后出现结果', (tester) async {
    final backend = await onboardedBackend();
    await _pumpWithRouter(tester, backend);

    await tester.enterText(find.byKey(const Key('search-field')), '转写');
    // 防抖期内（< 300ms）仍是提示文案。
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('请输入至少 1 个字符'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('转写'), findsWidgets);
  });

  testWidgets('无命中时显示空态', (tester) async {
    final backend = await onboardedBackend();
    await _pumpWithRouter(tester, backend);

    await tester.enterText(find.byKey(const Key('search-field')), '不存在的词组');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('没有找到相关内容'), findsOneWidget);
  });

  testWidgets('点击结果进入片段详情并定位到句子', (tester) async {
    final backend = await onboardedBackend();
    await _pumpWithRouter(tester, backend);

    await tester.enterText(find.byKey(const Key('search-field')), '术语表');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // 点击结果行：RichText 不可直接命中，用其下方的时间戳行定位父级 InkWell。
    await tester.tap(find.text('10:30').first);
    await tester.pumpAndSettle();

    // 已进入片段详情。
    expect(find.text('片段详情'), findsOneWidget);
    expect(find.text('记得把术语表里的 sherpa-onnx 修正一下。'), findsOneWidget);
  });

  testWidgets('textScaler 2.0 不溢出', (tester) async {
    final backend = await onboardedBackend();
    setWindowSize(tester, const Size(800, 1200));
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SearchPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
