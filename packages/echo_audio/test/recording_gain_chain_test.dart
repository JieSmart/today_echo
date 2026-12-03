/// 回归 #7/#2：离麦较远的小音量语音经 AutoRecorder → WavSegmentWriter
/// 落盘后应被归一化到可听区间；纯底噪不能被放大到可听。
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:echo_audio/echo_audio.dart';
import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wav/wav.dart' as wav;

const int _frameSize = 512;

/// 能量 VAD：帧内峰值超过阈值即人声（用来区分合成语音与底噪）。
final class _PeakVad implements VoiceDetector {
  _PeakVad(this.threshold);

  final double threshold;

  @override
  int get frameSize => _frameSize;

  @override
  bool isSpeech(Float32List frame) {
    for (final sample in frame) {
      if (sample.abs() > threshold) {
        return true;
      }
    }
    return false;
  }

  @override
  void reset() {}

  @override
  void dispose() {}
}

final class _EmitSource implements AudioFrameSource {
  final _controller = StreamController<Float32List>();

  @override
  int get sampleRate => 16000;

  @override
  Future<Stream<Float32List>> start() async => _controller.stream;

  @override
  Future<void> stop() async {
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }

  void emit(Float32List samples) {
    if (!_controller.isClosed) {
      _controller.add(samples);
    }
  }
}

final class _MemoryRecordings implements RecordingRepository {
  final saved = <Recording>[];

  @override
  Future<void> upsert(Recording recording) async {
    saved.add(recording);
  }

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

final class _Disk implements DiskSpace {
  @override
  Future<int> freeBytes(String path) async => 1 << 40;
}

/// 16-bit 满幅 32768 下 RMS≈[rmsInt16] 的正弦波。
Float32List _sine(int samples, double rmsInt16, {double phase = 0}) {
  final amplitude = rmsInt16 / 32768.0 * math.sqrt2;
  final data = Float32List(samples);
  for (var i = 0; i < samples; i++) {
    data[i] = amplitude * math.sin(phase + 2 * math.pi * 220 * i / 16000);
  }
  return data;
}

double _rms(Iterable<num> samples) {
  var sum = 0.0;
  var count = 0;
  for (final sample in samples) {
    sum += sample * sample;
    count++;
  }
  return count == 0 ? 0 : math.sqrt(sum / count);
}

Future<(Float64List, int)> _readBack(String path) async {
  final wav.Wav file = await wav.Wav.readFile(path);
  return (file.channels.single, file.samplesPerSecond);
}

void main() {
  test('回归#7：-30dB 语音落盘后被放大到可听区间，底噪保持原样', () async {
    final tempDir = await Directory.systemTemp.createTemp('echo_gain_chain');
    addTearDown(() => tempDir.delete(recursive: true));

    final source = _EmitSource();
    final writer = WavSegmentWriter(tempDir.path);
    final recorder = AutoRecorder(
      source: source,
      vad: _PeakVad(0.002),
      writer: writer,
      recordings: _MemoryRecordings(),
      diskSpace: _Disk(),
      dataDir: tempDir.path,
    );

    await recorder.startListening();
    // 1 秒纯底噪（峰值 0.0007，VAD 不判人声）：写进预录，但不应被放大。
    source.emit(_sine(16000, 16));
    // 1 秒 -30dBFS 语音（RMS≈1036/32768≈0.0316），VAD 判人声，触发录音。
    source.emit(_sine(16000, 1036, phase: 0.4));
    // 让帧处理链走完，再主动停止收尾。
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await recorder.stopListening();
    expect(recorder.current.phase, RecorderPhase.stopped);

    final files = tempDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.wav'))
        .toList();
    expect(files, hasLength(1), reason: '应有且仅有一个片段落盘');
    final (samples, rate) = await _readBack(files.single.path);
    expect(rate, 16000);
    expect(samples.length, greaterThan(16000), reason: '至少包含底噪与语音两段');

    // 前 0.5 秒是纯底噪：RMS 仍在 ~16/32768，没有被噪声门放大。
    final noiseRms = _rms(samples.take(8000));
    expect(noiseRms, lessThan(40 / 32768), reason: '纯底噪不应被放大（实际 RMS $noiseRms）');
    // 后 0.5 秒是语音：应接近 -22 dBFS 的可听区间（目标 RMS≈0.079）。
    final speechRms = _rms(samples.skip(samples.length - 8000));
    expect(speechRms, greaterThan(0.04), reason: '-30dB 语音落盘后应可听（实际 RMS $speechRms）');
    expect(speechRms, lessThan(0.2), reason: '增益不应把语音推到削波');
  });

  test('监听阶段预录保持 raw，触发录音后的帧才启用增益', () async {
    final tempDir = await Directory.systemTemp.createTemp('echo_gain_listen');
    addTearDown(() => tempDir.delete(recursive: true));

    final source = _EmitSource();
    final recordings = _MemoryRecordings();
    final recorder = AutoRecorder(
      source: source,
      vad: _PeakVad(0.002),
      writer: WavSegmentWriter(tempDir.path),
      recordings: recordings,
      diskSpace: _Disk(),
      dataDir: tempDir.path,
    );

    await recorder.startListening();
    // 1 秒底噪（峰值约 0.0007，VAD 不判人声），进入预录。
    source.emit(_sine(16000, 16));
    // 恰好 0.5 秒（16 帧）的轻声人声触发防抖，RMS≈0.02：这些帧属于预录。
    source.emit(_sine(8000, 655));
    // 触发后的 0.5 秒同电平人声：进入 recording，应被自适应增益放大。
    source.emit(_sine(8000, 655));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await recorder.stopListening();
    expect(recorder.current.phase, RecorderPhase.stopped);

    final files = tempDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.wav'))
        .toList();
    expect(files, hasLength(1), reason: '片段应正常落盘');
    final (samples, rate) = await _readBack(files.single.path);
    expect(rate, 16000);
    expect(samples.length, greaterThan(16000), reason: '录音时长应非零');
    expect(recordings.saved, hasLength(1), reason: '片段应正常落库');
    expect(recordings.saved.single.duration, greaterThan(Duration.zero));

    // 触发点在 16000（人声起点）之后第 16 帧结束处：16000 + 8064 = 24064。
    const preRollSpeechStart = 16000;
    const preRollSpeechEnd = 24064;
    expect(samples.length, greaterThan(preRollSpeechEnd), reason: '触发后应有录制帧写入');
    // 预录里的轻声人声保持原始 RMS≈0.02（旧行为会在这里就放大到 0.05+）。
    final preRollRms = _rms(samples.sublist(preRollSpeechStart + 1000, preRollSpeechEnd));
    expect(preRollRms, closeTo(0.02, 0.004), reason: '监听阶段预录应保持原始轻声电平、不被放大（实际 RMS $preRollRms）');
    // 触发后写入的帧经过自适应增益，应显著高于预录电平。
    final recordedRms = _rms(samples.skip(preRollSpeechEnd));
    expect(recordedRms, greaterThan(0.04), reason: '进入 recording 后增益应生效（实际 RMS $recordedRms）');
    expect(
      recordedRms,
      greaterThan(preRollRms * 1.8),
      reason: '录制段应明显高于监听预录段（预录 $preRollRms，录制 $recordedRms）',
    );
  });

  test('段边界后正常说话不继承旧增益、不削顶', () async {
    final tempDir = await Directory.systemTemp.createTemp('echo_gain_boundary');
    addTearDown(() => tempDir.delete(recursive: true));

    final source = _EmitSource();
    final recorder = AutoRecorder(
      source: source,
      vad: _PeakVad(0.002),
      writer: WavSegmentWriter(tempDir.path),
      recordings: _MemoryRecordings(),
      diskSpace: _Disk(),
      dataDir: tempDir.path,
    );

    await recorder.startListening();
    // 第一段：轻声（RMS≈0.02），增益会拉到较高档。
    source.emit(_sine(16000, 655));
    source.emit(_sine(16000, 655, phase: 0.4));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(recorder.current.phase, RecorderPhase.recording);
    await recorder.finishSegment();
    expect(recorder.current.phase, RecorderPhase.listening);

    // 第二段：段边界复位增益后，正常音量说话（RMS≈0.3）。
    source.emit(_sine(8000, 9830));
    source.emit(_sine(16000, 9830, phase: 0.4));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(recorder.current.phase, RecorderPhase.recording);
    await recorder.stopListening();

    final files =
        tempDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.wav'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(files, hasLength(2), reason: '两段应各落一个 WAV');
    final (samples, _) = await _readBack(files.last.path);
    expect(_rms(samples), lessThanOrEqualTo(1.0));
    var peak = 0.0;
    for (final sample in samples) {
      peak = math.max(peak, sample.abs());
    }
    expect(peak, lessThan(0.995), reason: '段边界后正常说话不应削顶（峰值 $peak）');
  });
}
