/// macOS 真实启动冒烟集成测试。
///
/// 以注入方式启动完整 App（真实 bootstrap：drift 数据库、真实模型目录、
/// 托盘初始化），跳过引导；用 WavFileFrameSource（`say` + `afconvert` 生成的
/// 语音 WAV）驱动真实 VAD 触发一段录音，验证片段出现在今日时间轴。
///
/// 运行：`flutter test integration_test -d macos`
/// 模型目录软链到主仓库 packages/echo_speech/.models/（避免重新下载）。
library;

import 'dart:io';

import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:today_echo/run_app.dart';
import 'package:today_echo/ui/hud_window_root.dart';
import 'package:today_echo/ui/providers/providers.dart';

/// 语音模型目录（模型文件不进库）：从当前工作目录相对推导检出根下的
/// `packages/echo_speech/.models/`（主仓与 worktree 检出目录结构同构，
/// 运行目录为 `apps/today_echo`，向上三级即检出根），找不到直接失败。
String _resolveModelsDir() {
  final candidates = [
    '${Directory.current.path}/../../../packages/echo_speech/.models',
  ];
  for (final dir in candidates) {
    if (Directory(dir).existsSync()) return dir;
  }
  fail('找不到语音模型目录，已尝试：$candidates');
}

Future<File> _makeSpeechWav(Directory dir) async {
  final aiff = File('${dir.path}/speech.aiff');
  final wav = File('${dir.path}/speech.wav');
  final say = await Process.run('say', ['-o', aiff.path, '今天的项目会议记录。我们在讨论第二个季度的发布计划。']);
  expect(say.exitCode, 0, reason: 'say 失败：${say.stderr}');
  final convert = await Process.run('afconvert', [
    '-f',
    'WAVE',
    '-d',
    'LEI16@16000',
    '-c',
    '1',
    aiff.path,
    wav.path,
  ]);
  expect(convert.exitCode, 0, reason: 'afconvert 失败：${convert.stderr}');
  return wav;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // 实时帧策略：真实 App 循环驱动（插件事件、托盘等）。
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('真实启动：装配完整 → 开启监听 → WAV 驱动出录音片段', (tester) async {
    final tempDir = await Directory.systemTemp.createTemp('echo_smoke');

    // 数据目录内软链模型目录，SherpaModelManager 认为模型已就绪。
    Link('${tempDir.path}/models').createSync(_resolveModelsDir());
    final wav = await _makeSpeechWav(tempDir);

    final assembly = await runTodayEchoApp(
      dataRootOverride: tempDir,
      initialSettings: const AppSettings(onboardingDone: true),
      frameSourceFactory: () => WavFileFrameSource(wav.path, realtime: true),
      enableDesktopShell: true,
      // windowing 壳已删模板主窗：测试与 main.dart 同样注入窗口根，主窗
      // 由 Dart WindowController 自建，否则 windowing 轨道下无窗可渲染。
      windowingRootBuilder: (child) => EchoWindowingRoot(child: child),
      activateMainWindow: activateMainWindow,
    );
    // fullyLive + windowing 多视图下 pumpAndSettle 会无限等待（帧由引擎自然
    // 驱动、自建窗口不归测试绑定管）：用真实时间等首帧与装配完成。
    await Future<void>.delayed(const Duration(seconds: 2));

    // windowing 自建窗口不挂在测试绑定的元素树上，finder / tester.element
    // 不可用：断言全部走装配返回值，provider 访问用同一组 override 构建
    // 的第二个容器（override 均为 overrideWithValue，读到同一批实例）。
    expect(assembly, isNotNull);
    final container = ProviderContainer(overrides: assembly!.overrides);
    addTearDown(container.dispose);

    // 1. 引导已跳过（initialSettings 生效）；UI 层断言由组件测试覆盖。
    expect((await assembly.settingsRepository.load()).onboardingDone, isTrue);

    // 2. 全部契约 provider 都被 override（装配完整性）。
    expect(container.read(recorderControllerProvider), isA<RecorderController>());
    expect(container.read(pipelineControllerProvider), isA<PipelineController>());
    expect(container.read(summaryControllerProvider), isA<SummaryController>());
    expect(container.read(recordingRepositoryProvider), isA<RecordingRepository>());
    expect(container.read(transcriptRepositoryProvider), isA<TranscriptRepository>());
    expect(container.read(summaryRepositoryProvider), isA<SummaryRepository>());
    expect(container.read(settingsRepositoryProvider), isA<SettingsRepository>());
    expect(container.read(secretStoreProvider), isA<SecretStore>());
    expect(container.read(modelManagerProvider), isA<ModelManager>());
    expect(container.read(permissionGatewayProvider), isA<PermissionGateway>());
    expect(container.read(audioPlaybackFactoryProvider), isNotNull);
    // 模型目录软链就绪。
    expect(await container.read(modelReadyProvider.future), isTrue);

    // 3. 托盘图标 / 菜单初始化不报错（bootstrap 里 await 完成；这里验证应用存活）。
    expect(tester.takeException(), isNull);

    // 4. 打开监听：真实引擎 + WavFileFrameSource。windowing 多视图下测试
    // 事件无法路由到自建窗口（tap 不生效），走控制器直驱；按钮点击路径由
    // today_page / recording_status_card 组件测试覆盖。
    await assembly.recorder.startListening();

    // 等待状态从 stopped 进入 listening / recording（WAV 按实时节奏推送，
    // Silero VAD 触发 + 0.5s 防抖后进入录音）。
    final reachedRecording = await _waitFor(
      container,
      (RecorderStatus s) => s.phase == RecorderPhase.recording,
      timeout: const Duration(seconds: 30),
    );
    expect(reachedRecording, isTrue, reason: 'WAV 播放期间应触发录音');

    // WAV 播完 → 输入流结束 → 片段收尾、状态回到 stopped。
    await _waitFor(
      container,
      (RecorderStatus s) => s.phase == RecorderPhase.stopped,
      timeout: const Duration(seconds: 60),
    );

    // 5. 今日时间轴出现该片段（数据库有记录且日期为今天）。
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final recordings = await container.read(recordingRepositoryProvider).byDay(today);
    expect(recordings, isNotEmpty, reason: '今日时间轴应出现录音片段');
    expect(recordings.first.duration, greaterThan(Duration.zero));
    expect(File(recordings.first.rawPath).existsSync(), isTrue);
  });
}

/// 轮询录音状态直到满足条件或超时。
Future<bool> _waitFor(
  ProviderContainer container,
  bool Function(RecorderStatus) predicate, {
  required Duration timeout,
}) async {
  final deadline = DateTime.now().add(timeout);
  if (predicate(container.read(recorderControllerProvider).current)) {
    return true;
  }
  while (DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (predicate(container.read(recorderControllerProvider).current)) {
      return true;
    }
  }
  return false;
}
