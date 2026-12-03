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

import 'package:device_info_plus/device_info_plus.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:echo_platform/echo_platform.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:echo_summary/echo_summary.dart';
import 'package:echo_update/echo_update.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:record/record.dart' show InputDevice;

import '../l10n/app_localizations.dart';
import '../platform/android/android_disk_space.dart';
import '../platform/android/android_power_state.dart';
import '../platform/desktop/desktop_shell.dart';
import '../platform/device_probe.dart';
import '../platform/notifications/flutter_local_notifier.dart';
import '../platform/permissions/real_permission_gateway.dart';
import '../platform/update_installer.dart';
import '../services/android/android_recorder_proxy.dart';
import '../services/app_local_state.dart';
import '../services/app_logging.dart';
import '../services/app_version.dart';
import '../services/config_migration.dart';
import '../services/crash_report/crash_archive.dart';
import '../services/crash_report/crash_capture.dart';
import '../services/crash_report/crash_context.dart';
import '../services/crash_report/external_url_opener.dart';
import '../services/crash_report/github_crash_issue_client.dart';
import '../services/crash_report/native_crash_scanner.dart';
import '../services/crash_report/run_marker.dart';
import '../services/desktop_recorder_controller.dart';
import '../services/io_text_file_writer.dart';
import '../services/launch_at_login.dart';
import '../services/logging_settings.dart';
import '../services/native_log_bridge.dart';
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
import '../services/ui_prefs.dart';
import '../ui/hud/hud_window_keeper.dart';
import '../ui/playback/just_audio_playback.dart';
import '../ui/providers/logging_settings_provider.dart';
import '../ui/providers/providers.dart';
import '../ui/providers/ui_prefs_provider.dart';

/// 纯函数：首次启动（无任何设置痕迹）时的平台默认值。
///
/// Android 默认「仅充电时处理」= true：移动设备上离线转写耗电明显，
/// 默认只在充电时消化积压；macOS 常供电，保持默认 false。
AppSettings firstLaunchSettings({required bool isAndroid, required AppSettings base}) =>
    isAndroid ? base.copyWith(processOnlyWhenCharging: true) : base;

/// 录音状态 → 「上次在监听」标记要写入的值；null 表示保持原值。
///
/// 只有用户主动停止（stopped）才写 false；paused（磁盘不足、音频输入中断、
/// 权限/模型问题）不代表用户意图改变，重启后仍应恢复监听。
bool? listeningFlagForStatus(RecorderStatus status) => switch (status.phase) {
  RecorderPhase.listening || RecorderPhase.recording => true,
  RecorderPhase.stopped => false,
  RecorderPhase.paused => null,
};

/// 设置里的麦克风选择 → record 的 [InputDevice]；空 id 表示系统默认。
///
/// 设备有效性不在这里查（枚举可能失败 / 设备刚好被拔掉）：交给
/// MicFrameSource.start 在启动失败时回退默认。
InputDevice? inputDeviceOf(AppSettings settings) {
  final id = settings.inputDeviceId.trim();
  if (id.isEmpty) return null;
  final label = settings.inputDeviceLabel.trim();
  return InputDevice(id: id, label: label.isEmpty ? id : label);
}

/// 一次装配的产物：provider overrides 与需要后续接线 / 测试访问的对象。
final class AppAssembly {
  const AppAssembly({
    required this.overrides,
    required this.paths,
    required this.recorder,
    required this.settingsRepository,
    required this.localState,
    required this.llmConfigRepository,
    this.tray,
    this.lifecycleListener,
    this.crashCapture,
    this.nativeCrashScanner,
    required this.crashReportStore,
    this.runMarker,
  });

  /// 传给 ProviderScope 的全部 override。
  final List<Override> overrides;

  /// 数据目录。
  final EchoPaths paths;

  /// 录音控制器（装配层自持，供托盘 / 前台服务接线）。
  final RecorderController recorder;

  final SettingsRepository settingsRepository;

  /// LLM 供应商域配置仓储（`config/llm.json`，UI 供应商管理页消费）。
  final LlmConfigRepository llmConfigRepository;

  /// 本地状态（跨重启恢复监听标记）。
  final AppLocalState localState;

  /// 桌面托盘控制器（仅 macOS 且未关闭桌面外壳时非 null）。
  final TrayController? tray;

  /// Android 的主 isolate 生命周期监听（回前台对账用）；其他平台为 null。
  final AppLifecycleListener? lifecycleListener;

  /// Dart / Flutter 层崩溃捕获（run_app 在首帧前安装）。
  final CrashCapture? crashCapture;

  /// 原生崩溃导入器（run_app 在启动提示读取前扫描）。
  final NativeCrashScanner? nativeCrashScanner;

  /// 崩溃报告存储（崩溃提示与异常退出 marker 共用）。
  final CrashReportStore crashReportStore;

  /// 异常退出 marker（仅 macOS 装配；run_app 在首帧前导入并写当前进程）。
  final RunMarker? runMarker;
}

/// 装配器。
final class AppBootstrap {
  /// 创建装配器；全部注入点缺省为 null（生产路径）。
  AppBootstrap({
    this._dataRootOverride,
    this._initialSettings,
    this._frameSourceFactory,
    this._dataRootPointer,
    this._packageInfoLoader,
    this._notifierLoader,
    this._legacyMigration,
    this._bookmarkResolver,
    bool enableDesktopShell = true,
  }) : _enableDesktopShell = enableDesktopShell && Platform.isMacOS;

  final Directory? _dataRootOverride;
  final AppSettings? _initialSettings;
  final AudioFrameSource Function()? _frameSourceFactory;

  /// 可注入点（测试/集成）：数据根指针、版本信息、通知初始化、旧配置迁移
  /// 与 bookmark 解析。生产全部为空，走真实实现。
  final DataRootPointer? _dataRootPointer;
  final Future<PackageInfo> Function()? _packageInfoLoader;
  final Future<Notifier?> Function()? _notifierLoader;
  final Future<void> Function()? _legacyMigration;
  final Future<String?> Function(String bookmark)? _bookmarkResolver;
  final bool _enableDesktopShell;

  /// 执行装配并启动常驻服务（总结调度、触发编排、保留策略、启动修复、托盘）。
  ///
  /// 装配阶段的错误直接抛给调用方（启动失败应当显式暴露）。
  Future<AppAssembly> assemble() async {
    final watch = Stopwatch()..start();
    final isAndroid = Platform.isAndroid;
    final stageWatch = Stopwatch();
    String? stageName;

    void enterStage(String name) {
      stageName = name;
      stageWatch
        ..reset()
        ..start();
      EchoLog.info(EchoTag.startup, '装配阶段：$name…');
    }

    void exitStage([String? extra]) {
      final name = stageName;
      if (name == null) return;
      final suffix = extra == null ? '' : '，$extra';
      EchoLog.info(EchoTag.startup, '装配阶段完成：$name（${stageWatch.elapsedMilliseconds}ms$suffix）');
      stageName = null;
    }

    // ------------------------------------------------------------------
    // 数据目录与数据库（drift 只在主 isolate 使用）
    //
    // 解析优先级：测试注入 override > 指针文件（用户自定义位置）> 默认
    // application support。指针命中且带 bookmark（macOS 沙盒）时先解析
    // bookmark 恢复对该目录的访问权，失败降级为路径直读（Debug 非沙盒
    // 下本就无需授权）。
    // ------------------------------------------------------------------
    enterStage('数据根与日志');
    final dataRootPointer = _dataRootPointer ?? await DataRootPointer.locate();
    final pointerEntry = await dataRootPointer.read();
    EchoLog.debug(
      EchoTag.startup,
      '数据根解析：注入=${_dataRootOverride != null ? '有' : '无'}、'
      '指针=${pointerEntry == null ? '无' : '有'}',
    );
    final paths = await _resolveDataRoot(pointerEntry);
    await paths.ensure();
    // 数据根就绪：Talker 的文件 sink 指到 logs/app.log；原生桥同时拿到
    // 崩溃目录。日志不再经过原生落盘。
    appLogging.attachFile(paths.appLogFile);
    // 日志设置（等级/控制台/AI 解释）在数据库打开前就读：早于所有服务日志。
    final loggingSettingsService = LoggingSettingsService(paths);
    final initialLogging = loggingSettingsService.loadSync(debug: kDebugMode);
    appLogging.setLevel(initialLogging.level);
    appLogging.setConsole(initialLogging.console);
    EchoLog.debug(
      EchoTag.startup,
      '初始日志设置：等级 ${initialLogging.level.name}、控制台 ${initialLogging.console}',
    );
    // 原生信号处理器的落盘目录对齐到 Dart 数据根（默认根两者本来就一致，
    // 自定义数据根时也必须一致，否则 NativeCrashScanner 扫不到）。
    await NativeLogBridge.setCrashDirectory(paths.nativeCrashes.path);
    EchoLog.info(EchoTag.startup, '数据目录就绪（日志写入 logs/app.log）');
    exitStage();
    // 版本与通知初始化放在常驻服务之前：它们失败时装配直接抛给启动兜底页，
    // 不会出现「后台已起、首帧却没出来」的半启动状态。
    enterStage('版本与数据库');
    final pkgInfo = await (_packageInfoLoader ?? PackageInfo.fromPlatform)();
    EchoLog.debug(EchoTag.startup, '应用版本：${pkgInfo.version}（${pkgInfo.buildNumber}）');
    final notifier =
        await (_notifierLoader ?? FlutterLocalNotifier.create)() ?? const _NoopNotifier();
    EchoLog.debug(EchoTag.startup, '通知实现：${notifier.runtimeType}');
    final db = EchoDatabase.open(directory: paths.db);
    EchoLog.debug(EchoTag.startup, '数据库已打开（db/）');
    final configStore = DriftConfigStore(db);
    final recordings = DriftRecordingRepository(db);
    final transcripts = DriftTranscriptRepository(db);
    final summaries = DriftSummaryRepository(db);
    final settingsRepo = DriftSettingsRepository(db);
    final localState = AppLocalState(configStore);
    final llmConfigRepo = LlmConfigRepository(paths);
    final crashReportStore = FileCrashReportStore(paths);
    final reportConfigRepo = ReportConfigRepository(paths);
    // 异常退出 marker 只在 macOS 装配：Android 启动/退出行为不变。
    final runMarker = Platform.isMacOS
        ? RunMarker(
            paths: paths,
            store: crashReportStore,
            appVersion: pkgInfo.version,
            appBuild: pkgInfo.buildNumber,
          )
        : null;
    EchoLog.debug(EchoTag.startup, '仓库与服务对象已创建（异常退出标记=${runMarker == null ? '无' : '有'}）');
    // UI 外观偏好（玻璃档位 / 文字大小）：落 `config/ui_prefs.json`，
    // provider 首次 build 同步读文件（TECH §2.6）。
    final uiPrefsService = UiPrefsService(paths);
    exitStage();

    // ------------------------------------------------------------------
    // 旧版配置一次性迁移：系统钥匙串与数据目录小文件 → SQLite
    // ------------------------------------------------------------------
    enterStage('旧配置迁移');
    final migration = _legacyMigration;
    if (migration != null) {
      EchoLog.debug(EchoTag.startup, '使用注入的旧配置迁移');
      await migration();
    } else {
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
    }
    exitStage();

    // ------------------------------------------------------------------
    // 库内路径对齐：数据根迁移/切换「重启生效」后，把 recordings 与
    // summaries 里仍指向旧数据根的绝对路径改写到当前根。幂等：已在当前
    // 根下的跳过，目标文件缺失的保持原值（交由读侧人话报错）。
    // ------------------------------------------------------------------
    enterStage('库内路径对齐');
    await StoragePathRealigner(
      recordings: recordings,
      summaries: summaries,
      currentRoot: paths.root.path,
      fileExists: (path) => File(path).existsSync(),
    ).run();
    exitStage();

    // ------------------------------------------------------------------
    // 设置：首次启动默认值（含测试注入的初始设置）
    // ------------------------------------------------------------------
    enterStage('设置加载');
    var settings = await settingsRepo.load();
    final injected = _initialSettings;
    if (injected != null && settings == const AppSettings()) {
      settings = injected;
      await settingsRepo.save(settings);
      EchoLog.info(EchoTag.startup, '设置加载完成（注入初始设置）');
    } else if (!await localState.readFirstLaunchDone()) {
      final withDefaults = firstLaunchSettings(isAndroid: isAndroid, base: settings);
      if (withDefaults != settings) {
        await settingsRepo.save(withDefaults);
      }
      settings = withDefaults;
      await localState.writeFirstLaunchDone(true);
      EchoLog.info(EchoTag.startup, '设置加载完成（首次启动，写入平台默认值）');
    } else {
      EchoLog.info(EchoTag.startup, '设置加载完成');
    }
    EchoLog.debug(
      EchoTag.startup,
      '设置摘要：引导完成=${settings.onboardingDone}、静音超时 ${settings.silenceTimeoutMinutes}min、'
      '仅充电处理=${settings.processOnlyWhenCharging}',
    );
    exitStage();

    // ------------------------------------------------------------------
    // 密钥、通知、磁盘、电源
    // ------------------------------------------------------------------
    enterStage('密钥与平台服务');
    // 密钥已统一存 SQLite（secret.* 键），不再走系统钥匙串。
    final secrets = SqliteSecretStore(configStore);
    final DiskSpace diskSpace;
    if (isAndroid) {
      diskSpace = MethodChannelDiskSpace();
    } else {
      diskSpace = DfDiskSpace();
    }
    // 桌面常供电，永远满足「仅充电时处理」；Android 走 battery_plus。
    final powerState = isAndroid ? BatteryPowerState() : const AlwaysChargingPowerState();
    EchoLog.debug(EchoTag.startup, '平台服务：磁盘=${diskSpace.runtimeType}、电源=${powerState.runtimeType}');
    exitStage();

    // ------------------------------------------------------------------
    // 密钥迁移第二段：SQLite 中转表（migrated_secrets）→ config/llm.json。
    //
    // v5 表迁移把旧 secret.* 三键搬进中转表；这里读出后构造初始供应商域
    // 配置（旧 llmApiKey 进一个「已有配置」迁移供应商，asr/飞书密钥进根
    // 字段），落盘后清空中转表。中转表为空（新装/已迁移完）时不动文件。
    // ------------------------------------------------------------------
    enterStage('旧密钥中转到 llm.json');
    await carryOverSecrets(
      carryover: SecretCarryover(db),
      llmConfig: llmConfigRepo,
      settings: settings,
    );
    exitStage();

    // ------------------------------------------------------------------
    // 每日总结：服务 + 调度（跑在常驻的主 isolate，理由见汇报）
    // ------------------------------------------------------------------
    enterStage('总结服务');
    final settingsLoader = settingsRepo.load;
    final summaryService = DailySummaryService(
      recordings: recordings,
      transcripts: transcripts,
      summaries: summaries,
      generator: DynamicSummaryGenerator(llmConfig: llmConfigRepo),
      dataDir: paths.root.path,
      files: const IoTextFileWriter(),
      notifier: notifier,
      publisher: DynamicSummaryPublisher(loadSettings: settingsLoader, llmConfig: llmConfigRepo),
      loadSettings: settingsLoader,
      onError: _logError,
    );
    final summaryController = NotifyingSummaryController(inner: summaryService, notifier: notifier);
    // 总结只在用户点击时发生（产品红线）：没有定时总结调度。

    // 周总结「本周回响」：与日总结并列，输入是本周各天的日总结 markdown，
    // 同样只在用户点击时生成；独立 provider，不进 SummaryController 契约。
    final weeklySummaryService = WeeklySummaryService(
      dailySummaries: summaries,
      weeklySummaries: DriftWeeklySummaryRepository(db),
      generator: DynamicSummaryGenerator(llmConfig: llmConfigRepo),
      dataDir: paths.root.path,
      files: const IoTextFileWriter(),
      notifier: notifier,
      publisher: DynamicSummaryPublisher(loadSettings: settingsLoader, llmConfig: llmConfigRepo),
      loadSettings: settingsLoader,
      onError: _logError,
    );
    exitStage();

    // ------------------------------------------------------------------
    // 当晚无录音温和提醒（21:30 检查一次，可关）：本地通知，不出文字。
    // 通知文案走 l10n：装配层没有 BuildContext，按设置解析 locale 后
    // 直接 lookupAppLocalizations（与 App.materialApp 的 locale 口径一致）。
    // ------------------------------------------------------------------
    enterStage('当晚提醒');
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
    exitStage();

    // ------------------------------------------------------------------
    // 模型与后处理（sherpa 各实现内部用 Isolate.run，不阻塞主 isolate）
    // ------------------------------------------------------------------
    enterStage('模型与后处理');
    final deviceProbe = PlatformDeviceProbe(diskSpace: diskSpace);
    final modelManager = SherpaModelManager(
      modelsRoot: paths.models.path,
      device: deviceProbe,
      config: configStore,
    );
    // 老用户迁移：已完成引导、已装档位且从未手动选过实时字幕型号时，补一次
    // 免下载的伪流式默认；已选型号 / 用户主动删除过（touched）都不会覆盖。
    if (settings.onboardingDone) {
      try {
        await modelManager.ensureLiveAsrDefault();
        EchoLog.debug(EchoTag.startup, '实时字幕默认型号检查完成');
      } catch (error, stackTrace) {
        EchoLog.warning(EchoTag.startup, '补写实时字幕默认型号失败，继续启动（${error.runtimeType}）');
        _logError(error, stackTrace);
      }
    }
    final speech = TieredSpeechEngines(
      modelsRoot: paths.models.path,
      loadTier: modelManager.installedTier,
      loadSettings: settingsLoader,
      loadSecret: secrets.read,
      loadLlmConfig: llmConfigRepo.load,
      loadAvailableMemory: deviceProbe.availableMemoryBytes,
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
    exitStage();

    // ------------------------------------------------------------------
    // 录音控制器（分平台）
    // ------------------------------------------------------------------
    enterStage('录音控制器');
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
      inputDeviceId: settings.inputDeviceId,
      inputDeviceLabel: settings.inputDeviceLabel,
      logLevel: EchoLog.level,
      silenceTimeoutMinutes: settings.silenceTimeoutMinutes,
      minFreeBytes: settings.minFreeSpaceMb * 1024 * 1024,
    );

    final RecorderController recorder;
    if (isAndroid) {
      EchoLog.info(EchoTag.startup, '录音控制器：Android 前台服务代理（服务 isolate 录音）');
      recorder = AndroidForegroundRecorderProxy(configProvider: androidConfigOf)..init();
    } else {
      EchoLog.info(EchoTag.startup, '录音控制器：桌面主 isolate 直跑录音引擎');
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
          inputDevice: inputDeviceOf(settings),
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
    exitStage();

    // ------------------------------------------------------------------
    // 数据存储位置：设置页可改数据根（校验 / 迁移 / 写指针）。
    // 迁移不关库（drift close 在流监听暂停时会活锁，见服务头注释）：
    // 先停录音，再用 VACUUM INTO 对打开中的库做一致性快照到新位置。
    // ------------------------------------------------------------------
    enterStage('存储位置服务');
    final storageLocationService = StorageLocationService(
      currentRoot: paths.root,
      pointer: dataRootPointer,
      stopListening: recorder.stopListening,
      snapshotDatabase: (targetDbPath) => db.customStatement('VACUUM INTO ?', [targetDbPath]),
      createBookmark: SecurityBookmarks.save,
    );
    exitStage();

    // ------------------------------------------------------------------
    // 任务意义三分类：判定环节 + 用户动作 + 到期清理
    // ------------------------------------------------------------------
    enterStage('任务意义三分类');
    // 判定器与总结共用同一条线：每次判定时按当前供应商域配置现组装
    // （按 judge 指派找供应商与模型，再按协议分派 Claude / OpenAI 兼容）。
    Future<TriageDecision> judgeSegments({
      required List<String> lines,
      List<String> glossary = const [],
    }) async {
      final file = await llmConfigRepo.load();
      final llm = resolveLlmConfig(
        config: file,
        providerId: file.assignments.judgeProviderId,
        modelId: file.assignments.judgeModelId,
        missingMessage: '未指派判定模型，请先在设置中选择大模型供应商与模型',
      );
      return judgeFor(
        llm,
        file.providerById(file.assignments.judgeProviderId)?.protocol ?? LlmProtocol.anthropic,
      )(lines: lines, glossary: glossary);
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
    EchoLog.debug(EchoTag.startup, '判定与最近删除服务已装配（保留 ${settings.trashRetentionDays} 天）');
    exitStage();

    // ------------------------------------------------------------------
    // 触发编排、保留策略、启动修复
    // ------------------------------------------------------------------
    enterStage('触发编排与保留策略');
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
          EchoLog.warning(
            EchoTag.recorder,
            '磁盘剩余空间不足（${(freeBytes / 1024 / 1024).round()} MB），暂停监听',
          );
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
          EchoLog.info(EchoTag.recorder, '磁盘空间已恢复，自动继续监听');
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
    exitStage();

    // 启动修复：修 raw/ 遗留 WAV 并补录缺记录的片段，随后触发一轮后处理。
    // Android 前台服务可能正在写盘：跳过最近 2 秒内仍有写入的文件。
    enterStage('启动修复与恢复监听');
    final repairer = StartupRepairer(
      recordings: recordings,
      rawDir: paths.raw,
      onInfo: (message) => EchoLog.info(EchoTag.startup, message),
      minAge: isAndroid ? const Duration(seconds: 2) : Duration.zero,
    );
    unawaited(
      repairer.repair().then<void>((repaired) async {
        if (repaired > 0) {
          EchoLog.info(EchoTag.startup, '启动修复完成：补录 $repaired 条遗留片段');
        }
        await processor.processPending();
      }),
    );

    // 监听标记：跨重启记住「用户上次是否在监听」。
    // 用户主动停止才写 false；暂停（磁盘/权限/模型/音频中断）不算主动停止，重启后仍恢复。
    recorder.status.listen((status) {
      final flag = listeningFlagForStatus(status);
      if (flag != null) {
        unawaited(localState.writeListeningFlag(flag));
      }
    });

    // macOS：产品承诺「常驻自动听」，同样按上次意图恢复；首次安装完成引导后
    // 由引导页显式开始监听。用户主动停止过（标记 false）就不自作主张。
    final restoreListening = settings.onboardingDone && await localState.readListeningFlag();
    Future<void>? restoreListeningFuture;
    if (restoreListening) {
      EchoLog.info(EchoTag.startup, '恢复监听（上次退出时在监听）');
      restoreListeningFuture = recorder.startListening();
    } else {
      EchoLog.info(EchoTag.startup, '不恢复监听（${settings.onboardingDone ? '上次主动停止' : '引导未完成'}）');
    }

    // Android 运行期对账：服务 isolate 只写 WAV、不落库；主 isolate 在每次
    // 片段收尾（状态回到 listening）与 App 回前台时补录并触发后处理。
    AppLifecycleListener? lifecycleListener;
    void reconcileAndroidRecordings() {
      if (!isAndroid) {
        return;
      }
      EchoLog.verbose(EchoTag.startup, 'Android 运行期对账：补录遗留片段');
      unawaited(
        repairer.repair().then<void>((repaired) async {
          if (repaired > 0) {
            EchoLog.info(EchoTag.startup, 'Android 对账补录 $repaired 条片段');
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
    exitStage();

    // 设置变化：录音引擎参数变化时重建（或通知服务 isolate 重建）；登录自启同步。
    enterStage('设置变化订阅');
    settingsRepo.watch().listen((next) {
      final engineParamsChanged =
          next.silenceTimeoutMinutes != settings.silenceTimeoutMinutes ||
          next.minFreeSpaceMb != settings.minFreeSpaceMb ||
          next.liveAsrSource != settings.liveAsrSource ||
          next.asrBaseUrl != settings.asrBaseUrl;
      settings = next;
      if (engineParamsChanged) {
        EchoLog.info(EchoTag.config, '录音引擎参数变化，重建录音引擎');
        if (isAndroid) {
          (recorder as AndroidForegroundRecorderProxy).reconfigure();
        } else {
          unawaited((recorder as DesktopRecorderController).rebuildEngine());
        }
      } else {
        EchoLog.verbose(EchoTag.config, '设置变化但不影响录音引擎参数');
      }
      unawaited(applyLaunchAtLogin(next));
    });
    // 登录自启不依赖 watch 的初值语义：装配完成后显式应用一次（幂等）。
    unawaited(applyLaunchAtLogin(settings));
    exitStage();

    // ------------------------------------------------------------------
    // 桌面外壳（托盘 + 关窗隐藏）
    // ------------------------------------------------------------------
    TrayController? tray;
    if (_enableDesktopShell) {
      enterStage('桌面外壳');
      // 启动恢复监听可能还在进行：等它落定后再建托盘，托盘相位基线
      // 才不会读到旧的 stopped（构造时也有一层 current 兜底）。
      final restore = restoreListeningFuture;
      if (restore != null) {
        await restore;
      }
      // 模板主窗 + window_manager：关窗隐藏驻留托盘（HideOnCloseWindowKeeper）。
      await HideOnCloseWindowKeeper().init();
      tray = TrayController(
        recorder: recorder,
        // 关窗驻留后 app 已藏 Dock 图标，打开主窗要一并恢复。
        onOpenMainWindow: showMainWindow,
        onToggleListening: () async {
          final phase = recorder.current.phase;
          EchoLog.info(EchoTag.window, '托盘切换监听（当前 ${phase.name}）');
          // 暂停态点菜单也应是「继续听」，而不是先停一次再点一次。
          if (phase == RecorderPhase.stopped || phase == RecorderPhase.paused) {
            await recorder.startListening();
          } else {
            await recorder.stopListening();
          }
        },
        onStopRecording: () async {
          EchoLog.info(EchoTag.recorder, '用户点击托盘「停止录音」，结束当前片段');
          await recorder.finishSegment();
        },
        onSummarizeToday: () async {
          EchoLog.info(EchoTag.summary, '用户点击托盘「总结今天」');
          final now = DateTime.now();
          try {
            await summaryController.generateNow(DateTime(now.year, now.month, now.day));
          } catch (_) {
            // NotifyingSummaryController 已发通知。
          }
        },
        onQuit: () async {
          EchoLog.info(EchoTag.startup, '用户从托盘菜单退出');
          await recorder.stopListening();
          // 正常退出：先删异常退出 marker，再走 exit(0)。
          await runMarker?.clear();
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
        // 与托盘同款：恢复主窗先恢复 Dock 图标。
        onRestoreMain: showMainWindow,
      );
      await hudKeeper.init();
      EchoLog.info(EchoTag.startup, '桌面外壳（托盘 + HUD）已启动');
      exitStage();
    } else {
      EchoLog.debug(EchoTag.startup, '未启用桌面外壳（非 macOS 或显式关闭）');
    }

    // ------------------------------------------------------------------
    // 更新检查（版本信息 + GitHub Releases + 安装器）
    // ------------------------------------------------------------------
    enterStage('更新与崩溃接线');
    String? androidAbi;
    if (Platform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      if (androidInfo.supportedAbis.isNotEmpty) {
        androidAbi = androidInfo.supportedAbis.first;
        EchoLog.debug(EchoTag.update, 'Android 首选 ABI：$androidAbi');
      }
    }
    final appVersion = AppVersionInfo(
      version: pkgInfo.version,
      buildNumber: pkgInfo.buildNumber,
      platform: Platform.isAndroid ? UpdatePlatform.android : UpdatePlatform.macOS,
      androidAbi: androidAbi,
    );
    final updateChecker = GitHubReleaseChecker();
    final updateDownloader = DioUpdateDownloader();
    final updateInstaller = createUpdateInstaller();
    // 本进程 Dart 错误的现场优先取 Talker 历史（内存里必有崩溃前最后
    // 一条），拿不到时回落 app.log 尾部。
    Future<List<String>> readRecentLogs() async {
      final fromTalker = appLogging.recentLines(maxLines: 200);
      if (fromTalker.isNotEmpty) return fromTalker;
      return LogTailReader.readTail(paths.appLogFile, maxLines: 200);
    }

    final crashCapture = CrashCapture(
      store: crashReportStore,
      appVersion: pkgInfo.version,
      appBuild: pkgInfo.buildNumber,
      readRecentLogs: readRecentLogs,
      context: CrashContext.instance,
    );
    // 原生崩溃文件来自上一个进程，现场只能从共用的 app.log 尾部取。
    final nativeCrashScanner = NativeCrashScanner(
      paths: paths,
      store: crashReportStore,
      appVersion: pkgInfo.version,
      appBuild: pkgInfo.buildNumber,
      context: CrashContext.instance,
      readRecentLogs: () => LogTailReader.readTail(paths.appLogFile, maxLines: 200),
    );
    EchoLog.debug(EchoTag.startup, '更新检查与崩溃接线对象已创建');
    exitStage();

    // ------------------------------------------------------------------
    // Provider overrides
    // ------------------------------------------------------------------
    enterStage('Provider overrides');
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
      llmConfigRepositoryProvider.overrideWithValue(llmConfigRepo),
      secretStoreProvider.overrideWithValue(secrets),
      modelManagerProvider.overrideWithValue(modelManager),
      permissionGatewayProvider.overrideWithValue(const RealPermissionGateway()),
      audioPlaybackFactoryProvider.overrideWithValue(JustAudioPlayback.new),
      triageActionsProvider.overrideWithValue(triageActions),
      triageReprocessProvider.overrideWithValue(triageRunner.processCompleted),
      retranscribeProvider.overrideWithValue(processor.retranscribe),
      storageLocationServiceProvider.overrideWithValue(storageLocationService),
      uiPrefsServiceProvider.overrideWithValue(uiPrefsService),
      loggingSettingsServiceProvider.overrideWithValue(loggingSettingsService),
      androidTaskLogLevelProvider.overrideWithValue((level) {
        final current = recorder;
        if (current is AndroidForegroundRecorderProxy) {
          current.setLogLevel(level);
        }
      }),
      appLocalStateProvider.overrideWithValue(localState),
      updateCheckerProvider.overrideWithValue(updateChecker),
      updateDownloaderProvider.overrideWithValue(updateDownloader),
      updateInstallerProvider.overrideWithValue(updateInstaller),
      appVersionProvider.overrideWithValue(appVersion),
      crashReportStoreProvider.overrideWithValue(crashReportStore),
      crashReportConfigRepositoryProvider.overrideWithValue(reportConfigRepo),
      crashArchiveBuilderProvider.overrideWithValue(
        CrashArchive(
          paths: paths,
          appVersion: appVersion.display,
          platform: appVersion.platform.name,
        ),
      ),
      crashIssueClientProvider.overrideWithValue(GitHubCrashIssueClient()),
      externalUrlOpenerProvider.overrideWithValue(const PlatformExternalUrlOpener()),
    ];
    EchoLog.debug(EchoTag.startup, 'Provider overrides 数量：${overrides.length}');
    exitStage();

    EchoLog.info(
      EchoTag.startup,
      '装配完成（${isAndroid ? 'Android' : Platform.operatingSystem}，总耗时 '
      '${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
    );
    return AppAssembly(
      overrides: overrides,
      paths: paths,
      recorder: recorder,
      settingsRepository: settingsRepo,
      localState: localState,
      llmConfigRepository: llmConfigRepo,
      tray: tray,
      lifecycleListener: lifecycleListener,
      crashCapture: crashCapture,
      nativeCrashScanner: nativeCrashScanner,
      crashReportStore: crashReportStore,
      runMarker: runMarker,
    );
  }

  void _logError(Object error, StackTrace stackTrace) {
    echoLogError('后台错误', '后台任务异常', error, stackTrace);
  }

  /// 密钥迁移第二段：把 SQLite 中转表里的旧密钥写进 `config/llm.json`。
  ///
  /// 公开为静态方法以便直接测试（assemble 内部调用；内存库 + 临时目录即可
  /// 驱动，不需要跑完整装配）。
  ///
  /// - 中转表全空（新装 / 已迁移完）→ 不动文件（保持空配置）；
  /// - llmApiKey 非空 → 构造一个 id 固定为 `migrated` 的迁移供应商
  ///   （协议 Anthropic、baseUrl/model 取旧设置字段，baseUrl 非空才启用），
  ///   并把它指派给总结与判定——旧版只有一个「全局大模型」，语义等价；
  ///   llmApiKey 为空则**不建供应商**（没有 key 的供应商是永远连不上的空壳，
  ///   只会把列表页与指派选择器搅乱），只写 asrApiKey / feishuAppSecret 根字段；
  /// - asrApiKey / feishuAppSecret → llm.json 根字段；
  /// - 落盘成功后清空中转表（失败不清，下次启动可重试）。
  static Future<void> carryOverSecrets({
    required SecretCarryover carryover,
    required LlmConfigRepository llmConfig,
    required AppSettings settings,
  }) async {
    final carried = await carryover.readCarriedSecrets();
    if (carried.isEmpty) {
      EchoLog.verbose(EchoTag.config, '旧密钥中转表为空，无需迁移到 llm.json');
      return;
    }
    EchoLog.debug(
      EchoTag.config,
      '旧密钥中转表有内容：llm=${carried.llmApiKey.isEmpty ? '无' : '有'}、'
      'asr=${carried.asrApiKey.isEmpty ? '无' : '有'}',
    );
    final existing = await llmConfig.load();
    if (existing.providers.any((p) => p.id == 'migrated')) {
      // 文件里已有迁移供应商（上次落盘成功但清表失败）：只补根字段再清表。
      await llmConfig.save(
        existing.copyWith(
          asrApiKey: carried.asrApiKey.isEmpty ? existing.asrApiKey : carried.asrApiKey,
          feishuAppSecret: carried.feishuAppSecret.isEmpty
              ? existing.feishuAppSecret
              : carried.feishuAppSecret,
        ),
      );
      await carryover.clear();
      echoLog('配置', '旧密钥中转表清空（供应商已在 llm.json）');
      return;
    }
    if (carried.llmApiKey.isEmpty) {
      // 无 llmApiKey：不建迁移供应商（空壳连不上），只补根字段再清表。
      await llmConfig.save(
        existing.copyWith(
          asrApiKey: carried.asrApiKey.isEmpty ? existing.asrApiKey : carried.asrApiKey,
          feishuAppSecret: carried.feishuAppSecret.isEmpty
              ? existing.feishuAppSecret
              : carried.feishuAppSecret,
        ),
      );
      await carryover.clear();
      echoLog('配置', '旧密钥已迁入 llm.json（无 llmApiKey，只补根字段）');
      return;
    }
    // ignore: deprecated_member_use // 迁移兜底正是 llmBaseUrl/llmModel 保留的唯一用途。
    final baseUrl = settings.llmBaseUrl.trim();
    // ignore: deprecated_member_use // 同上：迁移兜底读旧设置字段。
    final legacyModel = settings.llmModel.trim();
    final migrated = LlmProviderConfig(
      id: 'migrated',
      name: '已有配置',
      protocol: LlmProtocol.anthropic,
      baseUrl: baseUrl,
      apiKey: carried.llmApiKey,
      models: legacyModel.isEmpty
          ? const []
          : [LlmModelEntry(id: legacyModel, displayName: legacyModel)],
      // baseUrl 空说明旧配置根本没填过端点，供应商保持停用，指派也不指。
      enabled: baseUrl.isNotEmpty && carried.llmApiKey.isNotEmpty,
    );
    final assignments = baseUrl.isNotEmpty && legacyModel.isNotEmpty
        ? LlmAssignments(
            summaryProviderId: 'migrated',
            summaryModelId: legacyModel,
            judgeProviderId: 'migrated',
            judgeModelId: legacyModel,
          )
        : existing.assignments;
    await llmConfig.save(
      LlmConfigFile(
        providers: [...existing.providers, migrated],
        assignments: assignments,
        asrApiKey: carried.asrApiKey,
        feishuAppSecret: carried.feishuAppSecret,
      ),
    );
    await carryover.clear();
    echoLog('配置', '旧密钥已迁入 llm.json（迁移供应商 migrated）');
  }

  /// 按指针文件解析数据根（优先级：测试注入 override > 指针 > 默认）。
  ///
  /// 指针命中时若带 bookmark（macOS 沙盒）先解析恢复访问权；解析失败
  /// 降级为路径直读（Debug 非沙盒下本就无需授权）。
  Future<EchoPaths> _resolveDataRoot(DataRootPointerEntry? pointerEntry) {
    return resolveDataRootForBootstrap(
      dataRootOverride: _dataRootOverride,
      pointerEntry: pointerEntry,
      bookmarkResolver: _bookmarkResolver,
    );
  }
}

/// 解析数据根（与 [AppBootstrap] 同口径），独立为纯函数便于失败矩阵测试。
///
/// 优先级：测试注入 override > 指针 > 默认。bookmark 解析失败只记日志并
/// 降级为路径直读（Sandbox 之外本来就无需授权），不阻断启动。
Future<EchoPaths> resolveDataRootForBootstrap({
  required Directory? dataRootOverride,
  required DataRootPointerEntry? pointerEntry,
  Future<String?> Function(String bookmark)? bookmarkResolver,
}) async {
  if (dataRootOverride != null) {
    EchoLog.debug(EchoTag.startup, '使用注入的数据根（测试/集成）');
    return EchoPaths(dataRootOverride);
  }
  if (pointerEntry == null) {
    EchoLog.debug(EchoTag.startup, '没有数据根指针，使用默认 application support 目录');
    return EchoPaths.resolve();
  }
  var resolvedPath = pointerEntry.path;
  final bookmark = pointerEntry.bookmark;
  if (bookmark != null) {
    try {
      final restored = await (bookmarkResolver ?? SecurityBookmarks.resolve)(bookmark);
      if (restored != null) {
        resolvedPath = restored;
        EchoLog.debug(EchoTag.startup, '数据根指针的 bookmark 已解析');
      }
    } catch (error, stackTrace) {
      echoLogError('启动', '解析数据根 bookmark 失败，降级为路径直读', error, stackTrace);
    }
  }
  EchoLog.info(EchoTag.startup, '使用自定义数据根（目录名 ${resolvedPath.split(Platform.pathSeparator).last}）');
  return EchoPaths(Directory(resolvedPath));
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
