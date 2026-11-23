/// 桌面设置弹窗测试：左右双栏结构、initialSection 直达、窄宽降级、
/// 「本机语音模型」入口先关弹窗再 push /models。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/pages/settings/settings_dialog.dart';
import 'package:today_echo/ui/pages/settings/settings_sections.dart';

import 'helpers.dart';

void main() {
  /// pump 弹窗面板本体（不套 Dialog——结构断言只关心双栏与内容）。
  Future<void> pumpPanel(
    WidgetTester tester, {
    required Size size,
    SettingsGroupId? initialSection,
  }) async {
    final backend = await onboardedBackend();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: MaterialApp(
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: SettingsDialogPanel(initialSection: initialSection),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('1536 宽（新桌面默认）：左列导航 + 右栏内容，默认第一组「录音」', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050));

    expect(find.byKey(const Key('settings-nav-recording')), findsOneWidget);
    expect(find.byKey(const Key('settings-nav-llm')), findsOneWidget);
    expect(find.byKey(const Key('settings-nav-privacy')), findsOneWidget);
    // 右栏渲染录音组内容。
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(find.text('静音停止时长'), findsOneWidget);
    // 左列不渲染右栏分组的内容（只渲染选中组）。
    expect(find.text('飞书应用 ID'), findsNothing);
  });

  testWidgets('initialSection 直达大模型接口：右栏是供应商管理（指派 + 添加按钮）', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050), initialSection: SettingsGroupId.llm);

    expect(find.text('总结模型'), findsOneWidget);
    expect(find.text('判定模型'), findsOneWidget);
    expect(find.byKey(const Key('llm-add-provider')), findsOneWidget);
    // demo 种子供应商在列表中。
    expect(find.byKey(const Key('llm-provider-demo')), findsOneWidget);
    // 不是默认组的内容。
    expect(find.text('静音停止时长'), findsNothing);
  });

  testWidgets('切换分组：点左列「存储」右栏换内容', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050));

    await tester.tap(find.byKey(const Key('settings-nav-storage')));
    await tester.pumpAndSettle();
    expect(find.text('原始音频保留天数'), findsOneWidget);
    expect(find.text('静音停止时长'), findsNothing);
  });

  testWidgets('700 窄宽（旧默认高度级）：弹窗内容按约束收缩不溢出', (tester) async {
    // 700 宽 < 840 断点：弹窗仍可用（Dialog insetPadding 收缩宽度），
    // 结构不变、无 RenderFlex 溢出。
    await pumpPanel(tester, size: const Size(700, 640));

    expect(find.byKey(const Key('settings-nav-recording')), findsOneWidget);
    expect(find.byKey(const Key('settings-dialog-content')), findsOneWidget);
    expect(find.text('静音停止时长'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('隐私分组在弹窗右栏完整渲染（流向图不裁切）', (tester) async {
    await pumpPanel(tester, size: const Size(1536, 1050), initialSection: SettingsGroupId.privacy);

    expect(find.byKey(const Key('privacy-flow')), findsOneWidget);
    expect(find.text('麦克风'), findsOneWidget);
    expect(find.text('你配置的大模型'), findsOneWidget);
  });

  testWidgets('「本机语音模型」入口：先关弹窗再 push /models', (tester) async {
    final backend = await onboardedBackend();
    tester.view.physicalSize = const Size(1536, 1050);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('主页')),
        ),
        GoRoute(
          path: '/models',
          builder: (context, state) => const Scaffold(body: Text('模型页')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        child: MaterialApp.router(
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 弹出设置弹窗（直达大模型接口）。
    // ignore: unawaited_futures
    showDialog<void>(
      context: tester.element(find.text('主页')),
      builder: (dialogContext) =>
          const Dialog(child: SettingsDialogPanel(initialSection: SettingsGroupId.llm)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('llm-open-models')), findsOneWidget);

    // 点击「本机语音模型」：弹窗关闭 + 路由到 /models。
    await tester.tap(find.byKey(const Key('llm-open-models')));
    await tester.pumpAndSettle();
    expect(find.text('模型页'), findsOneWidget);
    expect(find.byKey(const Key('llm-open-models')), findsNothing);
  });
}
