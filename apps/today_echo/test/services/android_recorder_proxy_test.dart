/// Android 前台服务代理测试：ready 握手、状态重放、命令发送在通道未就绪时静默。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/android/android_recorder_proxy.dart';
import 'package:today_echo/services/recorder_status_codec.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AndroidRecorderConfig> configOf() async => AndroidRecorderConfig(
    dataRoot: '/data',
    vadModelPath: '/models/vad/silero_vad.onnx',
    silenceTimeoutMinutes: 5,
    minFreeBytes: 100 * 1024 * 1024,
  );

  test('init + handleTaskData(状态) → 状态流重放', () async {
    final proxy = AndroidForegroundRecorderProxy(configProvider: configOf);
    // 单元测试里插件通道未注册：init 只做纯 Dart 侧注册，不应抛出。
    proxy.init();

    final statuses = <RecorderStatus>[];
    final sub = proxy.status.listen(statuses.add);
    proxy.handleTaskData(
      encodeRecorderStatus(
        const RecorderStatus(phase: RecorderPhase.recording, currentRecordingId: 'seg-1'),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(statuses.single.phase, RecorderPhase.recording);
    expect(statuses.single.currentRecordingId, 'seg-1');
    expect(proxy.current.phase, RecorderPhase.recording);
    await sub.cancel();
    proxy.dispose();
  });

  test('ready 握手 + 状态 stopped：不崩溃（服务停止走插件通道，测试中静默）', () async {
    final proxy = AndroidForegroundRecorderProxy(configProvider: configOf);
    proxy.init();
    final statuses = <RecorderStatus>[];
    final sub = proxy.status.listen(statuses.add);

    proxy.handleTaskData(const {'evt': 'ready'});
    proxy.handleTaskData(encodeRecorderStatus(RecorderStatus.stopped));
    await Future<void>.delayed(Duration.zero);
    expect(statuses.single.phase, RecorderPhase.stopped);
    await sub.cancel();
    proxy.dispose();
  });

  test('paused 不清监听请求、不停前台服务；非用户 stopped 也不停', () async {
    var stopCalls = 0;
    final proxy = AndroidForegroundRecorderProxy(
      configProvider: configOf,
      stopService: () async => stopCalls++,
    );
    proxy.init();
    proxy.debugSetListenRequested(true);

    proxy.handleTaskData(
      encodeRecorderStatus(
        const RecorderStatus(
          phase: RecorderPhase.paused,
          pauseReason: '$kAudioInterruptedPausePrefix：音频输入已结束',
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(proxy.current.phase, RecorderPhase.paused);
    expect(proxy.debugListenRequested, isTrue, reason: '系统中断后用户意图仍是监听');
    expect(stopCalls, 0, reason: 'paused 不能停前台服务，否则服务侧没机会自愈');

    // 非用户 stopped 同样不在这里停服务；只有用户 stopListening 才停。
    proxy.handleTaskData(encodeRecorderStatus(RecorderStatus.stopped));
    await Future<void>.delayed(Duration.zero);
    expect(proxy.current.phase, RecorderPhase.stopped);
    expect(proxy.debugListenRequested, isTrue);
    expect(stopCalls, 0);

    // 用户 stop 会向服务发命令（插件通道）；测试里用空 handler 接住。
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter_foreground_task/methods'),
      (call) async => null,
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('flutter_foreground_task/methods'), null),
    );
    await proxy.stopListening();
    expect(proxy.debugListenRequested, isFalse);
    expect(stopCalls, 1, reason: '用户主动停止才停前台服务');
    proxy.dispose();
  });

  test('AndroidRecorderConfig 命令 map 携带全部引擎配置', () async {
    final map = (await configOf()).buildCommand('startListening');
    expect(map['cmd'], 'startListening');
    expect(map['dataRoot'], '/data');
    expect(map['vadModelPath'], '/models/vad/silero_vad.onnx');
    expect(map['silenceTimeoutMinutes'], 5);
    expect(map['minFreeBytes'], 100 * 1024 * 1024);
  });

  test('handleTaskData(live) → 实时转写流转发', () async {
    final proxy = AndroidForegroundRecorderProxy(configProvider: configOf);
    proxy.init();
    final events = <List<LiveUtterance>>[];
    final sub = proxy.liveTranscript.listen(events.add);
    proxy.handleTaskData(<String, Object?>{
      'evt': 'live',
      'lines': encodeLiveUtterances(const [
        LiveUtterance(speaker: 1, text: '你好', start: Duration.zero, partial: true),
      ]),
    });
    await Future<void>.delayed(Duration.zero);
    expect(events, hasLength(1));
    expect(events.single.single.text, '你好');
    await sub.cancel();
    proxy.dispose();
  });

  test('buildCommand 携带麦克风设备 id / 展示名', () {
    const config = AndroidRecorderConfig(
      dataRoot: '/data',
      vadModelPath: '/models/vad/silero_vad.onnx',
      inputDeviceId: 'usb-mic',
      inputDeviceLabel: 'USB 麦克风',
      silenceTimeoutMinutes: 3,
      minFreeBytes: 100,
    );
    final cmd = config.buildCommand('startListening');
    expect(cmd['inputDeviceId'], 'usb-mic');
    expect(cmd['inputDeviceLabel'], 'USB 麦克风');
    expect(
      const AndroidRecorderConfig(
        dataRoot: '/data',
        vadModelPath: '/models/vad/silero_vad.onnx',
        silenceTimeoutMinutes: 3,
        minFreeBytes: 100,
      ).buildCommand('startListening')['inputDeviceId'],
      '',
    );
  });

  test('buildCommand 携带实时字幕模型根目录', () {
    const config = AndroidRecorderConfig(
      dataRoot: '/data',
      vadModelPath: '/models/vad/silero_vad.onnx',
      liveAsrModelRoot: '/models',
      silenceTimeoutMinutes: 3,
      minFreeBytes: 100,
    );
    final cmd = config.buildCommand('startListening');
    expect(cmd['liveAsrModelRoot'], '/models');
    const legacy = AndroidRecorderConfig(
      dataRoot: '/data',
      vadModelPath: '/models/vad/silero_vad.onnx',
      silenceTimeoutMinutes: 3,
      minFreeBytes: 100,
    );
    expect(legacy.buildCommand('startListening')['liveAsrModelRoot'], isNull);
  });
}
