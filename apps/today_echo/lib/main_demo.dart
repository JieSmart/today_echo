/// 演示入口：用 lib/ui/demo 的内存假实现 override 全部契约 provider，
/// 可直接 `flutter run -t lib/main_demo.dart -d macos` 查看完整界面。
/// 演示强制中文（浏览器/系统为英文环境时也显示中文）。
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ui/app.dart';
import 'ui/demo/demo.dart';
import 'ui/widgets/format.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // intl 日期符号数据显式初始化（与 run_app.dart 同口径，见 format.dart）。
  await initDateFormats();
  final backend = DemoBackend();
  runApp(
    ProviderScope(
      overrides: backend.overrides,
      child: const TodayEchoApp(locale: Locale('zh')),
    ),
  );
}
