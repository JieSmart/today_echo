/// windowing 模式的窗口树根：主窗 + HUD 独立小窗。
///
/// 官方实验性 windowing API（flutter/flutter#30701，main channel +
/// `flutter config --enable-windowing`）下，主窗与 HUD 都是
/// `WindowController`（regular 独立窗口），`Window` widget 挂进同一棵
/// widget 树共享 Riverpod 状态。
///
/// **本文件只在 main SDK（windowing 特性开启）下可编译**——stable 3.47 的
/// `_window.dart` 类名不同（RegularWindowController）且特性关闭。stable
/// 路径不加载本文件（见 run_app.dart 的 windowing_gate 分流与
/// hud_window_transition.dart 的纯函数拆分）。
///
/// ## 已知限制（用户拍板接受，务必保留备注）
/// - **不能置顶**：windowing API 无 alwaysOnTop，HUD 会被其他应用盖住；
///   也不支持透明 / 精确 setPosition（regular 窗位置由系统摆放）。
/// - **satellite 未实现**：macOS 上 `SatelliteWindowController` 抛
///   UnimplementedError，HUD 用 regular 窗口替代（丢失「跟随主窗」语义）。
/// - **API 实验性**：`_window.dart` 官方声明 patch 版本级破坏变更，升级
///   main SDK 后此文件可能需要适配（类名已从 RegularWindowController →
///   WindowController 改过一次）。
// ignore_for_file: invalid_use_of_internal_member, implementation_imports
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../l10n/app_localizations.dart';
import 'hud/hud_window_transition.dart';
import 'hud/live_hud.dart';
import 'providers/providers.dart';

/// 主窗内容尺寸：对齐旧 MainFlutterWindow 的 1024×700（≥840 双栏断点）。
const _mainWindowSize = Size(1024, 700);

/// 主窗最小内容尺寸（可缩到手机版式；对齐旧 minContentSize）。
const _mainWindowConstraints = BoxConstraints(minWidth: 520, minHeight: 480);

/// HUD 窗口内容尺寸（原主窗收起方案 300×250 的延续）。
const _hudWindowSize = Size(300, 250);

/// windowing 模式根组件：持有主窗与 HUD 两个控制器，订阅录音状态
/// 驱动 HUD 显隐（状态机见 hud_window_transition.dart）。
/// `child` 是原 app 树（ProviderScope 内的 TodayEchoApp）。
///
/// `Window` widget 无 sibling 参数，多窗口用 [Stack] 把各窗口的 Window
/// 都挂上（每个 Window 只往自己的 rootView 渲染，Stack 本身不参与布局）。
final class EchoWindowingRoot extends ConsumerStatefulWidget {
  const EchoWindowingRoot({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<EchoWindowingRoot> createState() => _EchoWindowingRootState();
}

final class _EchoWindowingRootState extends ConsumerState<EchoWindowingRoot> {
  WindowController? _mainWindow;
  WindowController? _hudWindow;
  StreamSubscription<RecorderStatus>? _statusSubscription;
  RecorderPhase? _lastPhase;

  @override
  void initState() {
    super.initState();
    _mainWindow = WindowController(
      size: _mainWindowSize,
      constraints: _mainWindowConstraints,
      title: '今日回响',
    );
    // windowing 主窗也是普通 NSWindow，window_manager 的 hide/show 仍适用
    // （托盘「打开主窗」与关窗隐藏继续走 desktop_shell 的既有路径）。
    _statusSubscription = ref.read(recorderControllerProvider).status.listen((status) {
      final transition = hudWindowTransitionFor(_lastPhase, status.phase);
      _lastPhase = status.phase;
      switch (transition) {
        case HudWindowTransition.show:
          _showHud();
        case HudWindowTransition.hide:
          _hideHud();
        case HudWindowTransition.none:
          break;
      }
    });
  }

  void _showHud() {
    if (_hudWindow != null) {
      return;
    }
    final hud = WindowController(size: _hudWindowSize, title: '今日回响 · 录制');
    hud.activate();
    setState(() => _hudWindow = hud);
  }

  void _hideHud() {
    final hud = _hudWindow;
    if (hud == null) {
      return;
    }
    setState(() => _hudWindow = null);
    hud.destroy();
  }

  @override
  void dispose() {
    _statusSubscription?.cancel();
    _hudWindow?.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hud = _hudWindow;
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        Window(controller: _mainWindow!, child: widget.child),
        if (hud != null) Window(controller: hud, child: const HudWindowContent()),
      ],
    );
  }
}

/// HUD 窗内容：兄弟窗口不继承主窗 context，自带最小 MaterialApp 壳
/// （暗色「灯下誊写」纸面；ProviderScope 在 runWidget 根之上，仍然共享）。
final class HudWindowContent extends ConsumerWidget {
  const HudWindowContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      themeMode: ThemeMode.dark,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: LiveHud(onRestoreMain: () async => windowManager.show()),
      ),
    );
  }
}
