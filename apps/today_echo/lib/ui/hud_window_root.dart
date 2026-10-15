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
  WindowEntry? _hudEntry;
  StreamSubscription<RecorderStatus>? _statusSubscription;
  RecorderPhase? _lastPhase;

  /// 当前主窗控制器的全局引用：托盘「打开主窗口」与 HUD 恢复按钮共用
  /// （windowing 无 windowManager.show，激活 = activate）。
  static WindowController? activeMainWindow;

  @override
  void initState() {
    super.initState();
    _mainWindow = WindowController(
      size: _mainWindowSize,
      constraints: _mainWindowConstraints,
      title: '今日回响',
      delegate: EchoMainWindowDelegate(),
    );
    activeMainWindow = _mainWindow;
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
    final entry = WindowEntry(controller: hud, builder: (_) => const HudWindowContent());
    _hudEntry = entry;
    WindowRegistry.maybeOf(context)?.register(entry);
    setState(() => _hudWindow = hud);
  }

  void _hideHud() {
    final hud = _hudWindow;
    if (hud == null) {
      return;
    }
    final entry = _hudEntry;
    _hudEntry = null;
    if (entry != null) {
      WindowRegistry.maybeOf(context)?.unregister(entry);
    }
    setState(() => _hudWindow = null);
    hud.destroy();
  }

  @override
  void dispose() {
    _statusSubscription?.cancel();
    _hudWindow?.destroy();
    activeMainWindow = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 多窗口的正确挂法（同官方 multiple_windows 示例）：WindowManager +
    // WindowRegistry + ViewCollection——Stack 混多 View 的 RenderObject 会
    // 断言「找不到渲染树根」（每窗是独立渲染树）。
    // 主窗走 initialWindows；HUD 动态 register/unregister（见 _showHud/_hideHud）。
    return WindowManager(
      initialWindows: [WindowEntry(controller: _mainWindow!, builder: (_) => widget.child)],
    );
  }
}

/// 激活（并恢复最小化的）主窗：托盘与 HUD 的「打开主窗口」共用。
/// 公开给 main.dart 注入 bootstrap（windowing 模式下替代 windowManager.show）。
Future<void> activateMainWindow() async {
  final window = _EchoWindowingRootState.activeMainWindow;
  if (window != null) {
    window
      ..setMinimized(false)
      ..activate();
  }
}

/// 主窗生命周期代理：拦截「点关闭」——不销毁窗口（录音、托盘还在），
/// 改为最小化（windowing API 无 hide-to-tray，最小化到 Dock 是 v1 等价，
/// 已知取舍，见 docs/CONTRIBUTING.md「多窗口备注」）。
final class EchoMainWindowDelegate extends WindowControllerDelegate {
  EchoMainWindowDelegate({this.onCloseRequested});

  final void Function()? onCloseRequested;

  @override
  void onWindowCloseRequested(WindowController controller) {
    onCloseRequested?.call();
    controller.setMinimized(true);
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
        body: LiveHud(onRestoreMain: activateMainWindow),
      ),
    );
  }
}
