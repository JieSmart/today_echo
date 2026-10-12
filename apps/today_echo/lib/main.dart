/// 演示入口：用 lib/ui/demo 的内存假实现 override 全部契约 provider，
/// 可直接 `flutter run -d macos` / `-d android` 看到完整界面。
/// 装配层会替换本文件为真实依赖注入。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ui/app.dart';
import 'ui/demo/demo.dart';

void main() {
  final backend = DemoBackend();
  runApp(ProviderScope(overrides: backend.overrides, child: const TodayEchoApp()));
}
