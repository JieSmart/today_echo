/// 托盘菜单纯函数测试：相位 → 菜单结构 / 图标资源。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/platform/desktop/desktop_shell.dart';

void main() {
  test('停止时显示「开始监听」，无「停止录音」', () {
    final specs = trayMenuSpecs(
      phase: RecorderPhase.stopped,
      labels: trayMenuLabelsZh,
    );
    expect(specs.map((s) => s.key).toList(), [
      TrayActionKeys.openMainWindow,
      null,
      TrayActionKeys.toggleListening,
      TrayActionKeys.summarizeToday,
      null,
      TrayActionKeys.quit,
    ]);
    expect(
      specs.firstWhere((s) => s.key == TrayActionKeys.toggleListening).label,
      '开始监听',
    );
  });

  test('监听时显示「停止监听」，无「停止录音」', () {
    final specs = trayMenuSpecs(
      phase: RecorderPhase.listening,
      labels: trayMenuLabelsZh,
    );
    expect(
      specs.firstWhere((s) => s.key == TrayActionKeys.toggleListening).label,
      '停止监听',
    );
    expect(
      specs.where((s) => s.key == TrayActionKeys.stopRecording),
      isEmpty,
      reason: '未在录制，「停止录音」是空操作，不占菜单位',
    );
  });

  test('录音时显示「停止监听 + 停止录音」', () {
    final specs = trayMenuSpecs(
      phase: RecorderPhase.recording,
      labels: trayMenuLabelsZh,
    );
    expect(specs.map((s) => s.key).toList(), [
      TrayActionKeys.openMainWindow,
      null,
      TrayActionKeys.toggleListening,
      TrayActionKeys.stopRecording,
      TrayActionKeys.summarizeToday,
      null,
      TrayActionKeys.quit,
    ]);
    expect(
      specs.firstWhere((s) => s.key == TrayActionKeys.toggleListening).label,
      '停止监听',
    );
    expect(
      specs.firstWhere((s) => s.key == TrayActionKeys.stopRecording).label,
      '停止录音',
    );
    expect(
      specs.firstWhere((s) => s.key == TrayActionKeys.summarizeToday).label,
      '总结今天',
    );
    expect(specs.firstWhere((s) => s.key == TrayActionKeys.quit).label, '退出');
  });

  test('暂停（磁盘暂停）时显示「继续监听 + 停止录音」', () {
    final specs = trayMenuSpecs(
      phase: RecorderPhase.paused,
      labels: trayMenuLabelsZh,
    );
    expect(
      specs.firstWhere((s) => s.key == TrayActionKeys.toggleListening).label,
      '继续监听',
    );
    expect(
      specs.firstWhere((s) => s.key == TrayActionKeys.stopRecording).label,
      '停止录音',
    );
  });

  test('文案可注入（英文标签透传到结构）', () {
    const labels = (
      open: 'Open',
      start: 'Start',
      resume: 'Resume',
      stopListening: 'Stop listening',
      stopRecording: 'Stop recording',
      summarize: 'Summarize today',
      quit: 'Quit',
    );
    final specs = trayMenuSpecs(phase: RecorderPhase.recording, labels: labels);
    expect(
      specs.firstWhere((s) => s.key == TrayActionKeys.stopRecording).label,
      'Stop recording',
    );
  });

  test('图标资源按相位区分且均为 template image', () {
    expect(
      trayIconAsset(RecorderPhase.stopped),
      'assets/tray/idle_template.png',
    );
    expect(
      trayIconAsset(RecorderPhase.listening),
      'assets/tray/listening_template.png',
    );
    expect(
      trayIconAsset(RecorderPhase.recording),
      'assets/tray/recording_template.png',
    );
    expect(
      trayIconAsset(RecorderPhase.paused),
      'assets/tray/paused_template.png',
    );
  });
}
