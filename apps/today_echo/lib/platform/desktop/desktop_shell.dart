/// macOS 桌面集成：菜单栏托盘图标与「关闭窗口即隐藏」。
///
/// 依赖 tray_manager 0.8 的桥接 API（legacy.dart：Menu/MenuItem/TrayListener）
/// 与 vendored nativeapi 的 Application（Dock 图标显隐）。
/// 菜单结构与图标映射是纯函数（trayMenuSpecs / trayIconAsset），可独立测试；
/// TrayController 只负责把纯结构落到 tray_manager 的副作用上。
library;

// tray_manager 0.8 的主入口只导出底层 nativeapi；带回调的桥接 API 从
// legacy.dart 导入（官方文档标注的过渡入口，类已标 deprecated）。
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:nativeapi/nativeapi.dart' as nativeapi;
import 'package:tray_manager/legacy.dart';
import 'package:window_manager/window_manager.dart';

/// 托盘菜单项动作的 key。
abstract final class TrayActionKeys {
  static const openMainWindow = 'open_main_window';

  /// 监听开关项：按相位显示 开始监听 / 继续监听 / 停止监听。
  static const toggleListening = 'toggle_listening';

  /// 停止录音：结束当前片段但继续监听（只结束录制，不停监听）。
  static const stopRecording = 'stop_recording';
  static const summarizeToday = 'summarize_today';
  static const quit = 'quit';
}

/// 托盘图标资源（macOS 使用 template image：文件名以 _template 结尾，
/// 系统自动适配明暗主题）。
String trayIconAsset(RecorderPhase phase) => switch (phase) {
  RecorderPhase.recording => 'assets/tray/recording_template.png',
  RecorderPhase.listening => 'assets/tray/listening_template.png',
  RecorderPhase.paused => 'assets/tray/paused_template.png',
  RecorderPhase.stopped => 'assets/tray/idle_template.png',
};

/// 一条托盘菜单项的纯数据描述（separator 为 null 条目）。
final class TrayMenuSpec {
  const TrayMenuSpec(this.key, this.label);
  const TrayMenuSpec.separator() : key = null, label = null;

  /// 菜单项动作 key；separator 为 null。
  final String? key;

  /// 显示文案；separator 为 null。
  final String? label;

  bool get isSeparator => key == null;
}

/// 托盘菜单文案集（[trayMenuSpecs] 的入参，测试可注入自定义文案）。
typedef TrayMenuLabels = ({
  String open,
  String start,
  String resume,
  String stopListening,
  String stopRecording,
  String summarize,
  String quit,
});

/// 纯函数：按当前监听状态构建托盘菜单结构。
///
/// - 监听项：stopped 显示「开始监听」；paused 显示「继续监听」（暂停态
///   点菜单应恢复，而不是先停一次再点一次）；listening / recording 显示
///   「停止监听」；
/// - 「停止录音」（结束当前片段但继续监听）只在 recording / paused
///   出现——其余相位是空操作，不占菜单位。
List<TrayMenuSpec> trayMenuSpecs({required RecorderPhase phase, required TrayMenuLabels labels}) {
  final listeningItem = switch (phase) {
    RecorderPhase.stopped => TrayMenuSpec(TrayActionKeys.toggleListening, labels.start),
    RecorderPhase.paused => TrayMenuSpec(TrayActionKeys.toggleListening, labels.resume),
    _ => TrayMenuSpec(TrayActionKeys.toggleListening, labels.stopListening),
  };
  return [
    TrayMenuSpec(TrayActionKeys.openMainWindow, labels.open),
    const TrayMenuSpec.separator(),
    listeningItem,
    if (phase == RecorderPhase.recording || phase == RecorderPhase.paused)
      TrayMenuSpec(TrayActionKeys.stopRecording, labels.stopRecording),
    TrayMenuSpec(TrayActionKeys.summarizeToday, labels.summarize),
    const TrayMenuSpec.separator(),
    TrayMenuSpec(TrayActionKeys.quit, labels.quit),
  ];
}

/// 中文菜单文案（产品以中文为主；托盘无 BuildContext，不走 ARB）。
const TrayMenuLabels trayMenuLabelsZh = (
  open: '打开主窗口',
  start: '开始监听',
  resume: '继续监听',
  stopListening: '停止监听',
  stopRecording: '停止录音',
  summarize: '总结今天',
  quit: '退出',
);

/// 菜单栏托盘控制器：图标随录音状态切换、菜单动作回调到装配层。
final class TrayController with TrayListener {
  TrayController({
    required RecorderController recorder,
    required this.onOpenMainWindow,
    required this.onToggleListening,
    required this.onStopRecording,
    required this.onSummarizeToday,
    required this.onQuit,
    this.labels = trayMenuLabelsZh,
  }) : _recorder = recorder {
    // 托盘可能在录音器已经 listening / recording 之后才创建（启动恢复监听
    // 与创建托盘并发）：broadcast 状态流不重放当前值，这里必须先拿录音器
    // 当前相位做基线，否则菜单会一直显示「开始监听」。
    _phase = recorder.current.phase;
    _subscription = recorder.status.listen((status) => update(status.phase));
  }

  final Future<void> Function() onOpenMainWindow;
  final Future<void> Function() onToggleListening;
  final Future<void> Function() onStopRecording;
  final Future<void> Function() onSummarizeToday;
  final Future<void> Function() onQuit;
  final TrayMenuLabels labels;

  final RecorderController _recorder;
  StreamSubscription<RecorderStatus>? _subscription;
  RecorderPhase _phase = RecorderPhase.stopped;

  /// 当前菜单栏图标对应的相位。
  RecorderPhase get phase => _phase;

  /// 初始化托盘（图标 + 菜单 + 点击弹菜单）。
  Future<void> init() async {
    // 构造到 init 之间相位可能已变化（如启动恢复监听刚完成）：初始化前
    // 再对齐一次当前状态，之后仍由 status 流更新。
    _phase = _recorder.current.phase;
    EchoLog.info(EchoTag.window, '初始化菜单栏托盘（相位 ${_phase.name}）');
    trayManager.addListener(this);
    try {
      await trayManager.setIcon(trayIconAsset(_phase), isTemplate: true);
      await trayManager.setToolTip('今日回响');
      await trayManager.setContextMenu(_buildMenu());
      _ensureMenuTrigger();
      EchoLog.info(EchoTag.window, '菜单栏托盘初始化完成');
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.window, '菜单栏托盘初始化失败', error, stackTrace);
      rethrow;
    }
  }

  /// 菜单触发模式：nativeapi 的托盘图标默认 trigger = None——菜单挂上
  /// 也不会弹，必须显式设为点击触发（左键单击弹出，菜单栏图标惯例）。
  /// trigger 是图标层属性，后续 setIcon / setContextMenu 不会重置，设一次即可。
  void _ensureMenuTrigger() {
    trayManager.trayIcon?.setContextMenuTrigger(nativeapi.ContextMenuTrigger.clicked);
  }

  /// 相位变化时更新图标与菜单。
  Future<void> update(RecorderPhase phase) async {
    if (phase == _phase) {
      return;
    }
    EchoLog.debug(EchoTag.window, '托盘相位 ${_phase.name}→${phase.name}');
    _phase = phase;
    try {
      await trayManager.setIcon(trayIconAsset(phase), isTemplate: true);
      await trayManager.setContextMenu(_buildMenu());
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.window, '更新托盘图标/菜单失败', error, stackTrace);
      rethrow;
    }
  }

  Menu _buildMenu() => Menu(
    items: [
      for (final spec in trayMenuSpecs(phase: _phase, labels: labels))
        spec.isSeparator ? MenuItem.separator() : MenuItem(key: spec.key, label: spec.label),
    ],
  );

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    EchoLog.info(EchoTag.window, '托盘菜单动作：${menuItem.key ?? '未知'}');
    switch (menuItem.key) {
      case TrayActionKeys.openMainWindow:
        onOpenMainWindow();
      case TrayActionKeys.toggleListening:
        onToggleListening();
      case TrayActionKeys.stopRecording:
        onStopRecording();
      case TrayActionKeys.summarizeToday:
        onSummarizeToday();
      case TrayActionKeys.quit:
        onQuit();
    }
  }

  /// 释放托盘资源。
  Future<void> dispose() async {
    EchoLog.info(EchoTag.window, '释放菜单栏托盘');
    await _subscription?.cancel();
    trayManager.removeListener(this);
    await trayManager.destroy();
  }
}

/// 打开主窗口：恢复 Dock 图标（关窗驻留时 app 已 accessory 化）再把
/// 窗口调回前台。托盘「打开主窗口」与 HUD「恢复主窗」共用此入口。
Future<void> showMainWindow() async {
  EchoLog.verbose(EchoTag.window, '恢复主窗口与 Dock 图标');
  setDockIconVisible(true);
  try {
    await windowManager.show();
  } catch (error, stackTrace) {
    EchoLog.error(EchoTag.window, '恢复主窗口失败', error, stackTrace);
    rethrow;
  }
}

/// Dock 图标显隐：隐藏 = accessory 化（从 Dock 与 Cmd+Tab 消失，进程
/// 继续运行）；恢复 = regular。window_manager 不暴露该能力，走 vendored
/// nativeapi 的 Application.setDockIconVisible（NSApp.setActivationPolicy）。
bool setDockIconVisible(bool visible) {
  final ok = nativeapi.Application.instance.setDockIconVisible(visible);
  EchoLog.debug(EchoTag.window, 'Dock 图标${visible ? '显示' : '隐藏'}：${ok ? '成功' : '失败'}');
  return ok;
}

/// 主窗口的「关闭即驻留」：拦截关闭事件，隐藏窗口 + 藏起 Dock 图标，
/// 进程继续运行（监听/总结不中断）；恢复走 [showMainWindow]。
final class HideOnCloseWindowKeeper with WindowListener {
  HideOnCloseWindowKeeper({this.onMinimized});

  /// 窗口被隐藏时的回调（可发通知说明仍在监听）。
  final void Function()? onMinimized;

  /// 初始化 window_manager 并注册拦截。
  Future<void> init() async {
    EchoLog.info(EchoTag.window, '初始化主窗口「关闭即驻留」');
    try {
      await windowManager.ensureInitialized();
      windowManager.addListener(this);
      await windowManager.setPreventClose(true);
      EchoLog.info(EchoTag.window, '主窗口关闭拦截已注册');
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.window, '初始化主窗口关闭拦截失败', error, stackTrace);
      rethrow;
    }
  }

  @override
  void onWindowClose() async {
    EchoLog.info(EchoTag.window, '关闭窗口：隐藏并驻留菜单栏');
    try {
      await windowManager.hide();
      setDockIconVisible(false);
      onMinimized?.call();
    } catch (error, stackTrace) {
      EchoLog.error(EchoTag.window, '隐藏主窗口失败', error, stackTrace);
    }
  }
}
