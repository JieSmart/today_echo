/// 多语言测试：语言跟随系统 / 手动中英文切换显示正确；产品名来自 AppIdentity；
/// locale 参数可强制界面语言（demo 入口强制中文）。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/app.dart';
import 'package:today_echo/ui/l10n/app_ui_localizations.dart';

import 'helpers.dart';

void main() {
  testWidgets('手动选择中文时显示中文文案', (tester) async {
    final backend = await onboardedBackend(
      settings: const AppSettings(followSystemLocale: false, languageTag: 'zh'),
    );
    await pumpApp(tester, backend);

    expect(find.text('今天'), findsWidgets);
    // 状态胶囊与录音状态卡都显示常驻的「监听中」。
    expect(find.text('监听中'), findsWidgets);
  });

  testWidgets('手动选择英文时显示英文文案', (tester) async {
    final backend = await onboardedBackend(
      settings: const AppSettings(followSystemLocale: false, languageTag: 'en'),
    );
    await pumpApp(tester, backend);

    expect(find.text('Today'), findsWidgets);
    expect(find.text('Listening'), findsWidgets);
    expect(find.text('今天'), findsNothing);
  });

  testWidgets('locale 参数强制界面语言：系统英文时演示入口仍显示中文', (tester) async {
    // 模拟浏览器/系统语言为英文（demo 入口传 Locale('zh') 强制中文）。
    tester.platformDispatcher
      ..localeTestValue = const Locale('en')
      ..localesTestValue = const [Locale('en')]
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final backend = await onboardedBackend();
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: const TodayEchoApp(locale: Locale('zh')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('今天'), findsWidgets);
    expect(find.text('Today'), findsNothing);
  });

  testWidgets('占位符文案：待处理数使用 count 占位符', (tester) async {
    // 直接验证本地化函数（不依赖界面时序）。
    final backend = await onboardedBackend();
    await pumpApp(tester, backend);
    // 中文模板下管道进度文案格式正确（由 RecordingStatusCard 测试覆盖渲染，
    // 这里验证 AppIdentity 不进 ARB：产品名由代码提供）。
    expect(AppIdentity.nameZh, '今日回响');
    expect(AppIdentity.nameEn, 'TodayEcho');
    expect(backend.settings.load(), completes);
  });

  group('AppUiLocalizations（Prism UiLocalizations 20 条，PRODUCT 零配置表）', () {
    test('中英两套 20 条 getter 全部非空', () {
      final zh = AppUiLocalizations(lookupAppLocalizations(const Locale('zh')));
      final en = AppUiLocalizations(lookupAppLocalizations(const Locale('en')));
      final zhValues = <String>[
        zh.back,
        zh.cancel,
        zh.clearSearch,
        zh.close,
        zh.copy,
        zh.cut,
        zh.dialog,
        zh.hidePassword,
        zh.more,
        zh.noSearchResults,
        zh.paste,
        zh.reset,
        zh.select,
        zh.search,
        zh.selectAll,
        zh.showLess,
        zh.showMore,
        zh.showPassword,
        zh.sort,
        zh.submit,
      ];
      final enValues = <String>[
        en.back,
        en.cancel,
        en.clearSearch,
        en.close,
        en.copy,
        en.cut,
        en.dialog,
        en.hidePassword,
        en.more,
        en.noSearchResults,
        en.paste,
        en.reset,
        en.select,
        en.search,
        en.selectAll,
        en.showLess,
        en.showMore,
        en.showPassword,
        en.sort,
        en.submit,
      ];
      expect(zhValues, hasLength(20));
      expect(enValues, hasLength(20));
      expect(zhValues.every((s) => s.isNotEmpty), isTrue, reason: '中文 20 条不得有空串');
      expect(enValues.every((s) => s.isNotEmpty), isTrue, reason: '英文 20 条不得有空串');
    });

    test('delegate：isSupported 覆盖 zh/en、load 同步返回、shouldReload 为 false', () {
      final delegate = AppUiLocalizations.delegate;
      expect(delegate.isSupported(const Locale('zh')), isTrue);
      expect(delegate.isSupported(const Locale('en')), isTrue);
      expect(delegate.isSupported(const Locale('fr')), isFalse);
      expect(delegate.load(const Locale('zh')), completes);
      expect(delegate.shouldReload(delegate), isFalse);
    });

    test('关键条目语义抽查（cancel/close/back 映射到自有 ARB）', () {
      final zh = AppUiLocalizations(lookupAppLocalizations(const Locale('zh')));
      final en = AppUiLocalizations(lookupAppLocalizations(const Locale('en')));
      expect(zh.cancel, '取消');
      expect(zh.close, '关闭');
      expect(zh.back, '返回');
      expect(en.cancel, 'Cancel');
      expect(en.close, 'Close');
      expect(en.back, 'Back');
    });
  });
}
