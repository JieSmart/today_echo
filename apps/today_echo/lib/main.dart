/// 真实入口：初始化 → 装配 → ProviderScope → TodayEchoApp。
///
/// 演示入口（内存假实现）在 main_demo.dart。
/// windowing 特性开启（main SDK 构建）时注入 EchoWindowingRoot 构造器：
/// 此文件不被任何测试编译，是 hud_window_root（仅 main SDK 类名）唯一
/// 的静态 import 点。
library;

import 'run_app.dart';
import 'ui/hud_window_root.dart';

Future<void> main() async {
  await runTodayEchoApp(
    windowingRootBuilder: (child) => EchoWindowingRoot(child: child),
    activateMainWindow: activateMainWindow,
  );
}
