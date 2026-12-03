/// 远程 ASR 的分段上传转写：先用与本地转写同一套「电平归一化 + Silero VAD」
/// 把整段 WAV 切成语音片段，逐段上传给远程服务，再把每段返回的整段文本按
/// 片段时间还原成多句 Utterance。
///
/// 动机：远程服务只回整段文本、无时间戳（见 [RemoteTranscriber]）。整片直传
/// 时客户端只能拼出一条覆盖全片的句子，说话人归属按「最大时间重叠」会把整段
/// 文字全归给发言最长的说话人——2026-10-28 远程转写上线后暴露：片段塌缩成
/// 单说话人。按语音段分块上传后每句有真实时间边界，归属恢复句级粒度；远程
/// 拿到的也是拉回工作电平的音频，识别质量同步受益。
///
/// 分段准备（读 WAV / 归一化 / VAD / 写临时分块）是 CPU 密集，放后台 isolate；
/// 准备失败（VAD 模型未装、非 16 kHz、文件损坏等）不放弃远程——退回整片直传
/// 保持旧行为。任何一次上传失败都向上抛（由上层回退本机），不会出现半份远程
/// 半份本机的混合结果。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart'
    show EchoLog, Transcriber, Utterance, echoLog, runLoggedIsolate;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../native_init.dart';
import '../vad/silero_voice_detector.dart';
import '../vad/speech_segmenter.dart';
import 'level_normalizer.dart';
import 'remote_transcriber.dart';
import 'utterance_builder.dart';

/// 一个准备好的上传分块：相对原文件的起始采样点、采样数与临时 WAV 路径。
typedef PreparedChunk = ({int startSample, int sampleCount, String path});

/// 分块准备器：读 [wavPath]，把 VAD 语音段写成临时 PCM16 WAV 放进
/// [tempDirPath]，返回按时间排序的分块清单。
typedef ChunkPreparer = Future<List<PreparedChunk>> Function(String wavPath, String tempDirPath);

/// 「VAD 分段 + 逐段上传」的远程转写器。
///
/// [remote] 负责单次上传；[vadModelPath] 为 Silero VAD 模型路径（与录音、
/// 本机转写共用同一文件）；[prepareChunks] 可注入替换（测试用假切分，
/// 默认实现在后台 isolate 里跑 [prepareRemoteChunksSync]）。
final class ChunkedRemoteTranscriber implements Transcriber {
  ChunkedRemoteTranscriber({
    required this.remote,
    required this.vadModelPath,
    this.maxSpeechDuration = 30.0,
    ChunkPreparer? prepareChunks,
  }) : _injectedPrepare = prepareChunks;

  final RemoteTranscriber remote;
  final String vadModelPath;

  /// VAD 最大语音段长（秒），与本地转写同默认。
  final double maxSpeechDuration;

  final ChunkPreparer? _injectedPrepare;

  ChunkPreparer get _prepare => _injectedPrepare ?? _defaultPrepare;

  @override
  Future<List<Utterance>> transcribe(String wavPath) async {
    final watch = Stopwatch()..start();
    if (!File(wavPath).existsSync()) {
      throw StateError('音频文件不存在，无法转写：$wavPath（可能已被清理或数据目录已变更）');
    }
    EchoLog.debug('语音', '远程分块转写开始（文件 ${wavPath.split('/').last}）');
    final tempDir = await Directory.systemTemp.createTemp('echo_remote_asr_');
    try {
      final List<PreparedChunk> chunks;
      try {
        chunks = await _prepare(wavPath, tempDir.path);
      } catch (prepError) {
        EchoLog.warning('语音', '远程分段准备失败，整片直传：$prepError');
        return await remote.transcribe(wavPath);
      }
      if (chunks.isEmpty) {
        // 整段无语音：不发任何请求，空文字稿是合法结果。
        EchoLog.debug('语音', '远程分块转写：整段无语音，返回空文字稿');
        return const [];
      }
      echoLog('语音', '远程转写分 ${chunks.length} 段上传');
      final spans = <RecognizedSpan>[];
      for (var i = 0; i < chunks.length; i++) {
        final chunk = chunks[i];
        final parts = await remote.transcribe(chunk.path);
        final text = parts.isEmpty ? '' : parts.single.text;
        if (text.isEmpty) {
          EchoLog.warning('语音', '远程转写第 ${i + 1}/${chunks.length} 段返回空文本，保留时间边界');
        }
        spans.add(
          RecognizedSpan(
            startSample: chunk.startSample,
            sampleCount: chunk.sampleCount,
            text: text,
          ),
        );
      }
      final utterances = buildUtterances(spans);
      echoLog(
        '语音',
        '远程分块转写完成：${chunks.length} 段 → ${utterances.length} 句'
            '（耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
      );
      return utterances;
    } finally {
      try {
        await tempDir.delete(recursive: true);
      } catch (error) {
        // 清理失败不掩盖业务异常；残留目录在系统临时区，无害。
        EchoLog.warning('语音', '远程转写临时目录清理失败（已忽略）：$error');
      }
    }
  }

  Future<List<PreparedChunk>> _defaultPrepare(String wavPath, String tempDirPath) {
    final vadModelPath = this.vadModelPath;
    final maxSpeechDuration = this.maxSpeechDuration;
    return runLoggedIsolate(
      () => prepareRemoteChunksSync(wavPath, tempDirPath, vadModelPath, maxSpeechDuration),
    );
  }
}

/// 同步执行分块准备：读 WAV → 电平归一化 → Silero VAD 切段 → 逐段写临时
/// PCM16 WAV。CPU 密集，默认经 [Isolate.run] 在后台 isolate 调用；函数内部
/// 已调 [ensureSherpaBindings]（每 isolate 一次）。VAD 模型缺失、非 16 kHz
/// 等问题以异常抛出，由调用方决定退路。
List<PreparedChunk> prepareRemoteChunksSync(
  String wavPath,
  String tempDirPath,
  String vadModelPath,
  double maxSpeechDuration,
) {
  ensureSherpaBindings();
  final watch = Stopwatch()..start();
  final wave = sherpa.readWave(wavPath);
  if (wave.sampleRate != SileroVoiceDetector.kSampleRate) {
    EchoLog.error('语音', '远程分段准备：采样率不符（${wave.sampleRate} Hz）');
    throw ArgumentError('只支持 16 kHz WAV，实际 ${wave.sampleRate} Hz：$wavPath');
  }
  // 与本地转写同一处理：降噪文件电平被压低 8–13 dB，VAD 与远程 ASR 都会
  // 因低电平退化，先拉回工作电平再切段。
  final samples = normalizeLevel(wave.samples);
  final spans = splitSpeechSegments(
    samples,
    vadModelPath: vadModelPath,
    maxSpeechDuration: maxSpeechDuration,
  );
  final chunks = <PreparedChunk>[];
  for (var i = 0; i < spans.length; i++) {
    final path = '$tempDirPath/chunk_$i.wav';
    writePcm16MonoWav(path, spans[i].samples, SileroVoiceDetector.kSampleRate);
    chunks.add((
      startSample: spans[i].startSample,
      sampleCount: spans[i].samples.length,
      path: path,
    ));
  }
  echoLog(
    '语音',
    '远程分段准备完成：${chunks.length} 段（音频 '
        '${(samples.length / SileroVoiceDetector.kSampleRate).toStringAsFixed(1)}s，'
        '耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
  );
  return chunks;
}

/// 写 16 位 PCM 单声道 WAV 文件（分块上传用的临时文件，头固定 44 字节）。
void writePcm16MonoWav(String path, Float32List samples, int sampleRate) {
  final pcm = Int16List(samples.length);
  for (var i = 0; i < samples.length; i++) {
    var v = (samples[i] * 32767.0).round();
    if (v > 32767) {
      v = 32767;
    } else if (v < -32768) {
      v = -32768;
    }
    pcm[i] = v;
  }
  final data = pcm.buffer.asUint8List();
  final bytes = BytesBuilder();

  void fourcc(String s) => bytes.add(ascii.encode(s));
  void u32(int v) {
    final b = ByteData(4)..setUint32(0, v, Endian.little);
    bytes.add(b.buffer.asUint8List());
  }

  void u16(int v) {
    final b = ByteData(2)..setUint16(0, v, Endian.little);
    bytes.add(b.buffer.asUint8List());
  }

  fourcc('RIFF');
  u32(36 + data.length);
  fourcc('WAVE');
  fourcc('fmt ');
  u32(16);
  u16(1); // PCM
  u16(1); // 单声道
  u32(sampleRate);
  u32(sampleRate * 2); // byteRate = sampleRate * blockAlign
  u16(2); // blockAlign
  u16(16); // 位深
  fourcc('data');
  u32(data.length);
  bytes.add(data);
  File(path).writeAsBytesSync(bytes.takeBytes());
}
