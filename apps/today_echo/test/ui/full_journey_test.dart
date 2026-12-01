/// UI 全流程点击测试：引导授权/模型 → 主页面 → 开始监听 → 录制状态 →
/// 结束本段 → 设置弹窗选麦克风并写回 → 返回 → 重启后崩溃提示上报。
///
/// 每一步都经 `WidgetTester.tap` 走真实控件；录音控制器用可控 fake，
/// 但状态只通过点击触发，不直接调用 controller 绕过 UI。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart' show InputDevice;

import 'package:today_echo/services/crash_report/crash_report_service.dart';
import 'package:today_echo/ui/app.dart';
import 'package:today_echo/ui/demo/demo.dart';
import 'package:today_echo/ui/pages/today/today_page.dart';
import 'package:today_echo/ui/providers/providers.dart';

import '../helpers.dart';

final class _JourneyRecorder implements RecorderController {
  final _status = StreamController<RecorderStatus>.broadcast();
  final _levels = StreamController<double>.broadcast();
  final _transcript = StreamController<List<LiveUtterance>>.broadcast();
  @override
  RecorderStatus current = const RecorderStatus(phase: RecorderPhase.stopped);
  Timer? _recordTimer;
  int startCalls = 0;
  int finishCalls = 0;
  int stopCalls = 0;

  void _emit(RecorderStatus status) {
    current = status;
    _status.add(status);
  }

  void _emitLevel() {
    if (!_levels.isClosed) _levels.add(0.42);
  }

  @override
  Stream<RecorderStatus> get status async* {
    yield current;
    yield* _status.stream;
  }

  @override
  Stream<double> get levels => _levels.stream;

  @override
  Stream<List<LiveUtterance>> get liveTranscript => _transcript.stream;

  @override
  Future<void> startListening() async {
    startCalls++;
    _emit(const RecorderStatus(phase: RecorderPhase.listening));
    _emitLevel();
    _recordTimer?.cancel();
    // 真实引擎由 VAD 触发；演示/测试给 300ms 后进入录制态。
    _recordTimer = Timer(const Duration(milliseconds: 300), () {
      _emit(
        RecorderStatus(
          phase: RecorderPhase.recording,
          currentRecordingId: 'journey-seg-1',
          segmentStartedAt: DateTime.now(),
        ),
      );
      _emitLevel();
    });
  }

  @override
  Future<void> stopListening() async {
    stopCalls++;
    _recordTimer?.cancel();
    _emit(const RecorderStatus(phase: RecorderPhase.stopped));
  }

  @override
  Future<void> finishSegment() async {
    finishCalls++;
    _recordTimer?.cancel();
    _emit(const RecorderStatus(phase: RecorderPhase.listening));
  }

  Future<void> dispose() async {
    _recordTimer?.cancel();
    await _status.close();
    await _levels.close();
    await _transcript.close();
  }
}

final class _JourneySubmitter implements CrashReportSubmitter {
  int calls = 0;
  CrashReport? last;

  @override
  Future<CrashSubmissionResult> submit(CrashReport report) async {
    calls++;
    last = report;
    return CrashSubmissionResult.issueCreated(Uri.parse('https://github.com/echo/today/issues/7'));
  }
}

CrashReport _crashReport() => CrashReport(
  id: '20261201-120000-abcd',
  occurredAt: DateTime(2026, 12, 1, 12),
  appVersion: '0.4.0-alpha.3',
  appBuild: '9',
  platform: 'macOS',
  osVersion: 'Version 14',
  errorType: 'StateError',
  message: '全流程崩溃提示',
  stack: '#0 main',
);

void main() {
  testWidgets('引导 → 监听/录制/结束 → 设置选麦 → 崩溃上报', (tester) async {
    setWindowSize(tester, const Size(1280, 900));
    final recorder = _JourneyRecorder();
    addTearDown(recorder.dispose);
    final submitter = _JourneySubmitter();
    final backend = DemoBackend();

    List<Override> overrides() => [
      recorderControllerProvider.overrideWithValue(recorder),
      crashReportSubmitterProvider.overrideWithValue(submitter),
      inputDeviceListerProvider.overrideWithValue(
        () async => const [InputDevice(id: 'usb-mic', label: 'USB 麦克风')],
      ),
      ...backend.overrides.where((o) => !o.toString().contains('RecorderController')),
    ];

    Future<void> pumpJourney() async {
      tester.platformDispatcher
        ..localeTestValue = const Locale('zh')
        ..localesTestValue = const [Locale('zh')]
        ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(ProviderScope(overrides: overrides(), child: const TodayEchoApp()));
      await tester.pumpAndSettle();
    }

    await pumpJourney();

    // ---- 引导：隐私 → 授权 → 模型下载 → 开始使用 ----
    expect(find.text('隐私说明'), findsWidgets);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();
    expect(find.text('麦克风已授权'), findsAtLeastNWidgets(1));
    expect(backend.permissions.requestedMicrophone, isTrue);

    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('下载转写模型'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('model-start')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('model-start')));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('onboarding-finish')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();

    // ---- 进入主页面，开始监听（引导完成即开始） ----
    expect(find.byType(TodayPage), findsOneWidget);
    expect((await backend.settings.load()).onboardingDone, isTrue);
    expect(recorder.startCalls, 1);

    // 300ms 后进入录制态：录制按钮、波形与「结束本段」出现。
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('录音中'), findsWidgets);
    expect(find.byKey(const Key('card-finish-segment')), findsOneWidget);

    // ---- 结束本段：回到监听态 ----
    await tester.tap(find.byKey(const Key('card-finish-segment')));
    await tester.pumpAndSettle();
    expect(recorder.finishCalls, 1);
    expect(find.text('监听中'), findsWidgets);
    expect(find.byKey(const Key('card-finish-segment')), findsNothing);

    // ---- 设置弹窗：选麦克风并写回 ----
    await tester.tap(find.byKey(const Key('sidebar-settings')));
    await tester.pumpAndSettle();
    expect(find.text('静音停止时长'), findsOneWidget);

    await tester.tap(find.byKey(const Key('input-device-anchor')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USB 麦克风'));
    await tester.pumpAndSettle();

    final saved = await backend.settings.load();
    expect(saved.inputDeviceId, 'usb-mic');
    expect(saved.inputDeviceLabel, 'USB 麦克风');

    await tester.tap(find.byKey(const Key('settings-dialog-close')));
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.text('静音停止时长'), findsNothing);

    // ---- 重启后出现崩溃提示：点上报 ----
    await backend.crashStore.save(_crashReport());
    await tester.pumpWidget(const SizedBox());
    await pumpJourney();

    expect(find.text('上次使用中出错了'), findsOneWidget);
    expect(find.textContaining('全流程崩溃提示'), findsOneWidget);
    await tester.tap(find.byKey(const Key('crash-report')));
    await tester.pumpAndSettle();

    expect(submitter.calls, 1);
    expect(find.text('已提交'), findsOneWidget);
    expect(find.text('https://github.com/echo/today/issues/7'), findsOneWidget);
    await tester.tap(find.byKey(const Key('crash-result-ok')));
    await tester.pumpAndSettle();
    expect(find.text('已提交'), findsNothing);
  });
}
