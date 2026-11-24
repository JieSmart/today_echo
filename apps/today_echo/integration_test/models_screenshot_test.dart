/// 「本机语音模型」页在 macOS 上的真实渲染截图（演示数据），用于视觉验收。
///
/// 运行：`flutter test integration_test/models_screenshot_test.dart -d macos`
/// 截图写到环境变量 `ECHO_SHOT_DIR`（默认系统临时目录）下。
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/l10n/app_localizations.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/l10n/app_ui_localizations.dart';
import 'package:today_echo/ui/models/models_page.dart';
import 'package:today_echo/ui/pages/onboarding/onboarding_page.dart';
import 'package:today_echo/ui/theme/theme.dart';

/// 下载停在 58% 处，便于截取「下载中」状态。
final class _FrozenDemo extends DemoModelManager {
  _FrozenDemo({super.ready}) : super(tickDelay: const Duration(milliseconds: 1));

  @override
  Stream<ModelDownloadSnapshot> install(ModelTier tier, {DownloadSource? source}) async* {
    var last = 0.0;
    await for (final s in super.install(tier, source: source)) {
      yield s;
      last = s.fraction;
      if (last >= 0.58) break;
    }
    await Completer<void>().future;
  }
}

final _key = GlobalKey();

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 600));
  final boundary = _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final dir = Platform.environment['ECHO_SHOT_DIR'] ?? Directory.systemTemp.path;
  await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
}

Future<void> _pump(WidgetTester tester, Widget page, DemoModelManager models, Size size) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  final backend = DemoBackend(models: models);
  await tester.pumpWidget(
    ProviderScope(
      // 每张截图用全新的容器，避免上一张的下载状态残留。
      key: UniqueKey(),
      overrides: backend.overrides,
      child: RepaintBoundary(
        key: _key,
        // 环 13 清零：页面已全 Prism，壳用 PrismApp + EchoPrismTheme，
        // 委托全套（AppLocalizations + AppUiLocalizations + GlobalWidgets）。
        child: prism.PrismApp(
          debugShowCheckedModeBanner: false,
          theme: EchoPrismTheme.light(),
          darkTheme: EchoPrismTheme.dark(),
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            AppUiLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: page,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('截图：模型页四种状态 + 引导 + 手机宽度', (tester) async {
    const desktop = Size(1280, 800);
    const phone = Size(390, 844);

    await _pump(tester, const ModelsPage(), _FrozenDemo(), desktop);
    await _shot(tester, 'models-ready');

    await tester.tap(find.byKey(const Key('model-start')));
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, 'models-downloading');

    await _pump(tester, const ModelsPage(), _FrozenDemo(ready: true), desktop);
    await tester.tap(find.byKey(const Key('tier-high')));
    await _shot(tester, 'models-switch-high');

    await _pump(tester, const OnboardingPage(), _FrozenDemo(), desktop);
    await _shot(tester, 'onboarding-privacy');

    await _pump(tester, const ModelsPage(), _FrozenDemo(), phone);
    await _shot(tester, 'models-phone');

    addTearDown(tester.view.reset);
  });
}
