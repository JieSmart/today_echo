/// 引导流程测试：隐私 → 麦克风权限 → 本机语音模型（环境检查、默认推荐中档、下载）→ 开始使用。
library;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as prism;

import 'package:today_echo/ui/app.dart';
import 'package:today_echo/ui/demo/demo.dart';

import 'helpers.dart';

/// 首次下载必失败的模型管理器：驱动引导第 3 步的失败态与重试入口。
final class _FailingModelManager extends DemoModelManager {
  _FailingModelManager() : super(tickDelay: const Duration(milliseconds: 2));

  @override
  Stream<ModelDownloadSnapshot> install(ModelTier tier, {DownloadSource? source}) async* {
    throw Exception('下载 model.int8.onnx 失败：网络连接失败');
  }
}

/// 走完三步引导并点「开始使用」（默认中档下载完成）。
Future<void> _completeOnboarding(WidgetTester tester, DemoBackend backend) async {
  setWindowSize(tester, const Size(1280, 900));
  await pumpApp(tester, backend);
  await tester.tap(find.byKey(const Key('onboarding-next')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('request-mic')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('onboarding-next')));
  await tester.pumpAndSettle();
  await tapVisible(tester, find.byKey(const Key('model-start')));
  await tester.pumpAndSettle(const Duration(seconds: 5));
  await tapVisible(tester, find.byKey(const Key('onboarding-finish')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('三步完成引导：环境检查后推荐中档，下载完成才出现「开始使用」', (tester) async {
    setWindowSize(tester, const Size(1280, 900));
    final backend = DemoBackend();
    await pumpApp(tester, backend);

    expect(find.text('隐私说明'), findsWidgets);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();

    // 第 2 步：未授权麦克风时「下一步」禁用（onPressed == null）。
    expect(find.text('麦克风权限'), findsWidgets);
    final nextDisabled = tester.widget<prism.FilledButton>(
      find.byKey(const Key('onboarding-next')),
    );
    expect(nextDisabled.onPressed, isNull);
    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();
    expect(find.text('麦克风已授权'), findsAtLeastNWidgets(1));
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();

    // 第 3 步：标题、环境 chips 与推荐档位卡片。
    expect(find.text('下载转写模型'), findsOneWidget);
    expect(find.text('内存 24 GB · 充足'), findsOneWidget);
    expect(find.text('剩余空间 60.2 GB · 足够安装任意档位'), findsOneWidget);
    expect(find.text('已自动选择下载源 GitHub'), findsOneWidget);
    expect(find.text('推荐'), findsOneWidget);
    expect(find.text('开始下载 277 MB'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-finish')), findsNothing);

    // 清单出现：中档 10 个文件全部待下载。
    expect(find.text('下载内容'), findsOneWidget);
    expect(find.text('待下载'), findsNWidgets(6));
    expect(find.byKey(const Key('model-file-0')), findsOneWidget);

    // 下载内容清单较长，开始按钮可能要滚动后才能点到。
    await tapVisible(tester, find.byKey(const Key('model-start')));
    // 环 11 起进度条为 prism.LinearProgressIndicator（确定态无动画），
    // 无隐式动画替 pumpAndSettle 推进假时钟——显式给足时间收尾
    // （同 models_page_test「下载中间进度」口径），避免悬挂定时器。
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('下载完成 · sha256 校验通过'), findsOneWidget);
    // 全部完成后清单隐藏，只剩整体进度块的完成态。
    expect(find.byKey(const Key('model-file-0')), findsNothing);
    expect(find.text('已完成'), findsNothing);

    await tapVisible(tester, find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();
    expect((await backend.settings.load()).onboardingDone, isTrue);
    // 引导完成即开始监听（A0-2）：demo 300ms 后自动进入录音，胶囊与状态卡
    // 随之切到录制态。
    expect(find.text('录制中 · 实时转写'), findsWidgets);
    expect(find.text('录音中'), findsWidgets);
    // demo 录音机的周期定时器（电平/实时字幕）需显式 dispose，否则收尾
    // 触发「Timer 仍挂起」不变量失败。
    await backend.recorder.dispose();
    await tester.pump();
  });

  testWidgets('完成引导后自动补默认实时字幕 offline-pseudo（零下载）', (tester) async {
    final backend = DemoBackend();
    await _completeOnboarding(tester, backend);
    expect(await backend.models.liveAsrSelected(), 'offline-pseudo');
    expect(backend.models.liveAsrChoiceTouched, isFalse, reason: '自动补默认不算用户手动选择');
    await backend.recorder.dispose();
    await tester.pump();
  });

  testWidgets('引导完成不覆盖用户已选的流式实时字幕型号', (tester) async {
    final models = DemoModelManager(
      selectedLiveAsr: 'paraformer',
      installedLiveAsr: const ['paraformer'],
    );
    final backend = DemoBackend(models: models);
    await _completeOnboarding(tester, backend);
    expect(await models.liveAsrSelected(), 'paraformer');
    await backend.recorder.dispose();
    await tester.pump();
  });

  test('用户删除实时字幕型号后重启（touched 已持久化）不再自动补默认', () async {
    // 上一次运行：选用 offline-pseudo 后用户手动删除（控制器会先置 touched）。
    final beforeRestart = DemoModelManager(ready: true, selectedLiveAsr: 'offline-pseudo');
    await beforeRestart.markLiveAsrChoiceTouched();
    await beforeRestart.removeLiveAsr('offline-pseudo');
    expect(beforeRestart.selectedLiveAsr, isNull);

    // 模拟重启：touched 已落库，本次启动装配调用 ensureLiveAsrDefault 时
    // 不应把 offline-pseudo 补回来。
    final restarted = DemoModelManager(
      ready: true,
      liveAsrChoiceTouched: beforeRestart.liveAsrChoiceTouched,
    );
    await restarted.ensureLiveAsrDefault();
    expect(restarted.selectedLiveAsr, isNull);
  });

  testWidgets('授权按钮调用 gateway 申请麦克风与通知权限', (tester) async {
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();
    expect(backend.permissions.requestedMicrophone, isTrue);
    expect(backend.permissions.requestedNotifications, isTrue);
  });

  testWidgets('麦克风被拒：不出现已授权标记，「下一步」保持禁用，可重试', (tester) async {
    final backend = DemoBackend()..permissions.result = false;
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();

    // 拒绝后：无已授权标记，下一步仍禁用，按钮可重试。
    expect(find.text('麦克风已授权'), findsNothing);
    expect(
      tester.widget<prism.FilledButton>(find.byKey(const Key('onboarding-next'))).onPressed,
      isNull,
    );
    expect(find.byKey(const Key('request-mic')), findsOneWidget);

    // 权限恢复后重试可通过。
    backend.permissions.result = true;
    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();
    expect(find.text('麦克风已授权'), findsAtLeastNWidgets(1));
    expect(
      tester.widget<prism.FilledButton>(find.byKey(const Key('onboarding-next'))).onPressed,
      isNotNull,
    );
  });

  testWidgets('通知权限行：单独申请不影响麦克风门控', (tester) async {
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();

    // 只点通知行（不点麦克风）。
    await tester.tap(find.byKey(const Key('request-notif')));
    await tester.pumpAndSettle();

    expect(backend.permissions.requestedNotifications, isTrue);
    expect(backend.permissions.requestedMicrophone, isFalse, reason: '通知行不应连带申请麦克风');
    // granted 态文案两行共用「麦克风已授权」：授权后出现两处（麦克风行未授权仍是按钮）。
    expect(find.text('麦克风已授权'), findsOneWidget);
    // 麦克风未授权 → 下一步仍禁用。
    expect(
      tester.widget<prism.FilledButton>(find.byKey(const Key('onboarding-next'))).onPressed,
      isNull,
    );
  });

  testWidgets('底部「上一步」回到上一步', (tester) async {
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('上一步'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onboarding-next')), findsOneWidget);
    expect(find.text('上一步'), findsNothing);
  });

  testWidgets('已完成引导时直接进入主界面', (tester) async {
    final backend = await onboardedBackend();
    await pumpApp(tester, backend);
    expect(find.text('隐私说明'), findsNothing);
    expect(find.text('监听中'), findsWidgets); // 状态胶囊 + 状态卡（demo 常驻监听）
  });

  testWidgets('窄屏（手机）下引导模型页不溢出', (tester) async {
    setWindowSize(tester, const Size(390, 844));
    final backend = DemoBackend();
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(Key('tier-${ModelTier.high.name}')), findsOneWidget);
  });

  testWidgets('英文 + 2 倍字号 + 窄屏：引导三步不溢出（长文案路径）', (tester) async {
    tester.platformDispatcher
      ..localeTestValue = const Locale('en')
      ..localesTestValue = const [Locale('en')]
      ..textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    final backend = DemoBackend();
    await tester.pumpWidget(
      ProviderScope(overrides: backend.overrides, child: const TodayEchoApp()),
    );
    await tester.pumpAndSettle();

    Future<void> goNext() async {
      await tester.scrollUntilVisible(
        find.byKey(const Key('onboarding-next')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
      await tester.pumpAndSettle();
    }

    await goNext(); // → 授权
    await tester.scrollUntilVisible(
      find.byKey(const Key('request-mic')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')).hitTestable().first);
    await tester.pumpAndSettle();
    await goNext(); // → 模型下载
    await tester.pumpAndSettle();
    FlutterError.onError = old;
    expect(errors.map((e) => e.exceptionAsString()), isEmpty);
  });

  testWidgets('模型下载失败：显示原因与重试，且不出现「开始使用」', (tester) async {
    setWindowSize(tester, const Size(1280, 900));
    final backend = DemoBackend(models: _FailingModelManager());
    await pumpApp(tester, backend);
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-mic')).hitTestable().first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')).hitTestable().first);
    await tester.pumpAndSettle();

    await tapVisible(tester, find.byKey(const Key('model-start')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('model-error')), findsOneWidget);
    expect(find.textContaining('网络连接失败'), findsOneWidget);
    expect(find.byKey(const Key('model-retry')), findsOneWidget);
    expect(find.byKey(const Key('onboarding-finish')), findsNothing);
    expect((await backend.settings.load()).onboardingDone, isFalse);
  });
}
