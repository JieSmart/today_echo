/// 托盘菜单纯函数测试：相位 → 菜单结构 / 图标资源。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/desktop/desktop_shell.dart';

void main() {
  test('停止时显示「开始监听」', () {
    final specs = trayMenuSpecs(
      phase: RecorderPhase.stopped,
      openLabel: '打开主窗口',
      startLabel: '开始监听',
      pauseLabel: '暂停监听',
      summarizeLabel: '立即生成今日总结',
      quitLabel: '退出',
    );
    final toggle = specs.firstWhere((s) => s.key == TrayActionKeys.toggleListening);
    expect(toggle.label, '开始监听');
    expect(specs.map((s) => s.key).toList(), [
      TrayActionKeys.openMainWindow,
      null,
      TrayActionKeys.toggleListening,
      TrayActionKeys.summarizeToday,
      null,
      TrayActionKeys.quit,
    ]);
  });

  test('监听 / 录音 / 暂停时显示「暂停监听」', () {
    for (final phase in [RecorderPhase.listening, RecorderPhase.recording, RecorderPhase.paused]) {
      final specs = trayMenuSpecs(
        phase: phase,
        openLabel: 'a',
        startLabel: 'b',
        pauseLabel: 'c',
        summarizeLabel: 'd',
        quitLabel: 'e',
      );
      expect(
        specs.firstWhere((s) => s.key == TrayActionKeys.toggleListening).label,
        'c',
        reason: '$phase',
      );
    }
  });

  test('图标资源按相位区分且均为 template image', () {
    expect(trayIconAsset(RecorderPhase.stopped), 'assets/tray/idle_template.png');
    expect(trayIconAsset(RecorderPhase.listening), 'assets/tray/listening_template.png');
    expect(trayIconAsset(RecorderPhase.recording), 'assets/tray/recording_template.png');
    expect(trayIconAsset(RecorderPhase.paused), 'assets/tray/paused_template.png');
  });
}
