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
/// - [liveAsrSource] 为实时字幕识别来源：'local'（默认，本机模型）或
///   'remote'（经 WebSocket 流式推送到 [asrBaseUrl] 的自部署服务，本地实时
///   模型缺失与否不再影响实时字幕）；remote 且 [asrBaseUrl] 为空时回落本机档；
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
  AudioFrameSource? sourceOverride,
  void Function(Object error, StackTrace stackTrace)? onError,
}) {
  final source = sourceOverride ?? MicFrameSource();
  final vad = SileroVoiceDetector(modelPath: vadModelPath);
  final live = _liveTranscriberOf(
    liveAsrSource: liveAsrSource,
    asrBaseUrl: asrBaseUrl,
    liveAsrModelRoot: liveAsrModelRoot,
    liveAsrOptionId: liveAsrOptionId,
    onError: onError,
  );
  final recorder = AutoRecorder(
    source: source,
    vad: vad,
    writer: WavSegmentWriter(dataRoot),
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
  return RecordingEngine(recorder: recorder, source: source, vad: vad, live: live);
}

/// 按实时字幕来源装配转写器：remote 档走流式 WebSocket（不依赖本地模型），
/// local 档（及 remote 配置缺失时的回落）按选用的实时字幕型号检查本地文件。
LiveTranscriber? _liveTranscriberOf({
  required String liveAsrSource,
  required String? asrBaseUrl,
  required String? liveAsrModelRoot,
  required String? liveAsrOptionId,
  required void Function(Object error, StackTrace stackTrace)? onError,
}) {
  final remoteUrl = asrBaseUrl?.trim() ?? '';
  if (liveAsrSource == 'remote' && remoteUrl.isNotEmpty) {
    try {
      final live = RemoteLiveTranscriber(baseUrl: remoteUrl);
      echoLog('语音', '实时字幕使用远程流式识别（$remoteUrl）');
      return live;
    } catch (error, stackTrace) {
      // 装配失败（地址非法等）：降级纯录制，不让录音不可用。
      onError?.call(error, stackTrace);
      echoLog('语音', '远程实时字幕装配失败，降级纯录制：$error');
      return null;
    }
  }
  if (liveAsrSource == 'remote') {
    echoLog('语音', '实时字幕为远程档但未配置服务地址，回落本机模型');
  }
  return _liveTranscriberIfReady(liveAsrModelRoot, liveAsrOptionId, onError);
}

/// 选用的实时字幕型号文件齐全时按型号构造转写器，否则返回 null。
LiveTranscriber? _liveTranscriberIfReady(
  String? modelRoot,
  String? optionId,
  void Function(Object error, StackTrace stackTrace)? onError,
) {
  if (modelRoot == null || optionId == null) {
    return null;
  }
  final option = liveAsrOptionById(optionId);
  if (option == null) {
    echoLog('语音', '实时字幕型号未知（$optionId），本次装配为纯录制');
    return null;
  }
  if (!liveAsrFilesPresent(modelRoot, option)) {
    echoLog('语音', '实时字幕模型（${option.id}）未齐全，本次装配为纯录制');
    return null;
  }
  try {
    return SherpaLiveTranscriber.forOption(
      option: option,
      dir: p.join(modelRoot, p.dirname(option.files.first.path)),
    );
  } catch (error, stackTrace) {
    // 模型文件存在但加载失败（损坏 / 版本不符）：降级为纯录制，不让录音不可用。
    onError?.call(error, stackTrace);
    echoLog('语音', '实时字幕引擎初始化失败，降级纯录制：$error');
    return null;
  }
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
