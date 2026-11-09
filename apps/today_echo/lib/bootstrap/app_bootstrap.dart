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
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:echo_platform/echo_platform.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:echo_summary/echo_summary.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:window_manager/window_manager.dart' show windowManager;

import '../l10n/app_localizations.dart';
import '../platform/android/android_disk_space.dart';
import '../platform/android/android_power_state.dart';
import '../platform/desktop/desktop_shell.dart';
import '../platform/device_probe.dart';
import '../platform/notifications/flutter_local_notifier.dart';
import '../platform/permissions/real_permission_gateway.dart';
import '../services/android/android_recorder_proxy.dart';
import '../services/app_local_state.dart';
import '../services/config_migration.dart';
import '../services/desktop_recorder_controller.dart';
import '../services/io_text_file_writer.dart';
import '../services/launch_at_login.dart';
import '../services/pipeline_orchestrator.dart';
import '../services/recording_engine.dart';
import '../services/retention_runner.dart';
import '../services/sleep_guard_watcher.dart';
import '../services/startup_repair.dart';
import '../services/storage_location_service.dart';
import '../services/streak_reminder_scheduler.dart';
import '../services/summary_assembly.dart';
import '../services/tiered_speech.dart';
import '../services/triage_service.dart';
import '../ui/hud/hud_window_keeper.dart';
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
    this.lifecycleListener,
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

  /// Android 的主 isolate 生命周期监听（回前台对账用）；其他平台为 null。
  final AppLifecycleListener? lifecycleListener;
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
    final watch = Stopwatch()..start();
    final isAndroid = Platform.isAndroid;

    // ------------------------------------------------------------------
    // 数据目录与数据库（drift 只在主 isolate 使用）
    //
    // 解析优先级：测试注入 override > 指针文件（用户自定义位置）> 默认
    // application support。指针命中且带 bookmark（macOS 沙盒）时先解析
    // bookmark 恢复对该目录的访问权，失败降级为路径直读（Debug 非沙盒
    // 下本就无需授权）。
    // ------------------------------------------------------------------
    final dataRootPointer = await DataRootPointer.locate();
    final pointerEntry = await dataRootPointer.read();
    final paths = await _resolveDataRoot(pointerEntry);
    await paths.ensure();
    echoLog('启动', '数据目录就绪：${paths.root.path}');
    final db = EchoDatabase.open(directory: paths.db);
    final configStore = DriftConfigStore(db);
    final recordings = DriftRecordingRepository(db);
    final transcripts = DriftTranscriptRepository(db);
    final summaries = DriftSummaryRepository(db);
    final settingsRepo = DriftSettingsRepository(db);
    final localState = AppLocalState(configStore);

    // ------------------------------------------------------------------
    // 旧版配置一次性迁移：系统钥匙串与数据目录小文件 → SQLite
    // ------------------------------------------------------------------
    await LegacyConfigImporter(
      config: configStore,
      legacySecrets: _LegacyKeychainSecrets(
        // 与旧版 SecureSecretStore 相同的 macOS 选项（不用 Data Protection
        // Keychain），保证迁移能读到历史条目；迁移后不再使用钥匙串。
        const FlutterSecureStorage(mOptions: MacOsOptions(usesDataProtectionKeychain: false)),
      ),
      dataRoot: paths.root,
      modelsRoot: paths.models,
      onError: _logError,
    ).run();

    // ------------------------------------------------------------------
    // 库内路径对齐：数据根迁移/切换「重启生效」后，把 recordings 与
    // summaries 里仍指向旧数据根的绝对路径改写到当前根。幂等：已在当前
    // 根下的跳过，目标文件缺失的保持原值（交由读侧人话报错）。
    // ------------------------------------------------------------------
    await StoragePathRealigner(
      recordings: recordings,
      summaries: summaries,
      currentRoot: paths.root.path,
      fileExists: (path) => File(path).existsSync(),
    ).run();

    // ------------------------------------------------------------------
    // 设置：首次启动默认值（含测试注入的初始设置）
    // ------------------------------------------------------------------
    var settings = await settingsRepo.load();
    final injected = _initialSettings;
    if (injected != null && settings == const AppSettings()) {
      settings = injected;
      await settingsRepo.save(settings);
      echoLog('启动', '设置加载完成（注入初始设置）');
    } else if (!await localState.readFirstLaunchDone()) {
      final withDefaults = firstLaunchSettings(isAndroid: isAndroid, base: settings);
      if (withDefaults != settings) {
        await settingsRepo.save(withDefaults);
      }
      settings = withDefaults;
      await localState.writeFirstLaunchDone(true);
      echoLog('启动', '设置加载完成（首次启动，写入平台默认值）');
    } else {
      echoLog('启动', '设置加载完成');
    }

    // ------------------------------------------------------------------
    // 密钥、通知、磁盘、电源
    // ------------------------------------------------------------------
    // 密钥已统一存 SQLite（secret.* 键），不再走系统钥匙串。
    final secrets = SqliteSecretStore(configStore);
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
    // 总结只在用户点击时发生（产品红线）：这里不再启动每日定时总结。
    // SummaryScheduler 保留给将来「提醒我总结」的本地通知，但绝不自动调用模型。

    // 周总结「本周回响」：与日总结并列，输入是本周各天的日总结 markdown，
    // 同样只在用户点击时生成；独立 provider，不进 SummaryController 契约。
    final weeklySummaryService = WeeklySummaryService(
      dailySummaries: summaries,
      weeklySummaries: DriftWeeklySummaryRepository(db),
      generator: DynamicSummaryGenerator(loadSettings: settingsLoader, secrets: secrets),
      dataDir: paths.root.path,
      files: const IoTextFileWriter(),
      notifier: notifier,
      publisher: DynamicSummaryPublisher(loadSettings: settingsLoader, secrets: secrets),
      loadSettings: settingsLoader,
      onError: _logError,
    );

    // ------------------------------------------------------------------
    // 当晚无录音温和提醒（21:30 检查一次，可关）：本地通知，不出文字。
    // 通知文案走 l10n：装配层没有 BuildContext，按设置解析 locale 后
    // 直接 lookupAppLocalizations（与 App.materialApp 的 locale 口径一致）。
    // ------------------------------------------------------------------
    Locale locale() => settings.followSystemLocale
        ? PlatformDispatcher.instance.locale
        : Locale(settings.languageTag);
    final reminderL10n = lookupAppLocalizations(locale());
    final streakReminder = StreakReminderScheduler(
      loadSettings: settingsLoader,
      recordings: recordings,
      notifier: notifier,
      reminderTitle: reminderL10n.streakReminderTitle,
      reminderBody: reminderL10n.streakReminderBody,
      onError: _logError,
    );
    unawaited(streakReminder.start());

    // ------------------------------------------------------------------
    // 模型与后处理（sherpa 各实现内部用 Isolate.run，不阻塞主 isolate）
    // ------------------------------------------------------------------
    final modelManager = SherpaModelManager(
      modelsRoot: paths.models.path,
      device: PlatformDeviceProbe(diskSpace: diskSpace),
      config: configStore,
    );
    final speech = TieredSpeechEngines(
      modelsRoot: paths.models.path,
      loadTier: modelManager.installedTier,
      loadSettings: settingsLoader,
      loadSecret: secrets.read,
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
    final vadModelPath = speech.vadModelPath;
    // 实时字幕模型根目录：引擎装配时检查四个文件是否齐全，齐全才启用实时字幕。
    // 实时字幕模型根目录：引擎装配时按选用型号检查文件是否齐全，齐全才启用
    // 实时字幕。选用型号存 SQLite（model.live_asr），引擎重建时现读——
    // 模型页改选后重开监听 / 改设置即生效。
    final liveAsrModelRoot = paths.models.path;
    Future<String?> liveAsrOptionIdOf() => configStore.read(ConfigKeys.liveAsrModel);

    Future<AndroidRecorderConfig> androidConfigOf() async => AndroidRecorderConfig(
      dataRoot: paths.root.path,
      vadModelPath: vadModelPath,
      liveAsrModelRoot: liveAsrModelRoot,
      liveAsrSource: settings.liveAsrSource,
      asrBaseUrl: settings.asrBaseUrl,
      liveAsrOptionId: await liveAsrOptionIdOf(),
      liveAsrTier: await modelManager.installedTier(),
      liveAsrGlossary: settings.glossary,
      silenceTimeoutMinutes: settings.silenceTimeoutMinutes,
      minFreeBytes: settings.minFreeSpaceMb * 1024 * 1024,
    );

    final RecorderController recorder;
    if (isAndroid) {
      recorder = AndroidForegroundRecorderProxy(configProvider: androidConfigOf)..init();
    } else {
      recorder = DesktopRecorderController(
        engineFactory: () async => buildRecordingEngine(
          dataRoot: paths.root.path,
          vadModelPath: vadModelPath,
          liveAsrModelRoot: liveAsrModelRoot,
          liveAsrSource: settings.liveAsrSource,
          asrBaseUrl: settings.asrBaseUrl,
          liveAsrOptionId: await liveAsrOptionIdOf(),
          // 伪流式实时字幕复用当前已装档位的离线识别模型；术语表在其上作热词。
          liveAsrTier: await modelManager.installedTier(),
          liveAsrGlossary: settings.glossary,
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
    // 数据存储位置：设置页可改数据根（校验 / 迁移 / 写指针）。
    // 迁移不关库（drift close 在流监听暂停时会活锁，见服务头注释）：
    // 先停录音，再用 VACUUM INTO 对打开中的库做一致性快照到新位置。
    // ------------------------------------------------------------------
    final storageLocationService = StorageLocationService(
      currentRoot: paths.root,
      pointer: dataRootPointer,
      stopListening: recorder.stopListening,
      snapshotDatabase: (targetDbPath) => db.customStatement('VACUUM INTO ?', [targetDbPath]),
      createBookmark: SecurityBookmarks.save,
    );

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
      trashDays: () => settings.trashRetentionDays,
      onError: _logError,
    );
    final triageActions = RecordingTriageActions(
      recordings: recordings,
      // 「最近删除」保留天数从当前设置读取（1–90 天，默认 30）。
      trashDays: () => settings.trashRetentionDays,
      onError: _logError,
    );
    final trashPurge = TrashPurgeRunner(recordings: recordings, onError: _logError);

    // ------------------------------------------------------------------
    // 触发编排、保留策略、启动修复
    // ------------------------------------------------------------------
    // 磁盘不足触发过暂停：空间恢复后自动继续监听（桌面端引擎自己会暂停，
    // Android 由主 isolate 停止，两者都用这个标记判断「值得恢复」）。
    var pausedForDisk = false;
    final orchestrator = PipelineOrchestrator(
      recorder: recorder,
      pipeline: processor.processPending,
      // 后处理（completed 落库）完成后追加任务意义判定；
      // 「仅充电时处理」由后处理门控，判定作为其后续步骤自然跟随。
      followUps: [triageRunner.processCompleted],
      powerState: powerState,
      diskWatchdog: DiskWatchdog(
        diskSpace: diskSpace,
        dataDir: paths.root.path,
        minFreeBytes: () async => (await settingsLoader()).minFreeSpaceMb * 1024 * 1024,
        onBelowThreshold: (freeBytes) async {
          pausedForDisk = true;
          echoLog('录音', '磁盘剩余空间不足（${(freeBytes / 1024 / 1024).round()} MB），暂停监听');
          if (isAndroid) {
            await recorder.stopListening();
          }
          // 桌面端由引擎在开新片段前自行暂停，这里只负责通知。
          await notifier.show(
            title: '今日回响',
            body: '磁盘剩余空间不足（${(freeBytes / 1024 / 1024).round()} MB），已暂停监听',
          );
        },
        // 空间恢复后自动继续监听：兑现「清理空间后会自动恢复」的承诺。
        onRecovered: (freeBytes) async {
          if (!pausedForDisk) {
            return;
          }
          pausedForDisk = false;
          echoLog('录音', '磁盘空间已恢复，自动继续监听');
          await recorder.startListening();
        },
      ),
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
    // Android 前台服务可能正在写盘：跳过最近 2 秒内仍有写入的文件。
    final repairer = StartupRepairer(
      recordings: recordings,
      rawDir: paths.raw,
      onInfo: (message) => echoLog('启动', message),
      minAge: isAndroid ? const Duration(seconds: 2) : Duration.zero,
    );
    unawaited(
      repairer.repair().then<void>((repaired) async {
        if (repaired > 0) {
          echoLog('启动', '启动修复完成：补录 $repaired 条遗留片段');
        }
        await processor.processPending();
      }),
    );

    // 监听标记：跨重启记住「用户上次是否在监听」。
    // 用户主动停止才写 false；暂停（磁盘/权限/模型）不算主动停止，重启后仍恢复。
    recorder.status.listen((status) {
      switch (status.phase) {
        case RecorderPhase.listening:
        case RecorderPhase.recording:
          unawaited(localState.writeListeningFlag(true));
        case RecorderPhase.stopped:
          unawaited(localState.writeListeningFlag(false));
        case RecorderPhase.paused:
          break;
      }
    });

    // macOS：产品承诺「常驻自动听」，同样按上次意图恢复；首次安装完成引导后
    // 由引导页显式开始监听。用户主动停止过（标记 false）就不自作主张。
    final restoreListening = settings.onboardingDone && await localState.readListeningFlag();
    if (restoreListening) {
      echoLog('启动', '恢复监听（上次退出时在监听）');
      unawaited(recorder.startListening());
    } else {
      echoLog('启动', '不恢复监听（${settings.onboardingDone ? '上次主动停止' : '引导未完成'}）');
    }

    // Android 运行期对账：服务 isolate 只写 WAV、不落库；主 isolate 在每次
    // 片段收尾（状态回到 listening）与 App 回前台时补录并触发后处理。
    AppLifecycleListener? lifecycleListener;
    void reconcileAndroidRecordings() {
      if (!isAndroid) {
        return;
      }
      unawaited(
        repairer.repair().then<void>((repaired) async {
          if (repaired > 0) {
            echoLog('启动', 'Android 对账补录 $repaired 条片段');
            await processor.processPending();
          }
        }),
      );
    }

    if (isAndroid) {
      recorder.status.listen((status) {
        if (status.phase == RecorderPhase.listening) {
          reconcileAndroidRecordings();
        }
      });
      lifecycleListener = AppLifecycleListener(onResume: reconcileAndroidRecordings);
    }

    // 录音时阻止系统空闲休眠（产品承诺：只阻止空闲休眠，屏幕照常熄灭）。
    // macOS 走 IOPMAssertion；其他平台是 Noop。
    final sleepGuard = SleepGuardWatcher(createSleepGuard(), onError: _logError);
    unawaited(sleepGuard.observe(recorder.current));
    recorder.status.listen((status) => unawaited(sleepGuard.observe(status)));

    // 设置变化：录音引擎参数变化时重建（或通知服务 isolate 重建）；登录自启同步。
    settingsRepo.watch().listen((next) {
      final engineParamsChanged =
          next.silenceTimeoutMinutes != settings.silenceTimeoutMinutes ||
          next.minFreeSpaceMb != settings.minFreeSpaceMb ||
          next.liveAsrSource != settings.liveAsrSource ||
          next.asrBaseUrl != settings.asrBaseUrl;
      settings = next;
      if (engineParamsChanged) {
        echoLog('配置', '录音引擎参数变化，重建录音引擎');
        if (isAndroid) {
          (recorder as AndroidForegroundRecorderProxy).reconfigure();
        } else {
          unawaited((recorder as DesktopRecorderController).rebuildEngine());
        }
      }
      unawaited(applyLaunchAtLogin(next));
    });
    // 登录自启不依赖 watch 的初值语义：装配完成后显式应用一次（幂等）。
    unawaited(applyLaunchAtLogin(settings));

    // ------------------------------------------------------------------
    // 桌面外壳（托盘 + 关窗隐藏）
    // ------------------------------------------------------------------
    TrayController? tray;
    if (_enableDesktopShell) {
      // 模板主窗 + window_manager：关窗隐藏驻留托盘（HideOnCloseWindowKeeper）。
      await HideOnCloseWindowKeeper().init();
      tray = TrayController(
        recorder: recorder,
        onOpenMainWindow: windowManager.show,
        onToggleListening: () async {
          final phase = recorder.current.phase;
          // 暂停态点菜单也应是「继续听」，而不是先停一次再点一次。
          if (phase == RecorderPhase.stopped || phase == RecorderPhase.paused) {
            await recorder.startListening();
          } else {
            await recorder.stopListening();
          }
        },
        onStopRecording: () async {
          echoLog('录音', '用户点击托盘「停止录音」，结束当前片段');
          await recorder.finishSegment();
        },
        onSummarizeToday: () async {
          echoLog('总结', '用户点击托盘「总结今天」');
          final now = DateTime.now();
          try {
            await summaryController.generateNow(DateTime(now.year, now.month, now.day));
          } catch (_) {
            // NotifyingSummaryController 已发通知。
          }
        },
        onQuit: () async {
          await recorder.stopListening();
          await tray?.dispose();
          exit(0);
        },
      );
      await tray.init();
      // HUD 独立小窗守护（desktop_multi_window 子窗）：随录音状态
      // show/hide，主窗经窗口通道推送状态/电平/转写/主色调。
      final hudKeeper = HudWindowKeeper(
        recorder: recorder,
        settingsStream: settingsRepo.watch(),
        initialSettings: settings,
        onRestoreMain: windowManager.show,
      );
      await hudKeeper.init();
    }

    // ------------------------------------------------------------------
    // Provider overrides
    // ------------------------------------------------------------------
    final overrides = <Override>[
      recorderControllerProvider.overrideWithValue(recorder),
      pipelineControllerProvider.overrideWithValue(processor),
      summaryControllerProvider.overrideWithValue(summaryController),
      weeklySummaryGenerateProvider.overrideWithValue(weeklySummaryService.generateWeek),
      weeklySummaryRepositoryProvider.overrideWithValue(DriftWeeklySummaryRepository(db)),
      recordingRepositoryProvider.overrideWithValue(recordings),
      transcriptRepositoryProvider.overrideWithValue(transcripts),
      summaryRepositoryProvider.overrideWithValue(summaries),
      settingsRepositoryProvider.overrideWithValue(settingsRepo),
      secretStoreProvider.overrideWithValue(secrets),
      modelManagerProvider.overrideWithValue(modelManager),
      permissionGatewayProvider.overrideWithValue(const RealPermissionGateway()),
      audioPlaybackFactoryProvider.overrideWithValue(JustAudioPlayback.new),
      triageActionsProvider.overrideWithValue(triageActions),
      triageReprocessProvider.overrideWithValue(triageRunner.processCompleted),
      retranscribeProvider.overrideWithValue(processor.retranscribe),
      storageLocationServiceProvider.overrideWithValue(storageLocationService),
    ];

    echoLog('启动', '装配完成（总耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）');
    return AppAssembly(
      overrides: overrides,
      paths: paths,
      recorder: recorder,
      settingsRepository: settingsRepo,
      localState: localState,
      tray: tray,
      lifecycleListener: lifecycleListener,
    );
  }

  void _logError(Object error, StackTrace stackTrace) {
    echoLogError('后台错误', '后台任务异常', error, stackTrace);
  }

  /// 按指针文件解析数据根（优先级：测试注入 override > 指针 > 默认）。
  ///
  /// 指针命中时若带 bookmark（macOS 沙盒）先解析恢复访问权；解析失败
  /// 降级为路径直读（Debug 非沙盒下本就无需授权）。
  Future<EchoPaths> _resolveDataRoot(DataRootPointerEntry? pointerEntry) async {
    if (_dataRootOverride != null) {
      return EchoPaths(_dataRootOverride);
    }
    if (pointerEntry == null) {
      return EchoPaths.resolve();
    }
    var resolvedPath = pointerEntry.path;
    final bookmark = pointerEntry.bookmark;
    if (bookmark != null) {
      final restored = await SecurityBookmarks.resolve(bookmark);
      if (restored != null) {
        resolvedPath = restored;
      }
    }
    echoLog('启动', '使用自定义数据根：$resolvedPath');
    return EchoPaths(Directory(resolvedPath));
  }
}

/// 无通知环境（不支持的平台 / 部分测试）的占位 [Notifier]。
final class _NoopNotifier implements Notifier {
  const _NoopNotifier();

  @override
  Future<void> show({required String title, required String body, String? payload}) async {}
}

/// 旧版系统钥匙串的读取封装，只在一次性配置迁移里使用。
///
/// 迁移完成后新密钥一律走 SQLite（`SqliteSecretStore`）；本类保留是为了
/// 能读到历史版本写进钥匙串的条目并清理它们。`flutter_secure_storage`
/// 依赖因此暂时留在 app 的 pubspec，下个版本（确认无旧安装需迁移后）可移除。
final class _LegacyKeychainSecrets implements SecretStore {
  const _LegacyKeychainSecrets(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String? value) async {
    if (value == null) {
      await _storage.delete(key: key);
    } else {
      await _storage.write(key: key, value: value);
    }
  }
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
