/// HUD 窗口状态机（纯函数，无平台依赖）。
///
/// 从 ui/hud_window_root.dart 拆出：stable SDK（windowing 特性关闭）的
/// 测试构建不能加载 windowing import，纯函数独立成文件后两条 SDK 路径
/// 都能测。
///
/// 语义（沿用主窗收起版 HUD）：stopped → listening = 显示 HUD 窗口；
/// 非 stopped → stopped = 销毁 HUD；paused / listening ↔ recording 之间
/// 只切 HUD 内容，不动窗口。
library;

import 'package:echo_core/echo_core.dart';

/// 相位变化 → HUD 窗口动作。
enum HudWindowTransition { show, hide, none }

/// 相位变化映射到 HUD 窗口动作。
///
/// 首个事件（[previous] 为 null，启动恢复场景）不动窗口；同相位不动。
HudWindowTransition hudWindowTransitionFor(RecorderPhase? previous, RecorderPhase next) {
  if (previous == null || previous == next) {
    return HudWindowTransition.none;
  }
  if (previous == RecorderPhase.stopped) {
    return HudWindowTransition.show;
  }
  if (next == RecorderPhase.stopped) {
    return HudWindowTransition.hide;
  }
  return HudWindowTransition.none;
}
