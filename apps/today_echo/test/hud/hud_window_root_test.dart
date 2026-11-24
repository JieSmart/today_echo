/// HUD 窗口状态机测试（纯函数，stable 与 main 两条 SDK 路径都能跑）。
///
/// 窗口树本体（EchoWindowingRoot）只在 main SDK（windowing 特性开启）
/// 下可编译，不纳入 stable 测试；状态机语义在此完整覆盖。另含
/// HudWindowBridge 的置顶开关通道测试（私有通道 `today_echo/hud_window`）。
library;

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/ui/hud/hud_window_bridge.dart';
import 'package:today_echo/ui/hud/hud_window_protocol.dart';
import 'package:today_echo/ui/hud/hud_window_transition.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('HudWindowBridge.setAlwaysOnTop（窗口私有通道）', () {
    test('走 today_echo/hud_window 通道传 bool 载荷（与 startDrag 同通道）', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('today_echo/hud_window'),
        (call) async {
          calls.add(call);
          return null;
        },
      );
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('today_echo/hud_window'),
          null,
        );
      });

      // 桥构造需要窗口参数带 hud: 前缀（themeVariantFromArgument 解析），
      // 用 desktop_multi_window 的 getWindowDefinition 假实现供给。
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('mixin.one/desktop_multi_window'),
        (call) async => switch (call.method) {
          'getWindowDefinition' => <String, Object?>{
            'windowId': 'hud-window',
            'windowArgument': 'hud:dark',
          },
          _ => null,
        },
      );
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('mixin.one/desktop_multi_window'),
          null,
        );
      });

      final controller = await WindowController.fromCurrentEngine();
      final bridge = HudWindowBridge(controller);

      await bridge.setAlwaysOnTop(true);
      await bridge.setAlwaysOnTop(false);

      expect(calls.length, 2);
      expect(calls[0].method, HudWindowMethod.setAlwaysOnTop);
      expect(calls[0].arguments, isTrue);
      expect(calls[1].method, HudWindowMethod.setAlwaysOnTop);
      expect(calls[1].arguments, isFalse);
    });
  });
}
