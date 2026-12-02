/// 测试共用的内存假件与合成采样工具：音频源、阈值 VAD、内存写盘器、内存仓库等。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';

/// 测试用的 VAD 帧长（与 Silero 一致）。
const testFrameSize = 512;

/// 内存仓库里常用的片段开始时刻。
final testStartedAt = DateTime(2026, 10, 12, 9, 30, 10);

/// 阈值 VAD：帧内任一采样的绝对值超过 [threshold] 即视为有人声。
final class ThresholdVad implements VoiceDetector {
  ThresholdVad({this.threshold = 0.1, this.frameSize = testFrameSize});

  final double threshold;

  @override
  final int frameSize;

  var frameCount = 0;
  var resetCount = 0;

  @override
  bool isSpeech(Float32List frame) {
    frameCount++;
    for (final sample in frame) {
      if (sample.abs() > threshold) {
        return true;
      }
    }
    return false;
  }

  @override
  void reset() {
    resetCount++;
  }

  @override
  void dispose() {}
}

/// 实时转写的测试替身：记录 reset 与喂入的采样数，行由测试手动发（[emit]）。
final class FakeLiveTranscriber implements LiveTranscriber {
  final _controller = StreamController<List<LiveUtterance>>.broadcast();

  /// 每次喂入的帧长度（按顺序）。
  final pushedFrameLengths = <int>[];
  var resetCount = 0;
  var disposed = false;

  @override
  Stream<List<LiveUtterance>> get lines => _controller.stream;

  @override
  void push(Float32List frame) => pushedFrameLengths.add(frame.length);

  @override
  void reset() {
    resetCount++;
    emit(const []);
  }

  /// 测试辅助：向 lines 流发出当前行。
  void emit(List<LiveUtterance> lines) {
    if (!_controller.isClosed) {
      _controller.add(lines);
    }
  }

  @override
  void dispose() {
    disposed = true;
    unawaited(_controller.close());
  }
}

/// 内存音频输入源：测试通过 [emit] 注入采样，通过 [close] 模拟输入结束（如 WAV 读完），
/// 通过 [emitError] 模拟麦克风中途出错，通过 [startError] 模拟启动失败（无权限/被占用）。
final class FakeFrameSource implements AudioFrameSource {
  var _controller = StreamController<Float32List>();
  var _streamIssued = false;

  var started = false;
  var stopCount = 0;

  /// 设置后 start() 抛出（模拟无麦克风/设备被占用）。
  Object? startError;

  /// 设置后 stop() 抛出（模拟底层录音器关闭失败）。
  Object? stopError;

  /// 设置后 start() 先等待该 Future（模拟设备打开慢，用于启动/停止代次竞态）。
  Future<void>? startGate;

  @override
  int get sampleRate => 16000;

  @override
  Future<Stream<Float32List>> start() async {
    final gate = startGate;
    if (gate != null) {
      await gate;
    }
    final error = startError;
    if (error != null) {
      throw error;
    }
    if (_streamIssued) {
      // 取消订阅后单订阅流不能被再次监听：每次重新 start 换一条新流。
      _controller = StreamController<Float32List>();
    }
    _streamIssued = true;
    started = true;
    return _controller.stream;
  }

  @override
  Future<void> stop() async {
    stopCount++;
    final error = stopError;
    if (error != null) {
      throw error;
    }
  }

  void emit(Float32List chunk) => _controller.add(chunk);

  /// 模拟输入流中途出错（麦克风被系统抢走等）。
  void emitError(Object error) => _controller.addError(error);

  Future<void> close() => _controller.close();
}

/// 内存写盘器：记录每个文件的写入与截断，可注入异常。
final class MemorySegmentWriter implements SegmentWriter {
  final openedIds = <String>[];
  final writtenSamplesPerFile = <String, int>{};
  final closedKeepSamples = <String, int>{};

  /// 所有文件写入的采样总数（不受截断影响）。
  var totalWrittenSamples = 0;

  Object? openError;
  Object? writeError;
  Object? closeError;

  String? currentId;

  @override
  Future<String> open(String recordingId) async {
    final error = openError;
    if (error != null) {
      throw error;
    }
    currentId = recordingId;
    openedIds.add(recordingId);
    writtenSamplesPerFile[recordingId] = 0;
    return '/data/$recordingId.wav';
  }

  @override
  Future<void> write(Float32List samples) async {
    final error = writeError;
    if (error != null) {
      throw error;
    }
    final id = currentId!;
    writtenSamplesPerFile[id] = (writtenSamplesPerFile[id] ?? 0) + samples.length;
    totalWrittenSamples += samples.length;
  }

  @override
  Future<void> closeAndTruncate(int keepSamples) async {
    final error = closeError;
    if (error != null) {
      throw error;
    }
    closedKeepSamples[currentId!] = keepSamples;
    currentId = null;
  }
}

/// 内存录音仓库。
final class MemoryRecordingRepository implements RecordingRepository {
  final _byId = <String, Recording>{};

  var upsertCount = 0;

  /// 设置后 upsert 抛出（模拟落库失败）。
  Object? upsertError;

  @override
  Future<void> upsert(Recording recording) async {
    final error = upsertError;
    if (error != null) {
      throw error;
    }
    upsertCount++;
    _byId[recording.id] = recording;
  }

  @override
  Future<Recording?> byId(String id) async => _byId[id];

  @override
  Future<List<Recording>> byDay(DateTime day) async =>
      _sorted().where((recording) => _sameDay(recording.startedAt, day)).toList();

  @override
  Future<List<Recording>> all() async => _sorted();

  @override
  Future<Set<DateTime>> recordedDaysOfMonth(int year, int month) async => {
    for (final recording in _byId.values)
      if (recording.startedAt.year == year && recording.startedAt.month == month)
        DateTime(recording.startedAt.year, recording.startedAt.month, recording.startedAt.day),
  };

  @override
  Future<List<Recording>> pending() async =>
      _sorted().where((recording) => recording.status != ProcessingStatus.completed).toList();

  @override
  Future<List<Recording>> byTriage(Set<TriageStatus> statuses) async =>
      _sorted().where((recording) => statuses.contains(recording.triage)).toList();

  @override
  Future<List<Recording>> expiredTrash() async => _sorted()
      .where(
        (recording) =>
            recording.triage == TriageStatus.rejected &&
            recording.trashSchedule != null &&
            recording.trashSchedule!.daysLeft == 0,
      )
      .toList();

  @override
  Stream<List<Recording>> watchDay(DateTime day) => const Stream.empty();

  @override
  Stream<List<Recording>> watchTriage(Set<TriageStatus> statuses) => const Stream.empty();

  @override
  Future<void> delete(String id) async {
    _byId.remove(id);
  }

  List<Recording> _sorted() {
    final list = _byId.values.toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    return list;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// 内存文字稿仓库。
final class MemoryTranscriptRepository implements TranscriptRepository {
  final _byRecording = <String, Transcript>{};

  @override
  Future<void> save(Transcript transcript) async =>
      _byRecording[transcript.recordingId] = transcript;

  @override
  Future<Transcript?> byRecording(String recordingId) async => _byRecording[recordingId];

  @override
  Future<List<TranscriptHit>> search(
    String query, {
    int limit = 50,
    int offset = 0,
    bool includeTrashed = false,
  }) async => const [];
}

/// 内存总结仓库。
final class MemorySummaryRepository implements SummaryRepository {
  final _byDay = <DateTime, DailySummary>{};

  @override
  Future<void> save(DailySummary summary) async => _byDay[_day(summary.day)] = summary;

  @override
  Future<List<DailySummary>> all() async => _byDay.values.toList();

  @override
  Future<DailySummary?> byDay(DateTime day) async => _byDay[_day(day)];

  @override
  Stream<DailySummary?> watchDay(DateTime day) => const Stream.empty();

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
}

/// 内存每周总结仓库。
final class MemoryWeeklySummaryRepository implements WeeklySummaryRepository {
  final _byWeek = <DateTime, WeeklySummary>{};

  @override
  Future<void> save(WeeklySummary summary) async => _byWeek[_monday(summary.weekStart)] = summary;

  @override
  Future<WeeklySummary?> byWeekStart(DateTime weekStart) async => _byWeek[_monday(weekStart)];

  @override
  Stream<WeeklySummary?> watchWeekStart(DateTime weekStart) => const Stream.empty();

  static DateTime _monday(DateTime d) => weekStartOf(d);
}

/// 固定剩余空间的磁盘查询。
final class FakeDiskSpace implements DiskSpace {
  FakeDiskSpace(this.free);

  int free;

  /// 设置后查询会抛错（模拟查询失败）。
  Object? error;

  @override
  Future<int> freeBytes(String path) async {
    final err = error;
    if (err != null) {
      throw err;
    }
    return free;
  }
}

/// 可切换的电源状态假件。
final class FakePowerState implements PowerState {
  FakePowerState({this.charging = false});

  var charging = false;
  var queryCount = 0;

  @override
  Future<bool> isCharging() async {
    queryCount++;
    return charging;
  }

  @override
  Stream<bool> watchCharging() => const Stream.empty();
}

/// 降噪假件：记录调用并按需抛错。
final class FakeDenoiser implements Denoiser {
  final calls = <({String inputPath, String outputPath})>[];

  Object? error;

  /// 为真时在输出路径写一个真实的最小 PCM WAV（静音 1 秒），供依赖
  /// 「降噪文件真实存在且健康」的用例（如流水线健康检查）使用。
  bool writeRealWav = false;

  @override
  Future<void> denoise({required String inputPath, required String outputPath}) async {
    final err = error;
    if (err != null) {
      throw err;
    }
    calls.add((inputPath: inputPath, outputPath: outputPath));
    if (writeRealWav) {
      _writeSilentWav(outputPath);
    }
  }

  void _writeSilentWav(String path) {
    const sampleRate = 16000;
    const seconds = 1;
    final samples = sampleRate * seconds;
    final data = ByteData(44 + samples * 2);
    data.setUint32(0, 0x46464952, Endian.little); // 'RIFF'
    data.setUint32(4, 36 + samples * 2, Endian.little);
    data.setUint32(8, 0x45564157, Endian.little); // 'WAVE'
    data.setUint32(12, 0x20746D66, Endian.little); // 'fmt '
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 1, Endian.little); // mono
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    data.setUint32(36, 0x61746164, Endian.little); // 'data'
    data.setUint32(40, samples * 2, Endian.little);
    // 写低幅正弦而非全零：健康检查的 RMS 判静会拒绝纯静音文件。
    for (var i = 0; i < samples; i++) {
      data.setInt16(44 + i * 2, (3000.0 * (i % 16) / 16).round(), Endian.little);
    }
    File(path).parent.createSync(recursive: true);
    File(path).writeAsBytesSync(data.buffer.asUint8List());
  }
}

/// 转写假件：返回预设句子并记录调用，按需抛错。
final class FakeTranscriber implements Transcriber {
  FakeTranscriber({List<Utterance>? utterances, this.error})
    : utterances = utterances ?? <Utterance>[];

  final List<Utterance> utterances;
  final List<String> calls = [];
  Object? error;

  /// 测试辅助：替换全部转写结果（重转写场景模拟换模型后输出不同文本）。
  void replaceUtterances(List<Utterance> value) => utterances
    ..clear()
    ..addAll(value);

  /// 测试辅助：追加一句转写结果。
  void addUtterance(Utterance value) => utterances.add(value);

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    calls.add(wavPath);
    final err = error;
    if (err != null) {
      throw err;
    }
    return utterances;
  }
}

/// 分离假件：返回预设时间片并记录调用，按需抛错。
final class FakeDiarizer implements Diarizer {
  FakeDiarizer({List<SpeakerTurn>? turns, this.error}) : turns = turns ?? const [];

  final List<SpeakerTurn> turns;
  final List<String> calls = [];
  Object? error;

  @override
  Future<List<SpeakerTurn>> diarize(String wavPath, {int? numSpeakers}) async {
    calls.add(wavPath);
    final err = error;
    if (err != null) {
      throw err;
    }
    return turns;
  }
}

/// 总结生成假件：记录输入并返回固定 markdown。
final class FakeSummaryGenerator implements SummaryGenerator {
  final generated = <({DateTime day, List<SummaryInputSegment> segments, List<String> glossary})>[];

  Object? error;

  @override
  Future<String> generate({
    required DateTime day,
    required List<SummaryInputSegment> segments,
    List<String> glossary = const [],
  }) async {
    final err = error;
    if (err != null) {
      throw err;
    }
    generated.add((day: day, segments: segments, glossary: glossary));
    return '# 生成的总结\n\n- 要点一';
  }
}

/// 飞书推送假件：记录调用并返回链接，按需抛错。
final class FakeSummaryPublisher implements SummaryPublisher {
  final titles = <String>[];
  Object? error;

  @override
  Future<String> publish({required String title, required String markdown}) async {
    final err = error;
    if (err != null) {
      throw err;
    }
    titles.add(title);
    return 'https://feishu.example/doc/1';
  }
}

/// 系统通知假件。
final class FakeNotifier implements Notifier {
  final shown = <({String title, String body, String? payload})>[];

  @override
  Future<void> show({required String title, required String body, String? payload}) async {
    shown.add((title: title, body: body, payload: payload));
  }
}

/// 内存 markdown 文件写入假件。
final class MemoryTextFileWriter implements TextFileWriter {
  final files = <String, String>{};
  Object? error;

  String? operator [](String path) => files[path];

  @override
  Future<void> write(String path, String content) async {
    final err = error;
    if (err != null) {
      throw err;
    }
    files[path] = content;
  }
}

/// 文件删除假件：记录删除并可对指定路径抛错。
final class FakeFileDeleter implements FileDeleter {
  final deleted = <String>[];
  Object? Function(String path)? errorFor;

  @override
  Future<void> delete(String path) async {
    final error = errorFor?.call(path);
    if (error != null) {
      throw error;
    }
    deleted.add(path);
  }
}

/// 生成静音采样（全 0）。
Float32List silenceSamples(int count) => Float32List(count);

/// 生成「人声」采样（幅值 0.5，超过 ThresholdVad 的默认阈值）。
Float32List speechSamples(int count) {
  final samples = Float32List(count);
  for (var i = 0; i < count; i++) {
    samples[i] = 0.5;
  }
  return samples;
}
