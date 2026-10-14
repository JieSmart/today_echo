/// 录音引擎的装配：AutoRecorder + 音频源 + Silero VAD + WAV 写盘器。
///
/// 同一份装配用于两处（保证行为一致）：
/// - macOS：主 isolate 直接运行（无前台服务约束）；
/// - Android：前台服务的 TaskHandler isolate 中运行。
///
/// 设置驱动的参数（静音超时、磁盘阈值）在装配时固化；设置变化后由
/// 控制器一侧重建引擎（见 DesktopRecorderController / AndroidRecorderProxy）。
library;

import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';

/// 一套装配完成的录音引擎。
final class RecordingEngine {
  const RecordingEngine({required this.recorder, required this.source, required this.vad});

  /// 自动录音状态机（对外即 [RecorderController]）。
  final AutoRecorder recorder;

  /// 音频输入源（真实麦克风或测试用 WAV 文件源）。
  final AudioFrameSource source;

  /// 人声检测器（引擎停止后需 [VoiceDetector.dispose] 释放原生资源）。
  final VoiceDetector vad;
}

/// 按当前设置装配一套录音引擎。
///
/// - [dataRoot] 为数据根目录（raw/ 在其下，见 WavSegmentWriter 的布局约定）；
/// - [vadModelPath] 为 silero_vad.onnx 的绝对路径；
/// - [minFreeBytes] 为磁盘暂停阈值；
/// - [silenceTimeoutMinutes] 覆盖连续无人声结束片段的时长；
/// - [recordings] 为片段仓储（Android 服务 isolate 内传空实现，由主 isolate
///   对账补录，见 startup_repair.dart）；
/// - [sourceOverride] 供测试 / 集成验收注入 WAV 文件源。
RecordingEngine buildRecordingEngine({
  required String dataRoot,
  required String vadModelPath,
  required int minFreeBytes,
  required int silenceTimeoutMinutes,
  required RecordingRepository recordings,
  required DiskSpace diskSpace,
  AudioFrameSource? sourceOverride,
  void Function(Object error, StackTrace stackTrace)? onError,
}) {
  final source = sourceOverride ?? MicFrameSource();
  final vad = SileroVoiceDetector(modelPath: vadModelPath);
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
    onError: onError,
  );
  return RecordingEngine(recorder: recorder, source: source, vad: vad);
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
