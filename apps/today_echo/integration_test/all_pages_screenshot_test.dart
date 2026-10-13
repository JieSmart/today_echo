/// 桌面 + 手机宽窄两档的全页面截图（演示数据），用于视觉验收。
///
/// 运行：`flutter test integration_test/all_pages_screenshot_test.dart -d macos`
/// 截图写到环境变量 `ECHO_SHOT_DIR`（默认系统临时目录）下。
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/app.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/theme/theme.dart';

final _key = GlobalKey();

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 600));
  final boundary = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final dir = Platform.environment['ECHO_SHOT_DIR'] ?? Directory.systemTemp.path;
  await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
}

Future<void> _pump(WidgetTester tester, Widget home, Size size, {ThemeMode mode = ThemeMode.light}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  final backend = DemoBackend();
  await backend.settings.save(
    (await backend.settings.load()).copyWith(onboardingDone: true),
  );
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: backend.overrides,
      child: RepaintBoundary(
        key: _key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: EchoTheme.light(),
          darkTheme: EchoTheme.dark(),
          themeMode: mode,
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: home,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 演示壳：宽屏手动起 NavigationRail 太繁琐，直接用真实 App + Tab 名字切换。
Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('截图：桌面宽屏（亮色）', (tester) async {
    const desktop = Size(1280, 800);
    await _pump(tester, const TodayEchoApp(), desktop);

    await _shot(tester, 'desktop-today');
    await _openTab(tester, '总结');
    await _shot(tester, 'desktop-summary');
    await _openTab(tester, '搜索');
    await _shot(tester, 'desktop-search');
    await _openTab(tester, '设置');
    await _shot(tester, 'desktop-settings');

    addTearDown(tester.view.reset);
  });

  testWidgets('截图：手机窄屏（亮色）', (tester) async {
    const phone = Size(390, 844);
    await _pump(tester, const TodayEchoApp(), phone);

    await _shot(tester, 'phone-today');
    await _openTab(tester, '总结');
    await _shot(tester, 'phone-summary');
    await _openTab(tester, '设置');
    await _shot(tester, 'phone-settings');

    addTearDown(tester.view.reset);
  });

  testWidgets('截图：暗色桌面', (tester) async {
    const desktop = Size(1280, 800);
    await _pump(tester, const TodayEchoApp(), desktop, mode: ThemeMode.dark);
    await _shot(tester, 'desktop-today-dark');
  });
}
