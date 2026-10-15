/// HUD 窗口编排测试：纯函数（相位判定 / 摆放计算）与控制器状态机
/// （fake WindowShell 记录调用序列：开始监听 → 收起；停止 → 还原；
/// paused / listening↔recording 不动窗口）。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart' show Size, Rect;
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/desktop/hud_window.dart';

/// 记录调用序列的 fake 窗口副作用。
final class FakeWindowShell implements WindowShell {
  FakeWindowShell({this.initialBounds, this.visible = true});

  /// 记录的调用，形如 `alwaysOnTop:true` / `setBounds:0,0,300,250`。
  final calls = <String>[];

  Rect? initialBounds;
  bool visible;

  Rect? _current;

  @override
  Future<Rect?> getBounds() async => _current ?? initialBounds;

  @override
  Future<void> setBounds(Rect rect) async {
    _current = rect;
    calls.add('setBounds:${rect.left},${rect.top},${rect.width},${rect.height}');
  }

  @override
  Future<void> setAlwaysOnTop(bool onTop) async {
    calls.add('alwaysOnTop:$onTop');
  }

  @override
  Future<void> setTitle(String title) async {
    calls.add('title:$title');
  }

  @override
  Future<bool> isVisible() async => visible;

  @override
  Future<void> show() async {
    calls.add('show');
  }

  @override
  Future<void> focus() async {
    calls.add('focus');
  }
}

/// 最小录音控制器 fake：测试直接往广播流里发状态。
final class FakeRecorder implements RecorderController {
  final _controller = StreamController<RecorderStatus>.broadcast();

  @override
  RecorderStatus current = RecorderStatus.stopped;

  void emit(RecorderStatus status) {
    current = status;
    _controller.add(status);
  }

  @override
  Stream<RecorderStatus> get status async* {
    yield current;
    yield* _controller.stream;
  }

  @override
  Stream<double> get levels => const Stream<double>.empty();

  @override
  Future<void> startListening() async {}

  @override
  Future<void> stopListening() async {}
}

void main() {
  group('hudTransitionFor（纯函数）', () {
    test('stopped → listening/enter，非 stopped → stopped/exit，其余 none', () {
      expect(hudTransitionFor(null, RecorderPhase.listening), HudTransition.none);
      expect(hudTransitionFor(RecorderPhase.stopped, RecorderPhase.listening), HudTransition.enter);
      expect(hudTransitionFor(RecorderPhase.listening, RecorderPhase.recording), HudTransition.none);
      expect(hudTransitionFor(RecorderPhase.recording, RecorderPhase.listening), HudTransition.none);
      expect(hudTransitionFor(RecorderPhase.listening, RecorderPhase.paused), HudTransition.none);
      expect(hudTransitionFor(RecorderPhase.listening, RecorderPhase.stopped), HudTransition.exit);
      expect(hudTransitionFor(RecorderPhase.recording, RecorderPhase.stopped), HudTransition.exit);
      expect(hudTransitionFor(RecorderPhase.stopped, RecorderPhase.stopped), HudTransition.none);
    });
  });

  group('hudWindowBounds（纯函数）', () {
    test('停靠屏幕右上、菜单栏下方、四周留边', () {
      final rect = hudWindowBounds(
        screenSize: const Size(1440, 900),
        hudSize: const Size(300, 250),
      );
      expect(rect.left, 1440 - 300 - 12);
      expect(rect.top, 24 + 12);
      expect(rect.width, 300);
      expect(rect.height, 250);
    });

    test('屏幕比 HUD 还窄时贴左缘（不越界）', () {
      final rect = hudWindowBounds(
        screenSize: const Size(200, 900),
        hudSize: const Size(300, 250),
      );
      expect(rect.left, 0);
    });
  });

  group('HudWindowController', () {
    test('开始监听：置顶 + 置空标题 + 收成 HUD 尺寸并停靠右上', () async {
      final shell = FakeWindowShell(initialBounds: const Rect.fromLTWH(100, 100, 1024, 700));
      final controller = HudWindowController(
        shell: shell,
        screenSize: () => const Size(1440, 900),
      );
      final recorder = FakeRecorder();
      controller.attach(recorder);
      // 让 attach 内的 async* 状态生成器完成订阅，避免广播事件在订阅前发出。
      await Future<void>.delayed(Duration.zero);

      recorder.emit(
        const RecorderStatus(phase: RecorderPhase.listening),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.isHudActive, isTrue);
      expect(shell.calls, [
        'alwaysOnTop:true',
        'title:',
        'setBounds:1128.0,36.0,300.0,250.0',
      ]);
      // 还原时恢复的是进入 HUD 前的 frame。
      await controller.exitHud();
      expect(shell.calls.sublist(3), [
        'alwaysOnTop:false',
        'title:今日回响',
        'setBounds:100.0,100.0,1024.0,700.0',
        'show',
        'focus',
      ]);
      await controller.dispose();
    });

    test('listening↔recording / paused：只切 HUD 内容，不动窗口', () async {
      final shell = FakeWindowShell();
      final controller = HudWindowController(shell: shell, screenSize: () => const Size(1440, 900));
      final recorder = FakeRecorder();
      controller.attach(recorder);
      // 让 attach 内的 async* 状态生成器完成订阅，避免广播事件在订阅前发出。
      await Future<void>.delayed(Duration.zero);

      recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
      await Future<void>.delayed(Duration.zero);
      shell.calls.clear();

      recorder.emit(
        RecorderStatus(
          phase: RecorderPhase.recording,
          currentRecordingId: 'r1',
          segmentStartedAt: DateTime(2026, 10, 15, 9),
        ),
      );
      recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
      recorder.emit(const RecorderStatus(phase: RecorderPhase.paused, pauseReason: '磁盘剩余空间不足'));
      await Future<void>.delayed(Duration.zero);
      expect(shell.calls, isEmpty);
      expect(controller.isHudActive, isTrue);
      await controller.dispose();
    });

    test('停止监听：还原 frame + 取消置顶；窗口隐藏时不 show/focus', () async {
      final shell = FakeWindowShell(initialBounds: const Rect.fromLTWH(0, 0, 1024, 700));
      final controller = HudWindowController(shell: shell, screenSize: () => const Size(1440, 900));
      final recorder = FakeRecorder();
      controller.attach(recorder);
      // 让 attach 内的 async* 状态生成器完成订阅，避免广播事件在订阅前发出。
      await Future<void>.delayed(Duration.zero);

      recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
      await Future<void>.delayed(Duration.zero);
      shell.visible = false;
      shell.calls.clear();

      recorder.emit(const RecorderStatus(phase: RecorderPhase.stopped));
      await Future<void>.delayed(Duration.zero);
      expect(controller.isHudActive, isFalse);
      expect(shell.calls, [
        'alwaysOnTop:false',
        'title:今日回响',
        'setBounds:0.0,0.0,1024.0,700.0',
      ]);
      await controller.dispose();
    });

    test('exitHud 未激活时是 no-op；activeStream 先补发当前值', () async {
      final shell = FakeWindowShell();
      final controller = HudWindowController(shell: shell, screenSize: () => null);
      expect(controller.isHudActive, isFalse);
      await controller.exitHud();
      expect(shell.calls, isEmpty);

      final events = <bool>[];
      final sub = controller.activeStream.listen(events.add);
      await Future<void>.delayed(Duration.zero);
      expect(events, [false]);
      await sub.cancel();
      await controller.dispose();
    });

    test('拿不到屏幕尺寸时原位缩放，不挪位置', () async {
      final shell = FakeWindowShell(initialBounds: const Rect.fromLTWH(120, 80, 1024, 700));
      final controller = HudWindowController(shell: shell, screenSize: () => null);
      final recorder = FakeRecorder();
      controller.attach(recorder);
      // 让 attach 内的 async* 状态生成器完成订阅，避免广播事件在订阅前发出。
      await Future<void>.delayed(Duration.zero);

      recorder.emit(const RecorderStatus(phase: RecorderPhase.listening));
      await Future<void>.delayed(Duration.zero);
      expect(shell.calls.last, 'setBounds:120.0,80.0,300.0,250.0');
      await controller.dispose();
    });
  });
}
