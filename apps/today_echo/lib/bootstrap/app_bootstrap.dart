/// 依赖装配：把各包的真实实现接到 Riverpod provider 上，并启动常驻服务。
///
/// - macOS：录音引擎跑在主 isolate（无前台服务约束），托盘 + 关窗隐藏，
///   登录自启走 echo_platform；磁盘用 df（echo_data）；
/// - Android：录音引擎跑在 flutter_foreground_task 的服务 isolate，
///   主 isolate 持代理控制器；磁盘用 MethodChannel(StatFs)；首次启动把
///   「仅充电时处理」默认为 true（移动设备电量敏感）。
///
/// 可注入点（集成测试 / 验收用）：[dataRootOverride] 指定数据根目录、
/// [initialSettings] 预置设置（跳过引导）、[frameSourceFactory] 替换音频源
/// （用 WavFileFrameSource 喂 WAV）、[enableDesktopShell] 关闭托盘。
library;

import 'dart:async';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:echo_summary/echo_summary.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart' show windowManager;

import '../platform/android/android_disk_space.dart';
import '../platform/android/android_power_state.dart';
import '../platform/desktop/desktop_shell.dart';
import '../platform/desktop/hud_window.dart';
import '../platform/device_probe.dart';
import '../platform/notifications/flutter_local_notifier.dart';
import '../platform/permissions/real_permission_gateway.dart';
import '../services/android/android_recorder_proxy.dart';
import '../services/app_local_state.dart';
import '../services/desktop_recorder_controller.dart';
import '../services/io_text_file_writer.dart';
import '../services/launch_at_login.dart';
import '../services/pipeline_orchestrator.dart';
import '../services/recording_engine.dart';
import '../services/retention_runner.dart';
import '../services/startup_repair.dart';
import '../services/summary_assembly.dart';
import '../services/tiered_speech.dart';
import '../services/triage_service.dart';
import '../ui/playback/just_audio_playback.dart';
import '../ui/providers/providers.dart';

/// 纯函数：首次启动（无任何设置痕迹）时的平台默认值。
///
/// Android 默认「仅充电时处理」= true：移动设备上离线转写耗电明显，
/// 默认只在充电时消化积压；macOS 常供电，保持默认 false。
AppSettings firstLaunchSettings({required bool isAndroid, required AppSettings base}) =>
    isAndroid ? base.copyWith(processOnlyWhenCharging: true) : base;

/// 一次装配的产物：provider overrides 与需要后续接线 / 测试访问的对象。
final class AppAssembly {
  const AppAssembly({
    required this.overrides,
    required this.paths,
    required this.recorder,
    required this.settingsRepository,
    required this.localState,
    this.tray,
    this.hud,
  });

  /// 传给 ProviderScope 的全部 override。
  final List<Override> overrides;

  /// 数据目录。
  final EchoPaths paths;

  /// 录音控制器（装配层自持，供托盘 / 前台服务接线）。
  final RecorderController recorder;

  final SettingsRepository settingsRepository;

  /// 本地状态（跨重启恢复监听标记）。
  final AppLocalState localState;

  /// 桌面托盘控制器（仅 macOS 且未关闭桌面外壳时非 null）。
  final TrayController? tray;

  /// HUD 小窗控制器（仅 macOS 且未关闭桌面外壳时非 null）。
  final HudWindowController? hud;
}

/// 装配器。
final class AppBootstrap {
  /// 创建装配器；全部注入点缺省为 null（生产路径）。
  AppBootstrap({
    this._dataRootOverride,
    this._initialSettings,
    this._frameSourceFactory,
    bool enableDesktopShell = true,
  }) : _enableDesktopShell = enableDesktopShell && Platform.isMacOS;

  final Directory? _dataRootOverride;
  final AppSettings? _initialSettings;
  final AudioFrameSource Function()? _frameSourceFactory;
  final bool _enableDesktopShell;

  /// 执行装配并启动常驻服务（总结调度、触发编排、保留策略、启动修复、托盘）。
  ///
  /// 装配阶段的错误直接抛给调用方（启动失败应当显式暴露）。
  Future<AppAssembly> assemble() async {
    final isAndroid = Platform.isAndroid;

    // ------------------------------------------------------------------
    // 数据目录与数据库（drift 只在主 isolate 使用）
    // ------------------------------------------------------------------
    final paths = _dataRootOverride != null
        ? EchoPaths(_dataRootOverride)
        : await EchoPaths.resolve();
    await paths.ensure();
    final db = EchoDatabase.open(directory: paths.db);
    final recordings = DriftRecordingRepository(db);
    final transcripts = DriftTranscriptRepository(db);
    final summaries = DriftSummaryRepository(db);
    final settingsRepo = DriftSettingsRepository(db);

    // ------------------------------------------------------------------
    // 设置：首次启动默认值（含测试注入的初始设置）
    // ------------------------------------------------------------------
    var settings = await settingsRepo.load();
    final injected = _initialSettings;
    if (injected != null && settings == const AppSettings()) {
      settings = injected;
      await settingsRepo.save(settings);
    } else {
      final marker = File(p.join(paths.root.path, '.first_launch_done'));
      if (!await marker.exists()) {
        final withDefaults = firstLaunchSettings(isAndroid: isAndroid, base: settings);
        if (withDefaults != settings) {
          await settingsRepo.save(withDefaults);
        }
        settings = withDefaults;
        await marker.create(recursive: true);
      }
    }

    // ------------------------------------------------------------------
    // 密钥、通知、磁盘、电源
    // ------------------------------------------------------------------
    final secrets = SecureSecretStore(
      // macOS 不用 Data Protection Keychain：沙箱 App 的常规钥匙串可读写，
      // 且无需配置 keychain-access-groups。
      storage: const FlutterSecureStorage(
        mOptions: MacOsOptions(usesDataProtectionKeychain: false),
      ),
    );
    final notifier = await FlutterLocalNotifier.create() ?? const _NoopNotifier();
    final DiskSpace diskSpace;
    if (isAndroid) {
      diskSpace = MethodChannelDiskSpace();
    } else {
      diskSpace = DfDiskSpace();
    }
    // 桌面常供电，永远满足「仅充电时处理」；Android 走 battery_plus。
    final powerState = isAndroid ? BatteryPowerState() : const AlwaysChargingPowerState();

    // ------------------------------------------------------------------
    // 每日总结：服务 + 调度（跑在常驻的主 isolate，理由见汇报）
    // ------------------------------------------------------------------
    final settingsLoader = settingsRepo.load;
    final summaryService = DailySummaryService(
      recordings: recordings,
      transcripts: transcripts,
      summaries: summaries,
      generator: DynamicSummaryGenerator(loadSettings: settingsLoader, secrets: secrets),
      dataDir: paths.root.path,
      files: const IoTextFileWriter(),
      notifier: notifier,
      publisher: DynamicSummaryPublisher(loadSettings: settingsLoader, secrets: secrets),
      loadSettings: settingsLoader,
      onError: _logError,
    );
    final summaryController = NotifyingSummaryController(inner: summaryService, notifier: notifier);
    final scheduler = SummaryScheduler(
      loadSettings: settingsLoader,
      onTrigger: (day) => summaryService.generateNow(day),
      summaries: summaries,
      onError: _logError,
    );
    await scheduler.start();

    // ------------------------------------------------------------------
    // 模型与后处理（sherpa 各实现内部用 Isolate.run，不阻塞主 isolate）
    // ------------------------------------------------------------------
    final modelManager = SherpaModelManager(
      modelsRoot: paths.models.path,
      device: PlatformDeviceProbe(diskSpace: diskSpace),
    );
    final speech = TieredSpeechEngines(
      modelsRoot: paths.models.path,
      loadTier: modelManager.installedTier,
      loadSettings: settingsLoader,
    );
    final processor = PostProcessor(
      recordings: recordings,
      transcripts: transcripts,
      denoiser: speech.denoiser,
      transcriber: speech.transcriber,
      diarizer: speech.diarizer,
      dataDir: paths.root.path,
      loadSettings: settingsLoader,
      powerState: powerState,
      onError: _logError,
    );

    // ------------------------------------------------------------------
    // 录音控制器（分平台）
    // ------------------------------------------------------------------
    final localState = AppLocalState(p.join(paths.root.path, 'state.json'));
    final vadModelPath = speech.vadModelPath;

    AndroidRecorderConfig androidConfigOf() => AndroidRecorderConfig(
      dataRoot: paths.root.path,
      vadModelPath: vadModelPath,
      silenceTimeoutMinutes: settings.silenceTimeoutMinutes,
      minFreeBytes: settings.minFreeSpaceMb * 1024 * 1024,
    );

    final RecorderController recorder;
    if (isAndroid) {
      recorder = AndroidForegroundRecorderProxy(configProvider: androidConfigOf)..init();
    } else {
      recorder = DesktopRecorderController(
        engineFactory: () => buildRecordingEngine(
          dataRoot: paths.root.path,
          vadModelPath: vadModelPath,
          silenceTimeoutMinutes: settings.silenceTimeoutMinutes,
          minFreeBytes: settings.minFreeSpaceMb * 1024 * 1024,
          recordings: recordings,
          diskSpace: diskSpace,
          sourceOverride: _frameSourceFactory?.call(),
          onError: _logError,
        ),
        onError: _logError,
      );
    }

    // ------------------------------------------------------------------
    // 任务意义三分类：判定环节 + 用户动作 + 到期清理
    // ------------------------------------------------------------------
    // 判定器与总结共用同一条线：每次判定时按当前设置与密钥现组装 ClaudeTriageJudge。
    Future<TriageDecision> judgeSegments({
      required List<String> lines,
      List<String> glossary = const [],
    }) async {
      final currentSettings = await settingsLoader();
      final apiKey = await secrets.read(SecretKeys.llmApiKey);
      if (apiKey == null || apiKey.isEmpty) {
        throw const SummaryException('未配置大模型 API Key，请先在设置中填写');
      }
      final judge = ClaudeTriageJudge(config: buildLlmConfig(currentSettings, apiKey));
      return judge.judge(lines: lines, glossary: glossary);
    }

    final triageRunner = SegmentTriageRunner(
      recordings: recordings,
      transcripts: transcripts,
      judge: judgeSegments,
      loadSettings: settingsLoader,
      onError: _logError,
    );
    final triageActions = RecordingTriageActions(
      recordings: recordings,
      // 设置模型尚无 trashRetentionDays 字段，先用默认 30 天；字段加入后
      // 在这里改为从 settingsLoader 读取。
      onError: _logError,
    );
    final trashPurge = TrashPurgeRunner(recordings: recordings, onError: _logError);

    // ------------------------------------------------------------------
    // 触发编排、保留策略、启动修复
    // ------------------------------------------------------------------
    final orchestrator = PipelineOrchestrator(
      recorder: recorder,
      pipeline: processor.processPending,
      // 后处理（completed 落库）完成后追加任务意义判定；
      // 「仅充电时处理」由后处理门控，判定作为其后续步骤自然跟随。
      followUps: [triageRunner.processCompleted],
      powerState: powerState,
      diskWatchdog: isAndroid
          ? DiskWatchdog(
              diskSpace: diskSpace,
              dataDir: paths.root.path,
              minFreeBytes: () async => (await settingsLoader()).minFreeSpaceMb * 1024 * 1024,
              onBelowThreshold: (freeBytes) async {
                await recorder.stopListening();
                await notifier.show(
                  title: '今日回响',
                  body: '磁盘剩余空间不足（${(freeBytes / 1024 / 1024).round()} MB），已暂停监听',
                );
              },
            )
          : null,
      onError: _logError,
    );
    await orchestrator.start();

    final retention = RetentionRunner(
      cleaner: RetentionCleaner(recordings: recordings, fileDeleter: const _IoFileDeleter()),
      // 「最近删除」到期清理与保留清理同一节奏（启动一次 + 每 24 小时一次）。
      purgeTrash: trashPurge.scanAll,
      loadSettings: settingsLoader,
      onError: _logError,
    );
    unawaited(retention.start());

    // 启动修复：修 raw/ 遗留 WAV 并补录缺记录的片段，随后触发一轮后处理。
    final repairer = StartupRepairer(recordings: recordings, rawDir: paths.raw, onInfo: debugPrint);
    unawaited(repairer.repair().then<void>((_) => processor.processPending()));

    // 监听标记：Android 下次打开 App 时据此自动恢复监听。
    recorder.status.listen((status) {
      final listening =
          status.phase == RecorderPhase.listening || status.phase == RecorderPhase.recording;
      unawaited(localState.writeListeningFlag(listening));
    });

    // Android：上次退出时在监听 → 本次打开 App 自动恢复（Android 14+ 不允许
    // 开机自启麦克风前台服务，这是官方建议的降级方案）。
    if (isAndroid && settings.onboardingDone && await localState.readListeningFlag()) {
      unawaited(recorder.startListening());
    }

    // 设置变化：录音引擎参数变化时重建（或通知服务 isolate 重建）；登录自启同步。
    settingsRepo.watch().listen((next) {
      final engineParamsChanged =
          next.silenceTimeoutMinutes != settings.silenceTimeoutMinutes ||
          next.minFreeSpaceMb != settings.minFreeSpaceMb;
      settings = next;
      if (engineParamsChanged) {
        if (isAndroid) {
          (recorder as AndroidForegroundRecorderProxy).reconfigure();
        } else {
          unawaited((recorder as DesktopRecorderController).rebuildEngine());
        }
      }
      unawaited(applyLaunchAtLogin(next));
    });

    // ------------------------------------------------------------------
    // 桌面外壳（托盘 + 关窗隐藏 + HUD 小窗）
    // ------------------------------------------------------------------
    TrayController? tray;
    HudWindowController? hud;
    if (_enableDesktopShell) {
      await HideOnCloseWindowKeeper().init();
      // HUD 编排：监听开始 → 主窗口收成右上小窗，停止监听 → 还原；
      // 点击 HUD 本体 / 托盘「打开主窗口」也会还原（见 onOpenMainWindow）。
      hud = HudWindowController(shell: const WindowManagerShell(), screenSize: desktopScreenSize);
      hud.attach(recorder);
      tray = TrayController(
        recorder: recorder,
        onOpenMainWindow: () async {
          // 先还原 HUD 形状（未激活时是 no-op），再显示窗口——
          // 窗口隐藏期间开始监听的场景，打开时以还原后的主窗出现。
          await hud?.exitHud();
          await windowManager.show();
        },
        onToggleListening: () async {
          if (recorder.current.phase == RecorderPhase.stopped) {
            await recorder.startListening();
          } else {
            await recorder.stopListening();
          }
        },
        onSummarizeToday: () async {
          final now = DateTime.now();
          try {
            await summaryController.generateNow(DateTime(now.year, now.month, now.day));
          } catch (_) {
            // NotifyingSummaryController 已发通知。
          }
        },
        onQuit: () async {
          await recorder.stopListening();
          // 退出前还原主窗 frame：macOS 的 frameAutosaveName 会记住当前
          // frame，若以 HUD 尺寸退出，下次启动窗口会恢复成小窗。
          await hud?.exitHud();
          await tray?.dispose();
          exit(0);
        },
      );
      await tray.init();
    }

    // ------------------------------------------------------------------
    // Provider overrides
    // ------------------------------------------------------------------
    final overrides = <Override>[
      recorderControllerProvider.overrideWithValue(recorder),
      pipelineControllerProvider.overrideWithValue(processor),
      summaryControllerProvider.overrideWithValue(summaryController),
      recordingRepositoryProvider.overrideWithValue(recordings),
      transcriptRepositoryProvider.overrideWithValue(transcripts),
      summaryRepositoryProvider.overrideWithValue(summaries),
      settingsRepositoryProvider.overrideWithValue(settingsRepo),
      secretStoreProvider.overrideWithValue(secrets),
      modelManagerProvider.overrideWithValue(modelManager),
      permissionGatewayProvider.overrideWithValue(const RealPermissionGateway()),
      audioPlaybackFactoryProvider.overrideWithValue(JustAudioPlayback.new),
      triageActionsProvider.overrideWithValue(triageActions),
      // HUD 控制器只传类型给 UI 层判空；激活状态经 hudActiveProvider 流出。
      if (hud != null) hudWindowControllerProvider.overrideWithValue(hud),
    ];

    return AppAssembly(
      overrides: overrides,
      paths: paths,
      recorder: recorder,
      settingsRepository: settingsRepo,
      localState: localState,
      tray: tray,
      hud: hud,
    );
  }

  void _logError(Object error, StackTrace stackTrace) {
    debugPrint('今日回响后台错误：$error\n$stackTrace');
  }
}

/// 无通知环境（不支持的平台 / 部分测试）的占位 [Notifier]。
final class _NoopNotifier implements Notifier {
  const _NoopNotifier();

  @override
  Future<void> show({required String title, required String body, String? payload}) async {}
}

/// [FileDeleter] 的文件系统实现。
final class _IoFileDeleter implements FileDeleter {
  const _IoFileDeleter();

  @override
  Future<void> delete(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
