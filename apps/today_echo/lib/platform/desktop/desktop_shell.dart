/// macOS 桌面集成：菜单栏托盘图标与「关闭窗口即隐藏」。
///
/// 依赖 tray_manager 0.8 的桥接 API（legacy.dart：Menu/MenuItem/TrayListener）。
/// 菜单结构与图标映射是纯函数（trayMenuSpecs / trayIconAsset），可独立测试；
/// TrayController 只负责把纯结构落到 tray_manager 的副作用上。
library;

// tray_manager 0.8 的主入口只导出底层 nativeapi；带回调的桥接 API 从
// legacy.dart 导入（官方文档标注的过渡入口，类已标 deprecated）。
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:tray_manager/legacy.dart';
import 'package:window_manager/window_manager.dart';

/// 托盘菜单项动作的 key。
abstract final class TrayActionKeys {
  static const openMainWindow = 'open_main_window';
  static const toggleListening = 'toggle_listening';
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

/// 纯函数：按当前监听状态构建托盘菜单结构。
///
/// [phase] 为停止时（未开始监听）显示「开始监听」，监听/录音/暂停时显示「暂停监听」。
List<TrayMenuSpec> trayMenuSpecs({
  required RecorderPhase phase,
  required String openLabel,
  required String startLabel,
  required String pauseLabel,
  required String summarizeLabel,
  required String quitLabel,
}) {
  final listening = phase != RecorderPhase.stopped;
  return [
    TrayMenuSpec(TrayActionKeys.openMainWindow, openLabel),
    const TrayMenuSpec.separator(),
    TrayMenuSpec(TrayActionKeys.toggleListening, listening ? pauseLabel : startLabel),
    TrayMenuSpec(TrayActionKeys.summarizeToday, summarizeLabel),
    const TrayMenuSpec.separator(),
    TrayMenuSpec(TrayActionKeys.quit, quitLabel),
  ];
}

/// 中文菜单文案（产品以中文为主；托盘无 BuildContext，不走 ARB）。
const trayMenuLabelsZh = (
  open: '打开主窗口',
  start: '开始监听',
  pause: '暂停监听',
  summarize: '立即生成今日总结',
  quit: '退出',
);

/// 菜单栏托盘控制器：图标随录音状态切换、菜单动作回调到装配层。
final class TrayController with TrayListener {
  TrayController({
    required RecorderController recorder,
    required this.onOpenMainWindow,
    required this.onToggleListening,
    required this.onSummarizeToday,
    required this.onQuit,
    this.labels = trayMenuLabelsZh,
  }) {
    _subscription = recorder.status.listen((status) => update(status.phase));
  }

  final Future<void> Function() onOpenMainWindow;
  final Future<void> Function() onToggleListening;
  final Future<void> Function() onSummarizeToday;
  final Future<void> Function() onQuit;
  final ({String open, String start, String pause, String summarize, String quit}) labels;

  StreamSubscription<RecorderStatus>? _subscription;
  RecorderPhase _phase = RecorderPhase.stopped;

  /// 当前菜单栏图标对应的相位。
  RecorderPhase get phase => _phase;

  /// 初始化托盘（图标 + 菜单）。
  Future<void> init() async {
    trayManager.addListener(this);
    await trayManager.setIcon(trayIconAsset(_phase), isTemplate: true);
    await trayManager.setToolTip('今日回响');
    await trayManager.setContextMenu(_buildMenu());
  }

  /// 相位变化时更新图标与菜单。
  Future<void> update(RecorderPhase phase) async {
    if (phase == _phase) {
      return;
    }
    _phase = phase;
    await trayManager.setIcon(trayIconAsset(phase), isTemplate: true);
    await trayManager.setContextMenu(_buildMenu());
  }

  Menu _buildMenu() => Menu(
    items: [
      for (final spec in trayMenuSpecs(
        phase: _phase,
        openLabel: labels.open,
        startLabel: labels.start,
        pauseLabel: labels.pause,
        summarizeLabel: labels.summarize,
        quitLabel: labels.quit,
      ))
        spec.isSeparator ? MenuItem.separator() : MenuItem(key: spec.key, label: spec.label),
    ],
  );

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case TrayActionKeys.openMainWindow:
        onOpenMainWindow();
      case TrayActionKeys.toggleListening:
        onToggleListening();
      case TrayActionKeys.summarizeToday:
        onSummarizeToday();
      case TrayActionKeys.quit:
        onQuit();
    }
  }

  /// 释放托盘资源。
  Future<void> dispose() async {
    await _subscription?.cancel();
    trayManager.removeListener(this);
    await trayManager.destroy();
  }
}

/// 主窗口的「关闭即隐藏」：拦截关闭事件，隐藏到托盘而不是退出。
final class HideOnCloseWindowKeeper with WindowListener {
  HideOnCloseWindowKeeper({this.onMinimized});

  /// 窗口被隐藏时的回调（可发通知说明仍在监听）。
  final void Function()? onMinimized;

  /// 初始化 window_manager 并注册拦截。
  Future<void> init() async {
    await windowManager.ensureInitialized();
    windowManager.addListener(this);
    await windowManager.setPreventClose(true);
  }

  @override
  void onWindowClose() async {
    await windowManager.hide();
    onMinimized?.call();
  }
}
