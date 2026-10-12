/// 演示入口：用 lib/ui/demo 的内存假实现 override 全部契约 provider，
/// 可直接 `flutter run -t lib/main_demo.dart -d macos` 查看完整界面。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ui/app.dart';
import 'ui/demo/demo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final backend = DemoBackend();
  runApp(ProviderScope(overrides: backend.overrides, child: const TodayEchoApp()));
}
