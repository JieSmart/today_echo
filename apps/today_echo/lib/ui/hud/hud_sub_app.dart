/// HUD 独立小窗的子 engine 根（desktop_multi_window）。
///
/// 每个子窗是同进程独立 Flutter engine，重跑 main.dart 时按窗口参数
/// 分流到这里：没有主 app 的装配（无数据库、无录音引擎），ProviderScope
/// overrides 用 [HudWindowBridge] 的契约实现替换 recorderControllerProvider
/// ——LiveHud / LiveWaveform 只依赖契约 provider，零改动复用。
///
/// 环 12：`MaterialApp` → `prism.PrismApp`（子 engine 独立装配全套，TECH
/// §3.9）。视觉永远暗色（DESIGN §4.2.1 浮窗风格）：theme/darkTheme 同用
/// `EchoPrismTheme.dark()` + `themeMode: dark`；HUD 玻璃质感固定
/// `LiquidGlassQuality.standard`（不跟设置档位——HUD 是独立 engine，读不
/// 到主窗 glassModeProvider，且超清档对 300px 小窗无收益）；透明窗采不到
/// 桌面壁纸（M3），玻璃 tint 之下无真模糊，壁纸经半透明 tint 透出，可读
/// 性以玻璃 tint 为准（DESIGN §5.2）。主题变体流随拍板 3 退役——bridge
/// 通道与协议保留（不动窗口机制），HUD 端固定暗色 Prism、不再消费变体流。
///
/// 透明窗口机制一律不动（AGENTS.md 红线）：一次创建 + show/hide 复用、
/// startDrag → performDrag 拖动手势链、`FlutterViewController.backgroundColor`
/// 三处清黑、`isMovableByWindowBackground` 不开——全在原生侧与 keeper，
/// 这里只换 UI 树。home 不包任何会画底的壳（PrismApp 是 WidgetsApp 底座，
/// 无 Material/Scaffold 背景），LiveHud 自带玻璃 pane（铺满窗口、无外边距），
/// 窗外即透明。
library;

import 'dart:async';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import '../../l10n/app_localizations.dart';
import '../l10n/app_ui_localizations.dart';
import '../providers/providers.dart';
import '../theme/theme.dart';
import 'hud_window_bridge.dart';
import 'live_hud.dart';

/// HUD 子窗入口：建桥 → 契约 overrides → 跑 UI。
Future<void> runHudSubApp(WindowController controller) async {
  final bridge = HudWindowBridge(controller);
  await bridge.start();
  // HUD engine 的日志经主窗写 app.log；HUD 自己不落文件。
  EchoLog.configureForwarder((record) => unawaited(bridge.forwardLog(record)));
  EchoLog.info(EchoTag.hud, 'HUD engine 启动（参数=${controller.arguments}）');
  runApp(
    ProviderScope(
      overrides: [
        // 状态/电平/转写 provider 都从 recorderControllerProvider 派生
        // （providers.dart 里 watch 它），覆盖这一个即全部就位。
        recorderControllerProvider.overrideWithValue(bridge.remoteController),
      ],
      child: HudPrismApp(bridge: bridge),
    ),
  );
}

/// HUD 窗内容壳：PrismApp（永远暗色、固定 standard 玻璃）+ LiveHud。
///
/// delegates 全套：AppLocalizations + AppUiLocalizations +
/// GlobalWidgetsLocalizations（环 13 清零：Material 已全删，不注册
/// Material 本地化委托——TECH §3.9 核对结论：prism_ui 6c47901 控件
/// 不消费 Material 本地化，源码 grep 无引用）。
final class HudPrismApp extends StatelessWidget {
  const HudPrismApp({super.key, required this.bridge});

  final HudWindowBridge bridge;

  @override
  Widget build(BuildContext context) {
    return prism.PrismApp(
      debugShowCheckedModeBanner: false,
      theme: EchoPrismTheme.dark(),
      darkTheme: EchoPrismTheme.dark(),
      themeMode: prism.ThemeMode.dark,
      // HUD 玻璃质感：独立 engine 固定 standard，不跟主窗设置档位
      // （HUD 读不到 glassModeProvider；超清对 300px 小窗无收益）。
      liquidGlass: prism.LiquidGlassQuality.standard,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        AppUiLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      // 与主 app 同构（app.dart builder）：PrismApp 的 WidgetsApp.textStyle
      // 是诊断 fallback（红字黄双下划线）；HUD 计时等手写样式裸放，
      // 用暗色主题 body 样式（onSurface 色 + decoration: none）覆盖为
      // 正常默认（HUD 永远暗色，取当前 Theme 即暗色档）。
      builder: (context, child) =>
          DefaultTextStyle(style: prism.AppTextStyle.body.of(context), child: child!),
      // 透明窗红线：PrismApp 的 home 走内置 pageRouteBuilder =
      // CardPageRoute，其 settledFill 把整窗铺满一层不透明的
      // SurfaceLevel.page 暗色表面（2026-11-25 真机像素实证：整窗
      // RGB(17,19,26) alpha 255——这就是「矩形背景」的根因，与玻璃/原生
      // 配方无关）。HUD 改走 onGenerateRoute + prism.HomeRoute（该路由的
      // settledFillOf = Colors.transparent，正是为透明宿主准备的同款），
      // home 置空以满足 WidgetsApp 的路由断言。
      home: null,
      onGenerateRoute: (settings) => prism.HomeRoute(
        settings: settings,
        builder: (_) => LiveHud(
          onRestoreMain: () => unawaited(bridge.restoreMainCommand()),
          onStartDrag: () => unawaited(bridge.startDrag()),
          onPinnedChanged: (pinned) => unawaited(bridge.setAlwaysOnTop(pinned)),
        ),
      ),
    );
  }
}
