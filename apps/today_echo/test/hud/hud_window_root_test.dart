/// HUD 窗口状态机测试（纯函数，stable 与 main 两条 SDK 路径都能跑）。
///
/// 窗口树本体（EchoWindowingRoot）只在 main SDK（windowing 特性开启）
/// 下可编译，不纳入 stable 测试；状态机语义在此完整覆盖。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/hud/hud_window_transition.dart';

void main() {
  group('hudWindowTransitionFor（相位 → HUD 窗口动作）', () {
    test('首个事件（previous 为 null，启动恢复）不动窗口', () {
      expect(hudWindowTransitionFor(null, RecorderPhase.listening), HudWindowTransition.none);
      expect(hudWindowTransitionFor(null, RecorderPhase.recording), HudWindowTransition.none);
      expect(hudWindowTransitionFor(null, RecorderPhase.stopped), HudWindowTransition.none);
    });

    test('stopped → listening = 显示 HUD', () {
      expect(
        hudWindowTransitionFor(RecorderPhase.stopped, RecorderPhase.listening),
        HudWindowTransition.show,
      );
    });

    test('listening → stopped = 销毁 HUD', () {
      expect(
        hudWindowTransitionFor(RecorderPhase.listening, RecorderPhase.stopped),
        HudWindowTransition.hide,
      );
      expect(
        hudWindowTransitionFor(RecorderPhase.recording, RecorderPhase.stopped),
        HudWindowTransition.hide,
      );
      expect(
        hudWindowTransitionFor(RecorderPhase.paused, RecorderPhase.stopped),
        HudWindowTransition.hide,
      );
    });

    test('listening ↔ recording ↔ paused 之间不动窗口（只切 HUD 内容）', () {
      expect(
        hudWindowTransitionFor(RecorderPhase.listening, RecorderPhase.recording),
        HudWindowTransition.none,
      );
      expect(
        hudWindowTransitionFor(RecorderPhase.recording, RecorderPhase.listening),
        HudWindowTransition.none,
      );
      expect(
        hudWindowTransitionFor(RecorderPhase.listening, RecorderPhase.paused),
        HudWindowTransition.none,
      );
      expect(
        hudWindowTransitionFor(RecorderPhase.paused, RecorderPhase.recording),
        HudWindowTransition.none,
      );
    });

    test('同相位不动窗口', () {
      for (final phase in RecorderPhase.values) {
        expect(hudWindowTransitionFor(phase, phase), HudWindowTransition.none);
      }
    });
  });
}
