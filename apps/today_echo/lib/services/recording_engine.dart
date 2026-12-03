/// 录音引擎的装配：AutoRecorder + 音频源 + Silero VAD + WAV 写盘器
/// （+ 可选的流式实时转写器）。
///
/// 同一份装配用于两处（保证行为一致）：
/// - macOS：主 isolate 直接运行（无前台服务约束）；
/// - Android：前台服务的 TaskHandler isolate 中运行。
///
/// 设置驱动的参数（静音超时、磁盘阈值）在装配时固化；设置变化后由
/// 控制器一侧重建引擎（见 DesktopRecorderController / AndroidRecorderProxy）。
/// 实时字幕模型是否就绪在装配时检查一次：监听中补下载的模型要到引擎重建
/// （重开监听 / 改设置）后才生效。
library;

import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart' show InputDevice;

/// 一套装配完成的录音引擎。
final class RecordingEngine {
  const RecordingEngine({
    required this.recorder,
    required this.source,
    required this.vad,
    this.live,
  });

  /// 自动录音状态机（对外即 [RecorderController]）。
  final AutoRecorder recorder;

  /// 音频输入源（真实麦克风或测试用 WAV 文件源）。
  final AudioFrameSource source;

  /// 人声检测器（引擎停止后需 [VoiceDetector.dispose] 释放原生资源）。
  final VoiceDetector vad;

  /// 流式实时转写器（实时字幕模型未安装时为 null，录制没有实时字幕）；
  /// 引擎停止后同样需 [LiveTranscriber.dispose]。
  final LiveTranscriber? live;
}

/// 按当前设置装配一套录音引擎。
///
/// - [dataRoot] 为数据根目录（raw/ 在其下，见 WavSegmentWriter 的布局约定）；
/// - [vadModelPath] 为 silero_vad.onnx 的绝对路径；
/// - [minFreeBytes] 为磁盘暂停阈值；
/// - [silenceTimeoutMinutes] 覆盖连续无人声结束片段的时长；
/// - [recordings] 为片段仓储（Android 服务 isolate 内传空实现，由主 isolate
///   对账补录，见 startup_repair.dart）；
/// - [liveAsrModelRoot] 为模型根目录；本地档（[liveAsrSource] == 'local'）下
///   [liveAsrOptionId] 选用的实时字幕型号（见 echo_speech 的 kLiveAsrOptions）
///   文件齐全才装配实时转写器，否则录制没有实时字幕（不阻塞录音）；
/// - [liveAsrTier] 为当前已装的识别档位：伪流式实时字幕（offline-pseudo）
///   复用该档的离线识别模型（PseudoLiveTranscriber），档位未装时纯录制；
/// - [liveAsrGlossary] 为术语表：伪流式在 Qwen3 系识别模型上作为热词
///   （引擎装配时固化，改术语表后重开监听 / 改设置重建引擎才生效）；
/// - [liveAsrSource] 为实时字幕识别来源：'local'（默认，本机模型）或
///   'remote'（经 WebSocket 流式推送到 [asrBaseUrl] 的自部署服务，本地实时
///   模型缺失与否不再影响实时字幕）；remote 且 [asrBaseUrl] 为空时回落本机档；
/// - [inputDevice] 为设置里选用的麦克风；null = 系统默认。设备失效时
///   MicFrameSource 会回退默认并记日志；
/// - [sourceOverride] 供测试 / 集成验收注入 WAV 文件源。
RecordingEngine buildRecordingEngine({
  required String dataRoot,
  required String vadModelPath,
  required int minFreeBytes,
  required int silenceTimeoutMinutes,
  required RecordingRepository recordings,
  required DiskSpace diskSpace,
  String? liveAsrModelRoot,
  String liveAsrSource = 'local',
  String? asrBaseUrl,
  String? liveAsrOptionId,
  ModelTier? liveAsrTier,
  List<String> liveAsrGlossary = const [],
  InputDevice? inputDevice,
  AudioFrameSource? sourceOverride,
  AudioFrameSource Function(InputDevice? device)? sourceFactory,
  VoiceDetector? vadOverride,
  SegmentWriter? writerOverride,
  void Function(Object error, StackTrace stackTrace)? onError,
}) {
  final watch = Stopwatch()..start();
  EchoLog.verbose(
    EchoTag.recorder,
    '装配录音引擎：静音超时 ${silenceTimeoutMinutes}min、磁盘阈值 $minFreeBytes 字节、'
    '实时字幕来源 $liveAsrSource${inputDevice == null ? '' : '、指定输入设备'}',
  );
  final source =
      sourceOverride ?? sourceFactory?.call(inputDevice) ?? MicFrameSource(device: inputDevice);
  final vad = vadOverride ?? SileroVoiceDetector(modelPath: vadModelPath);
  final live = _liveTranscriberOf(
    liveAsrSource: liveAsrSource,
    asrBaseUrl: asrBaseUrl,
    liveAsrModelRoot: liveAsrModelRoot,
    liveAsrOptionId: liveAsrOptionId,
    liveAsrTier: liveAsrTier,
    liveAsrGlossary: liveAsrGlossary,
    onError: onError,
  );
  final recorder = AutoRecorder(
    source: source,
    vad: vad,
    writer: writerOverride ?? WavSegmentWriter(dataRoot),
    recordings: recordings,
    diskSpace: diskSpace,
    dataDir: dataRoot,
    config: const RecorderConfig().copyWith(
      silenceTimeout: Duration(minutes: silenceTimeoutMinutes),
    ),
    minFreeBytes: minFreeBytes,
    liveTranscriber: live,
    onError: onError,
  );
  EchoLog.verbose(
    EchoTag.recorder,
    '录音引擎装配完成（${watch.elapsedMilliseconds}ms，实时字幕=${live == null ? '关' : '开'}）',
  );
  return RecordingEngine(recorder: recorder, source: source, vad: vad, live: live);
}

/// 按实时字幕来源装配转写器：remote 档走流式 WebSocket（不依赖本地模型），
/// local 档（及 remote 配置缺失时的回落）按选用的实时字幕型号检查本地文件。
LiveTranscriber? _liveTranscriberOf({
  required String liveAsrSource,
  required String? asrBaseUrl,
  required String? liveAsrModelRoot,
  required String? liveAsrOptionId,
  required ModelTier? liveAsrTier,
  required List<String> liveAsrGlossary,
  required void Function(Object error, StackTrace stackTrace)? onError,
}) {
  final remoteUrl = asrBaseUrl?.trim() ?? '';
  if (liveAsrSource == 'remote' && remoteUrl.isNotEmpty) {
    try {
      final live = RemoteLiveTranscriber(baseUrl: remoteUrl);
      EchoLog.debug(EchoTag.speech, '实时字幕使用远程流式识别（${echoLogOrigin(remoteUrl)}）');
      return live;
    } catch (error, stackTrace) {
      // 装配失败（地址非法等）：降级纯录制，不让录音不可用。
      onError?.call(error, stackTrace);
      EchoLog.error(EchoTag.speech, '远程实时字幕装配失败，降级纯录制', error, stackTrace);
      return null;
    }
  }
  if (liveAsrSource == 'remote') {
    EchoLog.warning(EchoTag.speech, '实时字幕为远程档但未配置服务地址，回落本机模型');
  }
  return resolveLiveTranscriber(
    modelRoot: liveAsrModelRoot,
    optionId: liveAsrOptionId,
    installedTier: liveAsrTier,
    glossary: liveAsrGlossary,
    onError: onError,
  );
}

/// 按选用的实时字幕型号与磁盘现状构造本机实时转写器；未选用、型号未知、
/// 模型不齐或构造失败一律返回 null（纯录制，不阻塞录音）。
///
/// 分派：
/// - 伪流式（offline-pseudo）：无独立模型目录，复用 [installedTier] 档的离线
///   识别模型（PseudoLiveTranscriber）；[glossary] 在 Qwen3 系模型上作热词；
///   档位未装时返回 null。其余型号不受 [installedTier] 影响。
/// - 可下载流式型号：文件齐全才构造 SherpaLiveTranscriber。
///
/// [buildPseudo] / [buildSherpa] 为两个分支的构造器，供测试注入 fake 验证
/// 分派与传参；生产用默认实现。
LiveTranscriber? resolveLiveTranscriber({
  required String? modelRoot,
  required String? optionId,
  required ModelTier? installedTier,
  List<String> glossary = const [],
  LiveTranscriber? Function(SpeechModelPaths paths, List<String> glossary)? buildPseudo,
  LiveTranscriber? Function(LiveAsrOptionDef option, String dir)? buildSherpa,
  void Function(Object error, StackTrace stackTrace)? onError,
}) {
  if (modelRoot == null || optionId == null) {
    EchoLog.verbose(EchoTag.speech, '未选实时字幕型号或模型根缺失，本次装配为纯录制');
    return null;
  }
  EchoLog.verbose(
    EchoTag.speech,
    '解析实时字幕型号：$optionId（档位 ${installedTier?.name ?? '未装'}、'
    '术语 ${glossary.length} 条）',
  );
  final option = liveAsrOptionById(optionId);
  if (option == null) {
    EchoLog.warning(EchoTag.speech, '实时字幕型号未知（$optionId），本次装配为纯录制');
    return null;
  }
  if (!liveAsrFilesPresent(modelRoot, option)) {
    EchoLog.warning(EchoTag.speech, '实时字幕模型（${option.id}）未齐全，本次装配为纯录制');
    return null;
  }
  try {
    if (option.engine == LiveAsrEngine.pseudo) {
      final tier = installedTier;
      if (tier == null) {
        EchoLog.warning(EchoTag.speech, '伪流式实时字幕需要已安装的识别档位，本次装配为纯录制');
        return null;
      }
      final paths = SpeechModelPaths(modelRoot, tier);
      EchoLog.debug(EchoTag.speech, '实时字幕使用伪流式识别（复用 ${tier.name} 档离线识别模型）');
      final build =
          buildPseudo ??
          (SpeechModelPaths p, List<String> g) => PseudoLiveTranscriber(paths: p, glossary: g);
      return build(paths, glossary);
    }
    final dir = p.join(modelRoot, p.dirname(option.files.first.path));
    final build =
        buildSherpa ??
        (LiveAsrOptionDef o, String d) => SherpaLiveTranscriber.forOption(option: o, dir: d);
    final live = build(option, dir);
    EchoLog.debug(EchoTag.speech, '实时字幕使用流式型号 ${option.id}');
    return live;
  } catch (error, stackTrace) {
    // 模型存在但加载失败（损坏 / 版本不符）：降级为纯录制，不让录音不可用。
    onError?.call(error, stackTrace);
    EchoLog.error(EchoTag.speech, '实时字幕引擎初始化失败，降级纯录制', error, stackTrace);
    return null;
  }
}

/// 档位名解析（Android 配置跨 isolate 只传基础类型，档位以 name 传递）；
/// 未知名（版本变化 / 配置残留）返回 null。
ModelTier? tierFromName(String? name) {
  if (name == null) return null;
  for (final t in ModelTier.values) {
    if (t.name == name) return t;
  }
  EchoLog.warning(EchoTag.recorder, '未知的识别档位名（$name），按未装处理');
  return null;
}

/// 服务 isolate 内不可用的 [DiskSpace]：调用即抛错。
///
/// Android 前台服务是独立 FlutterEngine，主 Activity 注册的 MethodChannel
/// 不可达；AutoRecorder 把 freeBytes 的异常按「未知」处理（不暂停），
/// 磁盘兜底检查由主 isolate 的 DiskWatchdog 负责（见 pipeline_orchestrator.dart）。
final class UnavailableDiskSpace implements DiskSpace {
  const UnavailableDiskSpace();

  @override
  Future<int> freeBytes(String path) async {
    EchoLog.verbose(EchoTag.recorder, '服务 isolate 磁盘查询不可用（预期，由主 isolate 兜底）');
    throw UnsupportedError('服务 isolate 内无法查询磁盘空间，请使用主 isolate 的 DiskWatchdog');
  }
}

/// 服务 isolate 内不落库的 [RecordingRepository]：AutoRecorder 的 upsert 为空操作。
///
/// 片段落库由主 isolate 完成：状态回到 listening 后按片段 id 对账 raw/ 下的
/// WAV 文件补录（同一路径也覆盖了异常退出遗留文件的启动修复）。
final class NoopRecordingRepository implements RecordingRepository {
  const NoopRecordingRepository();

  @override
  Future<void> upsert(Recording recording) async {}

  @override
  Future<Recording?> byId(String id) async => null;

  @override
  Future<List<Recording>> byDay(DateTime day) async => const [];

  @override
  Future<List<Recording>> pending() async => const [];

  @override
  Future<List<Recording>> all() async => const [];

  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => const {};

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async => const [];

  @override
  Future<List<Recording>> expiredTrash() async => const [];

  @override
  Stream<List<Recording>> watchDay(DateTime day) => const Stream.empty();

  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();

  @override
  Future<void> delete(String id) async {}
}
