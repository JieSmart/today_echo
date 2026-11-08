/// HUD 窗口状态机（纯函数，无平台依赖）。
///
/// 消费方是 ui/hud/hud_window_keeper.dart（desktop_multi_window 子窗的
/// 主窗侧守护）与它的测试：窗口动作与业务状态解耦，纯函数独立成文件
/// 便于单测覆盖。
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
