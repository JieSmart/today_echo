/// 验收测试的装配器：把真实组件拼成完整流水线，供各验收用例复用。
///
/// - [AcceptanceHarness]：模型路径与各语音组件的构造（基于包目录 `.models/`
///   软链接下的真实模型，测试前先 [AcceptanceHarness.ensureModels]）；
/// - [AcceptanceApp]：一个测试用的完整「应用」——drift 内存库 + 各仓储 +
///   可装配的 [PostProcessor] / [DailySummaryService] / [RetentionCleaner]；
/// - [runRecording]：用 [WavFileFrameSource]（真实 WAV 输入）+ [SileroVoiceDetector]
///   + [WavSegmentWriter] + [AutoRecorder] 跑一遍自动录音，时钟用
///   [AudioTimelineClock] 按音频进度推进，返回可断言的 [RecordingSession]。
///
/// 除被测行为本身，不使用任何测试假件（假件只有磁盘空间替身、通知替身与假 LLM 服务器）。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:echo_summary/echo_summary.dart';

import 'audio_timeline_clock.dart';
import 'fake_llm_server.dart';
import 'io_adapters.dart';

export 'audio_timeline_clock.dart';
export 'fake_llm_server.dart';
export 'io_adapters.dart';

/// 模型与真实语音组件的装配入口。
abstract final class AcceptanceHarness {
  /// 模型根目录：包目录下的 `.models` 软链接（指向主仓库模型缓存）。
  static const String modelsRoot = '.models';

  /// 验收使用的模型档位：默认中档（产品默认推荐），可用环境变量 `ECHO_TIER=low|high|max` 切换
  /// （max 档需先备好 Qwen3-1.7B 模型文件，约 2.4GB）。
  static final ModelTier tier = ModelTier.values.firstWhere(
    (t) => t.name == Platform.environment['ECHO_TIER'],
    orElse: () => ModelTier.medium,
  );

  /// 真实模型路径集合。
  static final SpeechModelPaths paths = SpeechModelPaths(modelsRoot, tier);

  /// 确保验收档位的模型就绪（已存在且大小正确的文件跳过）。
  ///
  /// 只补齐该档的文件，不调用会删除其他档位文件的完整安装流程。
  static Future<void> ensureModels() async {
    final manager = SherpaModelManager(
      modelsRoot: modelsRoot,
      device: const _HostDevice(),
      tierFiles: {tier: kTierFiles[tier]!},
    );
    await manager.install(tier).drain<void>();
    if (await manager.installedTier() != tier) {
      throw StateError('模型未就绪：请确认 .models 软链接指向有效的模型目录');
    }
  }

  /// 真实 Silero VAD。
  static SileroVoiceDetector newVad() => SileroVoiceDetector(modelPath: paths.vadModel);

  /// 真实降噪器（按档位选型：max 用 DPDFNet8，其余 GTCRN）。
  static SherpaDenoiser newDenoiser() => SherpaDenoiser(paths: paths);

  /// 真实转写器（按 [tier] 选择识别模型）。
  static TieredTranscriber newTranscriber() => TieredTranscriber(paths: paths);

  /// 真实 pyannote + 声纹说话人分离器。
  static SherpaDiarizer newDiarizer() => SherpaDiarizer(paths: paths);
}

/// 验收机器的设备信息（环境检查结果不影响验收）。
final class _HostDevice implements DeviceProbe {
  const _HostDevice();

  @override
  bool get isMobile => false;
  @override
  Future<String> platformLabel() async => 'acceptance host';
  @override
  Future<int?> totalMemoryBytes() async => null;
  @override
  Future<int?> freeDiskBytes(String path) async => null;
}

/// 验收语音素材的句子内容（宽松匹配关键词随句子一起给出）。
abstract final class AcceptanceTexts {
  /// 关键句：用于转写与检索验收。
  static const String keyword = '今天上午我们讨论了 Flutter 版本升级的计划';

  /// 关键句的宽松匹配词（转写结果命中任意一个即算通过）。
  static const List<String> keywordAlternatives = ['升级', '计划', '讨论'];

  /// 诱饵句：内容与关键句完全无关，用于间接验证「转写用的是原始文件」。
  static const String decoy = '今天下午的团建安排已经发到群里了';

  /// 诱饵句的宽松匹配词。
  static const List<String> decoyAlternatives = ['团建', '群里'];

  /// 双人对话素材（Tingting 与 Reed 交替）。
  static const String tingtingA = '我们今天的会议现在开始';
  static const String reedA = '好的我已经把会议材料都准备好了';
  static const String tingtingB = '下一步我们来讨论预算的问题';
  static const String reedB = '预算表我明天上午发给大家';
}

/// 一个测试专用的完整「应用」：内存 drift 库、各仓储与可装配的控制器。
final class AcceptanceApp {
  /// [dataDir] 为本次测试的临时数据目录（降噪文件、总结 markdown 都写在这里）。
  ///
  /// 与 app 层装配一致，先创建标准子目录（对应 EchoPaths.ensure()）：
  /// PostProcessor 与 DailySummaryService 都假定 `<dataDir>/denoised`、
  /// `<dataDir>/summaries` 已存在（SherpaDenoiser 的 sherpa writeWave 不会自建目录）。
  AcceptanceApp(this.dataDir) : db = EchoDatabase(NativeDatabase.memory()) {
    for (final sub in ['raw', 'denoised', 'summaries', 'models', 'db']) {
      Directory('${dataDir.path}/$sub').createSync(recursive: true);
    }
  }

  /// 内存数据库（真实 drift + SQLite，含 FTS5 trigram 索引）。
  final EchoDatabase db;

  /// 录音仓储。
  late final DriftRecordingRepository recordings = DriftRecordingRepository(db);

  /// 文字稿仓储（含全文检索）。
  late final DriftTranscriptRepository transcripts = DriftTranscriptRepository(db);

  /// 总结仓储。
  late final DriftSummaryRepository summaries = DriftSummaryRepository(db);

  /// 数据目录。
  final Directory dataDir;

  /// 装配后处理流水线（全部真实组件，可按用例替换其中一环）。
  PostProcessor newProcessor({Denoiser? denoiser, Transcriber? transcriber, Diarizer? diarizer}) =>
      PostProcessor(
        recordings: recordings,
        transcripts: transcripts,
        denoiser: denoiser ?? AcceptanceHarness.newDenoiser(),
        transcriber: transcriber ?? AcceptanceHarness.newTranscriber(),
        diarizer: diarizer ?? AcceptanceHarness.newDiarizer(),
        dataDir: dataDir.path,
      );

  /// 装配每日总结服务（真实生成器 + 假 LLM 服务器；通知用记录替身）。
  DailySummaryService newSummaryService({
    required FakeLlmServer server,
    AppSettings settings = const AppSettings(),
    RecordingNotifier? notifier,
  }) {
    final generator = ClaudeSummaryGenerator(
      config: LlmConfig(
        baseUrl: server.baseUrl,
        // ignore: deprecated_member_use // 验收直接喂假服务端与模型名，不走供应商域装配。
        model: settings.llmModel,
        apiKey: 'acceptance-key',
      ),
      maxRetries: 0,
    );
    final n = notifier ?? RecordingNotifier();
    return DailySummaryService(
      recordings: recordings,
      transcripts: transcripts,
      summaries: summaries,
      generator: generator,
      dataDir: dataDir.path,
      files: IoTextFileWriter(),
      notifier: n,
      loadSettings: () async => settings,
    );
  }

  /// 装配保留策略清理器（真实删文件；保留天数在 clean(settings:) 时传入）。
  RetentionCleaner newCleaner() =>
      RetentionCleaner(recordings: recordings, fileDeleter: IoFileDeleter());

  /// 释放数据库。
  Future<void> dispose() => db.close();
}

/// 一次自动录音运行的产物与观测句柄。
final class RecordingSession {
  RecordingSession._(this.db, this.recordings, this.vad, this.clock, this.statuses, this.rawRoot);

  /// 本次运行的内存数据库。
  final EchoDatabase db;

  /// 录音仓储。
  final DriftRecordingRepository recordings;

  /// 本次运行的 VAD（dispose 用）。
  final VoiceDetector vad;

  /// 音频时间轴时钟（t0 + 已推送时长）。
  final AudioTimelineClock clock;

  /// 录音状态变化记录。
  final List<RecorderStatus> statuses;

  /// WavSegmentWriter 的根目录（`<rawRoot>/raw/<日期>/`）。
  final Directory rawRoot;

  /// 释放资源。
  Future<void> dispose() async {
    await db.close();
    vad.dispose();
  }
}

/// 用真实组件跑一遍自动录音：WAV 文件 → WavFileFrameSource → AutoRecorder →
/// WavSegmentWriter + drift 仓储。
///
/// [t0] 为虚拟墙钟起点；虚拟时钟由 [ClockAdvancingVad] 在逐帧处理时推进，
/// 使片段 startedAt 反映音频时间轴（帧粒度 32 ms）。
Future<RecordingSession> runRecording(
  String wavPath,
  Directory dataDir, {
  RecorderConfig config = const RecorderConfig(),
  DateTime? t0,
  int blockSize = 1600,
}) async {
  final start = t0 ?? DateTime(2026, 10, 12, 9);
  final clock = AudioTimelineClock(start);
  final vad = ClockAdvancingVad(AcceptanceHarness.newVad(), clock);
  final source = WavFileFrameSource(wavPath, blockSize: blockSize);
  final rawRoot = Directory('${dataDir.path}/audio');
  final writer = WavSegmentWriter(rawRoot.path);
  final db = EchoDatabase(NativeDatabase.memory());
  final recordings = DriftRecordingRepository(db);
  final recorder = AutoRecorder(
    source: source,
    vad: vad,
    writer: writer,
    recordings: recordings,
    diskSpace: AlwaysFreeDiskSpace(),
    dataDir: dataDir.path,
    config: config,
  );
  final statuses = <RecorderStatus>[];
  final subscription = recorder.status.listen(statuses.add);
  await withClock(clock, () async {
    await recorder.startListening();
    // A1/A2 起，输入源结束/出错会收尾当前片段并进入 paused（带
    // kAudioInterruptedPausePrefix），不再发 stopped；用户主动 stop 才发
    // stopped。验收跑的是 WAV 文件，读完就是 sourceDone，必须等 paused，
    // 否则 firstWhere 永远不返回，整包测试会挂在 30 分钟超时上。
    await recorder.status.firstWhere(
      (status) =>
          status.phase == RecorderPhase.stopped ||
          (status.phase == RecorderPhase.paused &&
              (status.pauseReason ?? '').startsWith(kAudioInterruptedPausePrefix)),
    );
  });
  await subscription.cancel();
  return RecordingSession._(db, recordings, vad, clock, statuses, rawRoot);
}

/// 从 WAV 文件读回采样（echo_audio 真实读取实现）。
({Float32List samples, int sampleRate}) readWav(String path) => readMonoWav(path);
