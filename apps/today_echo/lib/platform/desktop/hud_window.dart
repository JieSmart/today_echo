/// HUD 小窗编排：监听期间把主窗口收成屏幕右上的常驻小窗，停止监听时还原。
///
/// 窗口方案取舍（为什么不用 `setAsFrameless()`）：window_manager 0.5.2 的
/// macOS 实现只是给窗口插 `.fullSizeContentView` 并把标题栏视图
/// `isHidden = true`，**没有提供恢复 API**——一旦调用，还原主窗口后窗口
/// 将永远没有标题栏、关闭按钮与缩放手柄，破坏「关闭即隐藏到托盘」
/// （`HideOnCloseWindowKeeper`）的既有交互。因此 v1 保留系统窗框：
/// HUD 模式 = 主窗口缩小到 HUD 内容尺寸 + 停靠屏幕右上（菜单栏下方）
/// + `alwaysOnTop` + 标题置空，HUD 内容在窗内渲染；还原时恢复原 frame
/// 与标题。风险：macOS 的 frameAutosaveName 会在 frame 变化时自动保存，
/// 若应用在 HUD 模式下被强杀，下次启动窗口恢复为 HUD 尺寸（可手动拖回）；
/// 正常退出路径（托盘退出 / 停止监听）都会先还原 frame 再退出。
///
/// 纯逻辑（相位 → 编排动作的判定、HUD 摆放位置计算）与窗口副作用
/// （[WindowShell]）分离：控制器注入 fake 即可单测，风格同 desktopshell.dart。
library;

import 'dart:async';
import 'dart:ui';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:window_manager/window_manager.dart';

/// 窗口副作用的抽象：真实现包 window_manager，测试注入 fake 记录调用序列。
abstract interface class WindowShell {
  /// 当前窗口 frame（逻辑坐标，含标题栏高度）；取不到时为 null。
  Future<Rect?> getBounds();

  /// 设置窗口 frame（逻辑坐标）。
  Future<void> setBounds(Rect rect);

  /// 窗口是否置顶。
  Future<void> setAlwaysOnTop(bool onTop);

  /// 窗口标题（HUD 模式置空，还原时恢复产品名）。
  Future<void> setTitle(String title);

  /// 窗口当前是否可见。
  Future<bool> isVisible();

  /// 显示窗口。
  Future<void> show();

  /// 聚焦窗口。
  Future<void> focus();
}

/// [WindowShell] 的 window_manager 实现。
final class WindowManagerShell implements WindowShell {
  const WindowManagerShell();

  @override
  Future<Rect?> getBounds() async => windowManager.getBounds();

  @override
  Future<void> setBounds(Rect rect) => windowManager.setBounds(rect);

  @override
  Future<void> setAlwaysOnTop(bool onTop) => windowManager.setAlwaysOnTop(onTop);

  @override
  Future<void> setTitle(String title) => windowManager.setTitle(title);

  @override
  Future<bool> isVisible() => windowManager.isVisible();

  @override
  Future<void> show() => windowManager.show();

  @override
  Future<void> focus() => windowManager.focus();
}

/// 主窗口所在屏幕的逻辑尺寸（HUD 摆放要用），取不到时为 null。
///
/// [Display.size] 是物理像素，除以 display 自己的 devicePixelRatio 得逻辑尺寸。
Size? desktopScreenSize() {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) {
    return null;
  }
  final display = views.first.display;
  final ratio = display.devicePixelRatio;
  if (ratio <= 0) {
    return null;
  }
  return Size(display.size.width / ratio, display.size.height / ratio);
}

/// 相位变化 → 窗口编排动作（纯函数）。
///
/// 只有 stopped ↔ 非 stopped 才动窗口：listening ↔ recording / paused 只切
/// HUD 内容（由 provider 驱动），窗口不闪动。首次事件（previous 为 null，
/// 启动恢复场景）不做任何动作。
enum HudTransition { enter, exit, none }

HudTransition hudTransitionFor(RecorderPhase? previous, RecorderPhase next) {
  if (previous == null || previous == next) {
    return HudTransition.none;
  }
  if (previous == RecorderPhase.stopped) {
    return HudTransition.enter;
  }
  if (next == RecorderPhase.stopped) {
    return HudTransition.exit;
  }
  return HudTransition.none;
}

/// HUD 模式下主窗口的 frame（纯函数）：停靠屏幕右上角、菜单栏下方，四周留边。
Rect hudWindowBounds({
  required Size screenSize,
  required Size hudSize,
  double margin = 12,
  double menuBarHeight = 24,
}) {
  return Rect.fromLTWH(
    (screenSize.width - hudSize.width - margin).clamp(0.0, screenSize.width),
    menuBarHeight + margin,
    hudSize.width,
    hudSize.height,
  );
}

/// HUD 窗口控制器：订阅录音状态驱动窗口编排，暴露激活状态给界面层。
///
/// 状态机：stopped → listening = 收起为 HUD（记下原 frame）；非 stopped →
/// stopped = 还原主窗口；paused / listening ↔ recording 保持 HUD 不动窗口。
final class HudWindowController {
  HudWindowController({
    required this.shell,
    required this.screenSize,
    this.hudSize = const Size(300, 250),
    this.mainWindowTitle = AppIdentity.nameZh,
  });

  /// 窗口副作用（真实现 / 测试 fake）。
  final WindowShell shell;

  /// 主窗口所在屏幕的逻辑尺寸来源（进入 HUD 时才调用）。
  final Size? Function() screenSize;

  /// HUD 模式下的窗口 frame 尺寸（含标题栏；内容区比它矮约一个标题栏）。
  final Size hudSize;

  /// 还原主窗口时恢复的标题。
  final String mainWindowTitle;

  RecorderPhase? _lastPhase;
  Rect? _savedBounds;
  bool _hudActive = false;
  StreamSubscription<RecorderStatus>? _statusSubscription;
  final _activeController = StreamController<bool>.broadcast();

  /// 当前是否处于 HUD 模式。
  bool get isHudActive => _hudActive;

  /// 激活状态流：先补发当前值再接广播（晚订阅的界面立即可见）。
  Stream<bool> get activeStream async* {
    yield _hudActive;
    yield* _activeController.stream;
  }

  /// 订阅录音状态流驱动编排（重复调用会先取消上一次订阅）。
  void attach(RecorderController recorder) {
    _statusSubscription?.cancel();
    _statusSubscription = recorder.status.listen((status) {
      final transition = hudTransitionFor(_lastPhase, status.phase);
      _lastPhase = status.phase;
      switch (transition) {
        case HudTransition.enter:
          unawaited(enterHud());
        case HudTransition.exit:
          unawaited(exitHud());
        case HudTransition.none:
          break;
      }
    });
  }

  /// 收起为 HUD：记下原 frame → 置顶、置空标题、缩到 HUD 尺寸并停靠右上。
  ///
  /// 不主动 show()：从托盘在窗口隐藏时开始监听的场景，窗口保持隐藏，
  /// 等「打开主窗口」时以 HUD 形态出现。
  Future<void> enterHud() async {
    if (_hudActive) {
      return;
    }
    _hudActive = true;
    _notify();
    _savedBounds = await shell.getBounds();
    await shell.setAlwaysOnTop(true);
    await shell.setTitle('');
    final screen = screenSize();
    await shell.setBounds(
      screen == null
          // 拿不到屏幕尺寸（极端环境）：原位缩放，不挪位置。
          ? Rect.fromLTWH(
              _savedBounds?.left ?? 0,
              _savedBounds?.top ?? 0,
              hudSize.width,
              hudSize.height,
            )
          : hudWindowBounds(screenSize: screen, hudSize: hudSize),
    );
  }

  /// 还原主窗口：取消置顶、恢复标题与原 frame。
  ///
  /// 仅在窗口当前可见时弹到前台——托盘「打开主窗口」路径由装配层在
  /// [exitHud] 之后另行 show()（窗口隐藏时只还原形状，不强行弹出）。
  Future<void> exitHud() async {
    if (!_hudActive) {
      return;
    }
    _hudActive = false;
    _notify();
    final restore = _savedBounds;
    _savedBounds = null;
    await shell.setAlwaysOnTop(false);
    await shell.setTitle(mainWindowTitle);
    if (restore != null) {
      await shell.setBounds(restore);
    }
    if (await shell.isVisible()) {
      await shell.show();
      await shell.focus();
    }
  }

  void _notify() {
    if (!_activeController.isClosed) {
      _activeController.add(_hudActive);
    }
  }

  /// 取消订阅并关闭状态流。
  Future<void> dispose() async {
    await _statusSubscription?.cancel();
    _statusSubscription = null;
    await _activeController.close();
  }
}
