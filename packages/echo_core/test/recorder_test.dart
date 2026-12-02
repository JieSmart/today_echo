/// AutoRecorder 的状态机测试：防抖、预录、静音结束、尾部裁剪、切段守恒、磁盘暂停、
/// 写盘异常与状态流顺序。全部用合成采样 + 阈值 VAD + 内存写盘器做确定性验证。
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

import 'fakes.dart';

const _mb = 1024 * 1024;
final _fixedNow = DateTime(2026, 10, 12, 9, 0, 0);

class _Harness {
  _Harness({int freeBytes = 1 << 40, this.live})
    : source = FakeFrameSource(),
      vad = ThresholdVad(),
      writer = MemorySegmentWriter(),
      recordings = MemoryRecordingRepository(),
      disk = FakeDiskSpace(freeBytes) {
    recorder = AutoRecorder(
      source: source,
      vad: vad,
      writer: writer,
      recordings: recordings,
      diskSpace: disk,
      dataDir: '/data',
      liveTranscriber: live,
    );
  }

  final FakeFrameSource source;
  final ThresholdVad vad;
  final MemorySegmentWriter writer;
  final MemoryRecordingRepository recordings;
  final FakeDiskSpace disk;

  /// 实时转写替身；不传时录制没有实时字幕。
  final FakeLiveTranscriber? live;
  late final AutoRecorder recorder;
  final statuses = <RecorderStatus>[];

  void listenStatus() {
    recorder.status.listen(statuses.add);
  }
}

Future<void> _pump() => pumpEventQueue();

Future<void> _feed(_Harness h, Float32List chunk) async {
  h.source.emit(chunk);
  await _pump();
}

Future<List<Recording>> _saved(_Harness h) => h.recordings.all();

Duration _samplesToDuration(int samples) =>
    Duration(microseconds: samples * Duration.microsecondsPerSecond ~/ 16000);

/// 一帧 [rms] 的正弦波；帧长与 VAD 一致。
Float32List _sineFrame(
  double rms, {
  int frameSize = testFrameSize,
  double index = 0,
  double freq = 220,
}) {
  final amplitude = rms * math.sqrt2;
  final out = Float32List(frameSize);
  for (var i = 0; i < frameSize; i++) {
    out[i] = amplitude * math.sin(index + 2 * math.pi * freq * i / 16000);
  }
  return out;
}

/// 连续 [frames] 帧语音样信号：逐帧包络起伏，避免被稳态判定当成空调噪声。
Float32List _speechChunk(int frames, double rms, {int startFrame = 0}) {
  const envelope = [1.0, 0.6, 0.9, 0.7, 0.8, 0.55];
  final out = Float32List(frames * testFrameSize);
  for (var f = 0; f < frames; f++) {
    final scale = envelope[(startFrame + f) % envelope.length];
    out.setRange(
      f * testFrameSize,
      (f + 1) * testFrameSize,
      _sineFrame(rms * scale, index: f * 0.7),
    );
  }
  return out;
}

/// 连续 [frames] 帧恒稳态噪声。
Float32List _noiseChunk(int frames, double rms) {
  final out = Float32List(frames * testFrameSize);
  for (var f = 0; f < frames; f++) {
    out.setRange(f * testFrameSize, (f + 1) * testFrameSize, _sineFrame(rms, index: f * 0.31));
  }
  return out;
}

/// 带缓慢起伏的 seeded 随机底噪（模拟室内麦克风底噪，ZCR≈0.5 的宽带噪声）。
Float32List _ambientNoiseChunk(int frames, double amplitude, {int seed = 20261012}) {
  final random = math.Random(seed);
  final out = Float32List(frames * testFrameSize);
  for (var f = 0; f < frames; f++) {
    final shape = 1.0 + 0.35 * math.sin(2 * math.pi * f / 62);
    for (var i = 0; i < testFrameSize; i++) {
      out[f * testFrameSize + i] = amplitude * shape * (random.nextDouble() * 2 - 1);
    }
  }
  return out;
}

double _rmsOf(Iterable<double> samples) {
  var sum = 0.0;
  var count = 0;
  for (final v in samples) {
    sum += v * v;
    count++;
  }
  return count == 0 ? 0 : math.sqrt(sum / count);
}

/// 捕获写盘采样的内存写盘器（按打开顺序保留每个文件）。
final class _CapturingWriter implements SegmentWriter {
  /// 按打开顺序保存每个文件的采样（id 在同一秒内可能重复，不能拿 id 当键）。
  final files = <List<double>>[];
  List<double>? _current;

  @override
  Future<String> open(String recordingId) async {
    _current = <double>[];
    files.add(_current!);
    return '/data/$recordingId.wav';
  }

  @override
  Future<void> write(Float32List samples) async {
    _current!.addAll(samples);
  }

  @override
  Future<void> closeAndTruncate(int keepSamples) async {
    final samples = _current!;
    if (keepSamples < samples.length) {
      samples.removeRange(keepSamples, samples.length);
    }
    _current = null;
  }
}

void main() {
  group('触发防抖', () {
    test('连续 0.4 秒人声不触发', () async {
      final h = _Harness();
      h.listenStatus();
      await h.recorder.startListening();
      await _feed(h, speechSamples(6400));
      await _feed(h, silenceSamples(1024));
      expect(h.recorder.current.phase, RecorderPhase.listening);
      expect(h.writer.openedIds, isEmpty);
      expect(h.recorder.current.currentRecordingId, isNull);
    });

    test('连续 0.6 秒人声触发录音', () async {
      final h = _Harness();
      h.listenStatus();
      await h.recorder.startListening();
      await _feed(h, speechSamples(9600));
      expect(h.recorder.current.phase, RecorderPhase.recording);
      expect(h.recorder.current.currentRecordingId, isNotNull);
      expect(h.writer.openedIds, hasLength(1));
    });

    test('重复 startListening 是空操作', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await h.recorder.startListening();
      expect(h.recorder.current.phase, RecorderPhase.listening);
      expect(h.source.started, isTrue);
    });
  });

  group('预录', () {
    test('预录不足 5 秒时取实际长度，startedAt = 触发时刻 - 预录时长', () async {
      final h = _Harness();
      await withClock(Clock.fixed(_fixedNow), () async {
        await h.recorder.startListening();
        await _feed(h, silenceSamples(15872)); // 31 帧
        await _feed(h, speechSamples(8192)); // 恰好 16 帧，触发在第 47 帧
        await h.source.close();
        await _pump();
      });
      final saved = await _saved(h);
      expect(saved, hasLength(1));
      // 触发前共 47 帧 = 24064 个采样，全部作为预录（不足 5 秒取实际长度）。
      expect(saved.single.duration, _samplesToDuration(24064));
      expect(saved.single.startedAt, _fixedNow.subtract(_samplesToDuration(24064)));
    });

    test('预录超过 5 秒时只保留最近约 5 秒（帧对齐）', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await _feed(h, silenceSamples(80384)); // 157 帧
      await _feed(h, speechSamples(8192)); // 恰好 16 帧触发
      await h.source.close();
      await _pump();
      final saved = await _saved(h);
      // 预录为不超过 5 秒的最大帧整数倍：156 帧 = 79872 采样。
      expect(saved.single.duration, _samplesToDuration(79872));
    });
  });

  group('静音结束与尾部裁剪', () {
    test('连续 2 分 59 秒静音不结束', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await _feed(h, speechSamples(8192));
      await _feed(h, silenceSamples(5605 * 512 + 448)); // 2:59 内
      expect(h.recorder.current.phase, RecorderPhase.recording);
      expect(await _saved(h), isEmpty);
    });

    test('连续 3 分钟静音结束本段', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await _feed(h, speechSamples(8192)); // 恰好 16 帧触发，无尾随人声
      await _feed(h, silenceSamples(5624 * 512));
      expect(h.recorder.current.phase, RecorderPhase.recording);
      await _feed(h, silenceSamples(512)); // 第 5625 帧，静音正好 3 分钟
      expect(h.recorder.current.phase, RecorderPhase.listening);
      final saved = await _saved(h);
      expect(saved, hasLength(1));
      // 预录 8192 + 尾部保留 160000（静音 3 分钟 > tailKeep 10 秒）。
      expect(saved.single.duration, _samplesToDuration(8192 + 160000));
      expect(saved.single.status, ProcessingStatus.recorded);
    });

    test('中途有人声会重置静音计时', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await _feed(h, speechSamples(8192));
      await _feed(h, silenceSamples(3750 * 512)); // 静音 2 分钟
      await _feed(h, speechSamples(1024)); // 说话，重置计时
      await _feed(h, silenceSamples(3750 * 512)); // 再静音 2 分钟
      expect(h.recorder.current.phase, RecorderPhase.recording);
      await _feed(h, silenceSamples(5625 * 512)); // 满 3 分钟才结束
      expect(h.recorder.current.phase, RecorderPhase.listening);
      final saved = await _saved(h);
      expect(saved, hasLength(1));
      // 最后一次人声结束位置：8192（触发）+ 1920000（静音）+ 1024（人声）= 1929216。
      expect(saved.single.duration, _samplesToDuration(1929216 + 160000));
    });

    test('尾部裁剪长度精确到样本', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await _feed(h, speechSamples(9600));
      await _feed(h, speechSamples(1024));
      await _feed(h, silenceSamples(99840)); // 195 帧，小于 tailKeep
      await h.source.close();
      await _pump();
      final id = h.writer.openedIds.single;
      // 最后一次人声结束于 10240，其后静音 99840 全保留。
      expect(h.writer.closedKeepSamples[id], 110080);
      final saved = await _saved(h);
      expect(saved.single.duration, _samplesToDuration(110080));
    });
  });

  group('分段与收尾', () {
    test('60 分钟无缝切段，总样本数守恒', () async {
      final h = _Harness();
      await h.recorder.startListening();
      // 60 分钟 + 1 分钟连续人声，按 1000 帧一块喂入。
      for (var i = 0; i < 114; i++) {
        await _feed(h, speechSamples(512000));
      }
      await _feed(h, speechSamples(192000));
      await h.source.close();
      await _pump();

      final saved = await _saved(h);
      expect(saved, hasLength(2));
      expect(saved[0].duration, _samplesToDuration(57600000)); // 恰好 60 分钟
      expect(saved[1].duration, _samplesToDuration(960000)); // 剩余 1 分钟
      expect(saved[1].startedAt.isAfter(saved[0].startedAt), isTrue);
      // 样本守恒：两个文件保留的采样数之和 == 喂入总数。
      final kept = h.writer.closedKeepSamples.values.reduce((a, b) => a + b);
      expect(kept, 58560000);
      expect(h.writer.writtenSamplesPerFile.values.reduce((a, b) => a + b), 58560000);
      // 输入流自行结束不是用户停止：进入 paused（带中断前缀）等上层自愈。
      expect(h.recorder.current.phase, RecorderPhase.paused);
      expect(h.recorder.stopReason, RecorderStopReason.sourceDone);
    });

    test('输入流结束时收尾当前片段并暂停', () async {
      final h = _Harness();
      h.listenStatus();
      await h.recorder.startListening();
      await _feed(h, speechSamples(9600));
      expect(h.recorder.current.phase, RecorderPhase.recording);
      await h.source.close();
      await _pump();
      expect(await _saved(h), hasLength(1));
      expect(h.recorder.current.phase, RecorderPhase.paused);
      expect(h.recorder.current.pauseReason, startsWith(kAudioInterruptedPausePrefix));
      expect(h.source.stopCount, 1);
    });

    test('输入流结束且无活动片段时直接暂停', () async {
      final h = _Harness();
      h.listenStatus();
      await h.recorder.startListening();
      await _feed(h, silenceSamples(1024));
      await h.source.close();
      await _pump();
      expect(await _saved(h), isEmpty);
      expect(h.recorder.current.phase, RecorderPhase.paused);
      expect(h.recorder.current.pauseReason, startsWith(kAudioInterruptedPausePrefix));
    });
  });

  group('手动结束片段（finishSegment）', () {
    test('录制中结束：裁尾静音、落库、回监听，后续人声再开新段', () async {
      final h = _Harness();
      h.listenStatus();
      await h.recorder.startListening();
      await _feed(h, speechSamples(8192)); // 恰好 16 帧触发（预录 8192）
      await _feed(h, speechSamples(1024)); // 人声推进到 9216
      await _feed(h, silenceSamples(165376)); // 静音超 tailKeep(10s) 但远未到静音超时
      expect(h.recorder.current.phase, RecorderPhase.recording);
      await h.recorder.finishSegment();
      expect(h.recorder.current.phase, RecorderPhase.listening);
      final saved = await _saved(h);
      expect(saved, hasLength(1));
      // 与静音超时同口径：人声 9216 + 尾部保留 160000（静音 165376 > tailKeep）。
      expect(saved.single.duration, _samplesToDuration(9216 + 160000));
      expect(saved.single.status, ProcessingStatus.recorded);
      // 监听未打断：再次人声触发新片段。
      await _feed(h, speechSamples(8192));
      expect(h.recorder.current.phase, RecorderPhase.recording);
      expect(h.writer.openedIds, hasLength(2));
    });

    test('监听中（未在录音）是空操作', () async {
      final h = _Harness();
      h.listenStatus();
      await h.recorder.startListening();
      await _feed(h, silenceSamples(1024));
      await h.recorder.finishSegment();
      expect(h.recorder.current.phase, RecorderPhase.listening);
      expect(await _saved(h), isEmpty);
    });

    test('停止态是空操作', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await h.recorder.stopListening();
      await h.recorder.finishSegment();
      expect(h.recorder.current.phase, RecorderPhase.stopped);
      expect(await _saved(h), isEmpty);
    });
  });

  group('启动代次（stop 作废在途启动）', () {
    test('启动被 stop 抢先：源打开后立即关闭，最终停在 stopped 而不是 listening', () async {
      final h = _Harness();
      final gate = Completer<void>();
      h.source.startGate = gate.future;
      final starting = h.recorder.startListening();
      await _pump();
      final stopping = h.recorder.stopListening();
      gate.complete();
      await Future.wait([starting, stopping]);

      expect(h.recorder.current.phase, RecorderPhase.stopped);
      expect(h.source.started, isTrue, reason: '源确实被打开了');
      expect(h.source.stopCount, 1, reason: '已打开的源必须关掉，不能泄漏麦克风');
    });

    test('启动被 stop 抢先且随后启动失败：不把 stopped 覆盖成 paused', () async {
      final h = _Harness();
      final gate = Completer<void>();
      h.source.startGate = gate.future;
      final starting = h.recorder.startListening();
      await _pump();
      final stopping = h.recorder.stopListening();
      h.source.startError = 'microphone disappeared';
      gate.complete();
      await Future.wait([starting, stopping]);

      expect(h.recorder.current.phase, RecorderPhase.stopped);
      expect(h.recorder.current.pauseReason, isNull);
    });
  });

  group('磁盘空间', () {
    test('开始监听时磁盘不足则暂停并给出原因，恢复后可继续', () async {
      final h = _Harness(freeBytes: 50 * _mb);
      h.listenStatus();
      await h.recorder.startListening();
      expect(h.recorder.current.phase, RecorderPhase.paused);
      expect(h.recorder.current.pauseReason, contains('磁盘'));
      expect(h.source.started, isFalse);

      h.disk.free = 200 * _mb;
      await h.recorder.startListening();
      expect(h.recorder.current.phase, RecorderPhase.listening);
      expect(h.recorder.current.pauseReason, isNull);
    });

    test('开新片段前磁盘不足则保存当前片段并暂停', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await _feed(h, speechSamples(8192));
      h.disk.free = 10 * _mb;
      await _feed(h, silenceSamples(9375 * 512)); // 结束本段
      expect((await _saved(h)), hasLength(1));
      expect(h.recorder.current.phase, RecorderPhase.listening);
      await _feed(h, speechSamples(9600)); // 再次触发 → 磁盘检查失败 → 暂停
      expect(h.recorder.current.phase, RecorderPhase.paused);
      expect(h.recorder.current.pauseReason, contains('磁盘'));
      expect((await _saved(h)), hasLength(1));
    });

    test('磁盘查询失败不阻塞录音', () async {
      final h = _Harness();
      h.disk.error = 'query failed';
      h.listenStatus();
      await h.recorder.startListening();
      expect(h.recorder.current.phase, RecorderPhase.listening);
      expect(h.recorder.current.pauseReason, isNull);
    });
  });

  group('异常稳妥', () {
    test('写盘失败：结束本段并标记 failed，不崩溃', () async {
      final h = _Harness();
      h.listenStatus();
      await h.recorder.startListening();
      h.writer.writeError = 'no space left on device';
      await _feed(h, speechSamples(9600));
      expect(h.recorder.current.phase, RecorderPhase.listening);
      final saved = await _saved(h);
      expect(saved, hasLength(1));
      expect(saved.single.status, ProcessingStatus.failed);
      expect(saved.single.error, contains('写盘失败'));
      final id = h.writer.openedIds.single;
      expect(h.writer.closedKeepSamples[id], 512); // 已写入的预录首帧
      await _feed(h, silenceSamples(1024)); // 后续不再崩溃
      expect(h.recorder.current.phase, RecorderPhase.listening);
    });

    test('打开文件失败：放弃本次触发，保持监听', () async {
      final h = _Harness();
      final errors = <Object>[];
      final recorder = AutoRecorder(
        source: h.source,
        vad: h.vad,
        writer: h.writer,
        recordings: h.recordings,
        diskSpace: h.disk,
        dataDir: '/data',
        onError: (error, _) => errors.add(error),
      );
      await recorder.startListening();
      h.writer.openError = 'io error';
      await _feed(h, speechSamples(9600));
      expect(recorder.current.phase, RecorderPhase.listening);
      expect(h.writer.openedIds, isEmpty);
      expect(await _saved(h), isEmpty);
      expect(errors, isNotEmpty);
      // 恢复后可正常触发。
      h.writer.openError = null;
      await _feed(h, speechSamples(9600));
      expect(recorder.current.phase, RecorderPhase.recording);
    });

    test('启动音频输入失败：暂停并给出原因，不崩溃', () async {
      final h = _Harness();
      final errors = <Object>[];
      final recorder = AutoRecorder(
        source: h.source,
        vad: h.vad,
        writer: h.writer,
        recordings: h.recordings,
        diskSpace: h.disk,
        dataDir: '/data',
        onError: (error, _) => errors.add(error),
      );
      h.source.startError = 'microphone busy';
      await recorder.startListening();
      expect(recorder.current.phase, RecorderPhase.paused);
      expect(recorder.current.pauseReason, contains('无法启动音频输入'));
      expect(recorder.current.pauseReason, contains('microphone busy'));
      expect(errors, isNotEmpty);
      expect(h.source.stopCount, 1, reason: '启动失败回滚也要释放音频源');
      // 恢复后可正常启动。
      h.source.startError = null;
      await recorder.startListening();
      expect(recorder.current.phase, RecorderPhase.listening);
    });

    test('输入流中途出错：释放音源、收尾片段并暂停，可再次 start', () async {
      final h = _Harness();
      h.listenStatus();
      final errors = <Object>[];
      final recorder = AutoRecorder(
        source: h.source,
        vad: h.vad,
        writer: h.writer,
        recordings: h.recordings,
        diskSpace: h.disk,
        dataDir: '/data',
        onError: (error, _) => errors.add(error),
      );
      await recorder.startListening();
      await _feed(h, speechSamples(9600));
      expect(recorder.current.phase, RecorderPhase.recording);
      h.source.emitError(StateError('device taken'));
      await _pump();
      expect(recorder.current.phase, RecorderPhase.paused);
      expect(recorder.current.pauseReason, startsWith(kAudioInterruptedPausePrefix));
      expect(recorder.stopReason, RecorderStopReason.sourceError);
      expect(h.source.stopCount, 1, reason: '出错后必须关掉旧音源，不能继续占着设备');
      final saved = await _saved(h);
      expect(saved, hasLength(1));
      // 尾部裁剪：预录 8192 + 触发后写入的 2 帧（1024），此后再无写入。
      expect(saved.single.duration, _samplesToDuration(8192 + 1024));
      expect(errors, isNotEmpty);
      // 订阅已取消：旧源后续喂入不再产生新片段。
      await _feed(h, silenceSamples(1024));
      expect(await _saved(h), hasLength(1));

      // 释放后可再次 start（A1：错误不再锁死）。
      await recorder.startListening();
      expect(recorder.current.phase, RecorderPhase.listening);
      await _feed(h, speechSamples(9600));
      expect(recorder.current.phase, RecorderPhase.recording);
    });

    test('关闭写盘失败：片段仍落库，error 带关闭失败说明', () async {
      final h = _Harness();
      h.listenStatus();
      final recorder = AutoRecorder(
        source: h.source,
        vad: h.vad,
        writer: h.writer,
        recordings: h.recordings,
        diskSpace: h.disk,
        dataDir: '/data',
        onError: (error, _) {},
      );
      await recorder.startListening();
      await _feed(h, speechSamples(9600));
      h.writer.closeError = 'flush failed';
      await recorder.stopListening();
      final saved = await _saved(h);
      expect(saved, hasLength(1));
      expect(saved.single.status, ProcessingStatus.recorded);
      expect(saved.single.error, contains('关闭写盘失败'));
      expect(saved.single.error, contains('flush failed'));
      expect(recorder.current.phase, RecorderPhase.stopped);
    });

    test('片段落库失败：上报错误但不崩溃，停止流程照常完成', () async {
      final h = _Harness();
      final errors = <Object>[];
      final recorder = AutoRecorder(
        source: h.source,
        vad: h.vad,
        writer: h.writer,
        recordings: h.recordings,
        diskSpace: h.disk,
        dataDir: '/data',
        onError: (error, _) => errors.add(error),
      );
      await recorder.startListening();
      await _feed(h, speechSamples(9600));
      h.recordings.upsertError = 'database locked';
      await recorder.stopListening();
      expect(recorder.current.phase, RecorderPhase.stopped);
      expect(errors, isNotEmpty);
      expect(errors.single.toString(), contains('database locked'));
    });

    test('录音中 stopListening：收尾当前片段（尾部裁剪）后停止', () async {
      final h = _Harness();
      h.listenStatus();
      await h.recorder.startListening();
      await _feed(h, speechSamples(9600));
      expect(h.recorder.current.phase, RecorderPhase.recording);
      await _feed(h, silenceSamples(1024)); // 2 帧静音 < tailKeep，全保留
      await h.recorder.stopListening();
      expect(h.recorder.current.phase, RecorderPhase.stopped);
      final saved = await _saved(h);
      expect(saved, hasLength(1));
      // 预录 8192 + 触发后写入的全部 4 帧（2048）。
      expect(saved.single.duration, _samplesToDuration(8192 + 2048));
      expect(saved.single.status, ProcessingStatus.recorded);
      expect(h.source.stopCount, 1);
      expect(h.statuses.last.phase, RecorderPhase.stopped);
    });
  });

  test('状态流按 listening → recording → listening → paused 顺序广播（源结束）', () async {
    final h = _Harness();
    h.listenStatus();
    await h.recorder.startListening();
    await _feed(h, speechSamples(8192));
    await _feed(h, silenceSamples(9375 * 512));
    await h.source.close();
    await _pump();
    expect(h.statuses, [
      const RecorderStatus(phase: RecorderPhase.listening),
      isA<RecorderStatus>()
          .having((s) => s.phase, 'phase', RecorderPhase.recording)
          .having((s) => s.currentRecordingId, 'id', isNotNull)
          .having((s) => s.segmentStartedAt, 'startedAt', isNotNull),
      const RecorderStatus(phase: RecorderPhase.listening),
      isA<RecorderStatus>()
          .having((s) => s.phase, 'phase', RecorderPhase.paused)
          .having((s) => s.pauseReason, 'pauseReason', startsWith(kAudioInterruptedPausePrefix)),
    ]);
  });

  group('实时电平流', () {
    test('每 1600 采样发一次窗口峰值电平，安静段为 0', () async {
      final h = _Harness();
      final levels = <double>[];
      h.recorder.levels.listen(levels.add);
      await h.recorder.startListening();
      // 2048 = 4 帧：第 4 帧结束时累计 2048 ≥ 1600，发出人声段峰值 0.5。
      await _feed(h, speechSamples(2048));
      // 再 4 帧静音：同样越过阈值，发出静音段峰值 0。
      await _feed(h, silenceSamples(2048));
      expect(levels, [closeTo(0.5, 1e-6), 0.0]);
      expect(levels, everyElement(lessThanOrEqualTo(1.0)));
      expect(levels, everyElement(greaterThanOrEqualTo(0.0)));
    });

    test('停止监听时补发 0 归零波形', () async {
      final h = _Harness();
      final levels = <double>[];
      h.recorder.levels.listen(levels.add);
      await h.recorder.startListening();
      await _feed(h, speechSamples(2048));
      await h.recorder.stopListening();
      expect(levels.first, closeTo(0.5, 1e-6)); // 停止前有过非零电平
      expect(levels.last, 0.0);
    });

    test('电平不触发录音文件（只有电平无声纹防抖不写盘）', () async {
      final h = _Harness();
      await h.recorder.startListening();
      // 阈值 VAD 下幅值 0.1 低于人声阈值：有电平但不触发。
      final quiet = Float32List(3200);
      for (var i = 0; i < quiet.length; i++) {
        quiet[i] = 0.1;
      }
      await _feed(h, quiet);
      expect(h.recorder.current.phase, RecorderPhase.listening);
      expect(h.writer.openedIds, isEmpty);
    });
  });

  group('实时转写', () {
    test('写盘的帧喂给实时转写器（含预录），仅监听不写盘时不喂', () async {
      final live = FakeLiveTranscriber();
      final h = _Harness(live: live);
      await h.recorder.startListening();
      // 只有静音：不录音，也就没有喂转写器。
      await _feed(h, silenceSamples(3200));
      expect(live.pushedFrameLengths, isEmpty);
      // 触发录音：预录帧（触发前的静音 + 人声）与之后的帧都写盘、都喂。
      await _feed(h, speechSamples(9600));
      await _feed(h, silenceSamples(1024));
      expect(h.recorder.current.phase, RecorderPhase.recording);
      final pushed = live.pushedFrameLengths.fold<int>(0, (a, b) => a + b);
      expect(pushed, 3200 + 9600 + 1024);
      expect(live.pushedFrameLengths.every((n) => n == 512), isTrue);
    });

    test('转写器产出的行转发到 liveTranscript；片段结束后清空', () async {
      final live = FakeLiveTranscriber();
      final h = _Harness(live: live);
      final events = <List<LiveUtterance>>[];
      h.recorder.liveTranscript.listen(events.add);
      await h.recorder.startListening();
      await _feed(h, speechSamples(9600));
      const line = LiveUtterance(speaker: 1, text: '你好', start: Duration.zero, partial: true);
      live.emit(const [line]);
      await _pump();
      // 开段时 reset 已发出一次空行，随后是转写器给出的行。
      expect(events, [
        isEmpty,
        const [line],
      ]);
      // 连续静音到超时：片段关闭，实时字幕清空。
      await _feed(h, silenceSamples(16000 * 60 * 5 + 512));
      expect(h.recorder.current.phase, RecorderPhase.listening);
      expect(events.last, isEmpty);
    });

    test('每个片段开始都会复位转写器（含第一段）', () async {
      final live = FakeLiveTranscriber();
      final h = _Harness(live: live);
      final events = <List<LiveUtterance>>[];
      h.recorder.liveTranscript.listen(events.add);
      await h.recorder.startListening();
      await _feed(h, speechSamples(9600));
      expect(live.resetCount, 1); // 第一段开段即复位。
      // 静音超时结束第一段：只清空行，不复位识别状态。
      await _feed(h, silenceSamples(16000 * 60 * 5 + 512));
      expect(live.resetCount, 1);
      // 再次说话开新段：再复位一次。
      await _feed(h, speechSamples(9600));
      expect(h.recorder.current.phase, RecorderPhase.recording);
      expect(live.resetCount, 2);
      expect(events.where((e) => e.isEmpty), isNotEmpty);
    });

    test('没有转写器时录制全程不发事件，片段关闭只发一次空表', () async {
      final h = _Harness();
      final events = <List<LiveUtterance>>[];
      h.recorder.liveTranscript.listen(events.add);
      await h.recorder.startListening();
      await _feed(h, speechSamples(9600));
      await _feed(h, silenceSamples(16000 * 60 * 5 + 512));
      await h.recorder.stopListening();
      expect(events, [isEmpty]); // 只有段末清空这一个事件
    });
  });

  group('停止原因（异常停止可被上层识别）', () {
    test('用户 stop → user；输入流结束 → sourceDone', () async {
      final userStopped = _Harness();
      await userStopped.recorder.startListening();
      await userStopped.recorder.stopListening();
      expect(userStopped.recorder.stopReason, RecorderStopReason.user);

      final ended = _Harness();
      await ended.recorder.startListening();
      await ended.source.close();
      await _pump();
      expect(ended.recorder.current.phase, RecorderPhase.paused);
      expect(ended.recorder.stopReason, RecorderStopReason.sourceDone);
    });

    test('用户 stop 后迟到的 done / error 不把 stopped 改回 paused', () async {
      final h = _Harness();
      await h.recorder.startListening();
      await h.recorder.stopListening();
      // 订阅已取消：迟到的 error / done 都不能改写 stopped 与停止原因。
      h.source.emitError(StateError('迟到的设备错误'));
      await h.source.close();
      await _pump();
      expect(h.recorder.current.phase, RecorderPhase.stopped);
      expect(h.recorder.current.pauseReason, isNull);
      expect(h.recorder.stopReason, RecorderStopReason.user);
    });

    test('源出错且 stop 也抛错：只上报，仍进入 paused 并可再次 start', () async {
      final h = _Harness();
      final errors = <Object>[];
      final recorder = AutoRecorder(
        source: h.source,
        vad: h.vad,
        writer: h.writer,
        recordings: h.recordings,
        diskSpace: h.disk,
        dataDir: '/data',
        onError: (error, _) => errors.add(error),
      );
      await recorder.startListening();
      h.source.emitError(StateError('device taken'));
      h.source.stopError = StateError('stop failed');
      await _pump();
      expect(recorder.current.phase, RecorderPhase.paused);
      expect(recorder.current.pauseReason, startsWith(kAudioInterruptedPausePrefix));
      expect(errors.where((e) => '$e'.contains('stop failed')), isNotEmpty);
      // stop 失败不阻断收尾，也不锁死：清掉故障后可再次 start。
      h.source.stopError = null;
      await recorder.startListening();
      expect(recorder.current.phase, RecorderPhase.listening);
    });

    test('输入流出错 → sourceError', () async {
      final h = _Harness();
      await h.recorder.startListening();
      h.source.emitError(StateError('麦克风被系统掐断'));
      await _pump();
      expect(h.recorder.current.phase, RecorderPhase.paused);
      expect(h.recorder.stopReason, RecorderStopReason.sourceError);
    });
  });

  group('自适应增益与片段边界（B 组）', () {
    test('-40 dB 语音在 VAD 沉默时也能触发片段并落盘', () async {
      final source = FakeFrameSource();
      final writer = _CapturingWriter();
      final recordings = MemoryRecordingRepository();
      final recorder = AutoRecorder(
        source: source,
        vad: ThresholdVad(threshold: 0.1),
        writer: writer,
        recordings: recordings,
        diskSpace: FakeDiskSpace(1 << 40),
        dataDir: '/data',
      );
      await recorder.startListening();
      // 先把 0.003 稳态底噪喂进历史，再喂 -40 dBFS（RMS 0.01）语音。
      source.emit(_noiseChunk(40, 0.003));
      await _pump();
      source.emit(_speechChunk(60, 0.01));
      await _pump();
      expect(recorder.current.phase, RecorderPhase.recording);
      await recorder.stopListening();

      final saved = await recordings.all();
      expect(saved, hasLength(1), reason: '远场 -40 dB 语音应触发并落盘');
      final samples = writer.files.single;
      expect(samples.length, greaterThan(0));
      expect(
        _rmsOf(samples.skip(samples.length - 4000)),
        greaterThan(0.02),
        reason: '落盘语音应被放大到可听区间',
      );
    });

    test('连续两段：第二段开头不继承旧增益，RMS 不超 1.0 且不削顶', () async {
      final source = FakeFrameSource();
      final writer = _CapturingWriter();
      final recorder = AutoRecorder(
        source: source,
        vad: ThresholdVad(threshold: 0.01),
        writer: writer,
        recordings: MemoryRecordingRepository(),
        diskSpace: FakeDiskSpace(1 << 40),
        dataDir: '/data',
      );
      await recorder.startListening();
      source.emit(_noiseChunk(31, 0.003));
      await _pump();
      source.emit(_speechChunk(40, 0.02)); // 第一段：轻声，高增益
      await _pump();
      expect(recorder.current.phase, RecorderPhase.recording);

      // 手动关段：gain/语音估计复位、底噪保留；下一段预录从 1 倍开始。
      await recorder.finishSegment();
      expect(recorder.current.phase, RecorderPhase.listening);

      source.emit(_noiseChunk(8, 0.003));
      await _pump();
      source.emit(_speechChunk(40, 0.3)); // 第二段：正常音量
      await _pump();
      expect(recorder.current.phase, RecorderPhase.recording);
      await recorder.stopListening();

      expect(writer.files, hasLength(2));
      final second = writer.files.last;
      expect(_rmsOf(second), lessThanOrEqualTo(1.0));
      var peak = 0.0;
      for (final v in second) {
        peak = math.max(peak, v.abs());
      }
      expect(peak, lessThanOrEqualTo(0.99 + 1e-6), reason: '第二段首词不应削顶（峰值 $peak）');
      // 第二段开头是预录的底噪 + 正常语音，增益为 1，不应被旧高增益再次放大。
      expect(_rmsOf(second.take(4000)), lessThan(0.02));
    });

    test('稳态 0.006 噪声 10 秒不产生片段', () async {
      final source = FakeFrameSource();
      final writer = _CapturingWriter();
      final recordings = MemoryRecordingRepository();
      final recorder = AutoRecorder(
        source: source,
        vad: ThresholdVad(threshold: 0.1),
        writer: writer,
        recordings: recordings,
        diskSpace: FakeDiskSpace(1 << 40),
        dataDir: '/data',
      );
      await recorder.startListening();
      source.emit(_noiseChunk(16000 * 10 ~/ testFrameSize, 0.006));
      await _pump();
      expect(recorder.current.phase, RecorderPhase.listening);
      expect(await recordings.all(), isEmpty);
      expect(writer.files, isEmpty);
      await recorder.stopListening();
    });

    test('带缓慢起伏的随机底噪 10 秒不产生片段、不进入 recording', () async {
      final frames = 16000 * 10 ~/ testFrameSize;
      for (final amplitude in [0.006, 0.01, 0.02]) {
        final source = FakeFrameSource();
        final writer = _CapturingWriter();
        final recordings = MemoryRecordingRepository();
        final recorder = AutoRecorder(
          source: source,
          vad: ThresholdVad(threshold: 0.1), // 峰值 ≤0.027，VAD 全程 false。
          writer: writer,
          recordings: recordings,
          diskSpace: FakeDiskSpace(1 << 40),
          dataDir: '/data',
        );
        await recorder.startListening();
        source.emit(_ambientNoiseChunk(frames, amplitude, seed: 20261012));
        await _pump();
        expect(
          recorder.current.phase,
          RecorderPhase.listening,
          reason: 'amplitude=$amplitude 的随机底噪不应进入录音',
        );
        expect(await recordings.all(), isEmpty, reason: 'amplitude=$amplitude 不应落库片段');
        expect(writer.files, isEmpty, reason: 'amplitude=$amplitude 不应打开写盘文件');
        await recorder.stopListening();
      }
    });

    test('稳态噪声后正常说话 0.3 秒内恢复增益', () async {
      final normalizer = AdaptiveLevelNormalizer(noiseFloorDbfs: -50.5);
      final noise = _sineFrame(0.003);
      for (var i = 0; i < 90; i++) {
        normalizer.process(noise, vadSpeech: false);
      }
      const envelope = [1.0, 0.6, 0.9, 0.7, 0.8, 0.55];
      for (var f = 0; f < 9; f++) {
        final frame = _sineFrame(0.03 * envelope[f % envelope.length]);
        normalizer.process(frame, vadSpeech: false);
      }
      expect(normalizer.currentGain, greaterThan(2.0));
    });
  });
}
