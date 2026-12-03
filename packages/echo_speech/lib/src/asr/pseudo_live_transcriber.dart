/// 伪流式实时字幕：整句说完才出字（语音段结束后送离线识别，段末出定稿行）。
///
/// 与 SherpaLiveTranscriber（真流式，token 逐个出现）实现同一 LiveTranscriber
/// 契约、按装配需要互换。识别模型**复用当前已装档位的离线识别模型**（目录项
/// `offline-pseudo`，无需额外下载），四档都可用。链路：
/// - push 缓冲**已由 AutoRecorder 条件化**的采样，并用 Silero VAD 流式断句
///   （见 LiveSegmenter；超长段由 VAD 强制切），这里不再二次归一化；
/// - 一个语音段结束后送**常驻**的后台识别 isolate：OfflineRecognizer 只构造
///   一次、跨段不解绑模型（Qwen3-ASR 模型加载数秒，不能每段重载），识别串行
///   排队，不阻塞 push；识别配置与离线转写共用同一分派（recognizerModelConfig：
///   低 = Paraformer、中 = SenseVoice、高/max = Qwen3-ASR）；
/// - lines 契约为「当前片段全部行（已定稿 + 末尾 partial）」：伪流式只有定稿
///   行（每段一句）、partial 恒空；识别在后台完成，结果回主线程按段顺序追加；
/// - reset（新片段开始）清空缓冲与行；上一片段尚在识别的结果按「代数」丢弃，
///   绝不串进新片段；dispose 释放识别 isolate 与 VAD。
///
/// 文本后处理与离线转写同口径（postProcessText）：低档补标点、高档与 max 档
/// 繁转简，都在识别 isolate 内完成后才回主线程。
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart'
    show EchoLog, IsolateLogChannel, LiveTranscriber, LiveUtterance, ModelTier, echoLog;
import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../model_manifest.dart';
import '../native_init.dart';
import '../vad/silero_voice_detector.dart' show SileroVoiceDetector;
import 'live_segmenter.dart';
import 'tiered_transcriber.dart' show offlineResultText, postProcessText, recognizerModelConfig;

/// 单段离线识别端口：把一段采样送识别、返回定稿文本。
///
/// 抽象成接口是为了让 PseudoLiveTranscriber 的行流时序可测（测试注入 fake）；
/// 真实现 [_IsolateSegmentRecognizer] 走常驻 isolate 的 OfflineRecognizer。
abstract interface class SegmentRecognizer {
  /// 识别一段 16 kHz 采样，返回定稿文本——已按档位做完与离线转写一致的
  /// 后处理（低档补标点、高档与 max 繁转简；[PseudoLiveTranscriber] 只再
  /// trim 与丢空行）。
  Future<String> recognize(Float32List samples);

  /// 释放底层资源（识别 isolate 与其中的原生模型）。
  void dispose();
}

/// 常驻识别 isolate 的封装：构造即开始后台加载模型（数秒级），加载完成后对
/// 收到的段串行识别；[recognize] 等待就绪后发段、等待回包。模型加载失败
/// （文件缺失等）时所有 [recognize] 抛同一错误，由调用方记日志丢段。
final class _IsolateSegmentRecognizer implements SegmentRecognizer {
  _IsolateSegmentRecognizer({
    required SpeechModelPaths paths,
    required List<String> glossary,
    required int numThreads,
  }) {
    _ready = _spawn(paths, glossary, numThreads);
  }

  late final Future<void> _ready;
  var _failed = false;
  Isolate? _isolate;
  SendPort? _workerPort;
  final _logChannel = IsolateLogChannel();
  final _replies = <int, Completer<String>>{};
  var _nextId = 0;

  Future<void> _spawn(SpeechModelPaths paths, List<String> glossary, int numThreads) async {
    final watch = Stopwatch()..start();
    EchoLog.debug('语音', '伪流式识别 isolate 启动（档位 ${paths.tier.name}，术语 ${glossary.length} 条）');
    final readyPort = ReceivePort();
    final isolate = await Isolate.spawn(
      _workerMain,
      _WorkerSetup(
        ready: readyPort.sendPort,
        logPort: _logChannel.sendPort,
        paths: paths,
        glossary: glossary,
        numThreads: numThreads,
      ),
      debugName: 'pseudo-live-asr',
    );
    _isolate = isolate;
    final first = await readyPort.first as Object?;
    switch (first) {
      case _WorkerStarted(:final port):
        final replyPort = ReceivePort()..listen(_onReply);
        _workerPort = port;
        port.send(replyPort.sendPort);
        echoLog(
          '语音',
          '伪流式识别模型就绪（档位 ${paths.tier.name}，'
              '加载 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
        );
      case _WorkerFailed(:final error):
        EchoLog.error('语音', '伪流式识别模型加载失败：$error');
        throw StateError('实时字幕识别模型加载失败：$error');
      default:
        EchoLog.error('语音', '伪流式识别 isolate 未返回就绪消息');
        throw StateError('实时字幕识别 isolate 未能启动');
    }
  }

  void _onReply(Object? message) {
    switch (message) {
      case _RecognitionOk(:final id, :final text):
        _replies.remove(id)?.complete(text);
      case _RecognitionError(:final id, :final error):
        _replies.remove(id)?.completeError(error);
    }
  }

  @override
  Future<String> recognize(Float32List samples) async {
    if (_failed) throw StateError('实时字幕识别模型不可用');
    try {
      await _ready;
    } catch (_) {
      _failed = true;
      rethrow;
    }
    final workerPort = _workerPort;
    if (workerPort == null) throw StateError('实时字幕识别 isolate 未就绪');
    final id = _nextId++;
    final completer = Completer<String>();
    _replies[id] = completer;
    workerPort.send((id, samples));
    return completer.future;
  }

  @override
  void dispose() {
    final workerPort = _workerPort;
    final isolate = _isolate;
    EchoLog.debug('语音', '伪流式识别 isolate 释放（在途 ${_replies.length} 段）');
    if (workerPort != null) {
      // 常驻 isolate 收到后自行释放模型并退出；在途识别不受影响（其回包到达
      // 时对应的 completer 已被清掉，静默丢弃）。
      workerPort.send('dispose');
    } else if (isolate != null) {
      // 模型还在加载：直接终止，加载中的原生内存随 isolate 释放。
      isolate.kill(priority: Isolate.immediate);
    }
    for (final completer in _replies.values) {
      if (!completer.isCompleted) completer.completeError(StateError('识别器已释放'));
    }
    _replies.clear();
    _logChannel.close();
  }
}

/// 发给识别 isolate 的初始化消息。
final class _WorkerSetup {
  const _WorkerSetup({
    required this.ready,
    required this.logPort,
    required this.paths,
    required this.glossary,
    required this.numThreads,
  });

  final SendPort ready;

  /// 子 isolate 日志回传端口。
  final SendPort logPort;

  /// 档位模型路径（识别模型按 [SpeechModelPaths.tier] 分派）。
  final SpeechModelPaths paths;
  final List<String> glossary;
  final int numThreads;
}

/// worker → 主 isolate：模型加载成功，附带回包端口。
final class _WorkerStarted {
  const _WorkerStarted(this.port);
  final SendPort port;
}

/// worker → 主 isolate：模型加载失败（如模型文件缺失）。
final class _WorkerFailed {
  const _WorkerFailed(this.error);
  final Object error;
}

/// worker → 主 isolate：一段识别成功。
final class _RecognitionOk {
  const _RecognitionOk(this.id, this.text);
  final int id;
  final String text;
}

/// worker → 主 isolate：一段识别失败。
final class _RecognitionError {
  const _RecognitionError(this.id, this.error);
  final int id;
  final Object error;
}

/// 常驻识别 isolate 的入口：启动时构造一次 OfflineRecognizer（跨段不解绑），
/// 之后对收到的段串行识别（单线程事件循环天然串行）。
///
/// 识别模型与后处理都与离线转写同口径：模型配置走 [recognizerModelConfig]
/// 全档分派（低 = Paraformer、中 = SenseVoice、高/max = Qwen3-ASR），文本走
/// [postProcessText]（低档补挂独立标点模型、高档与 max 繁转简）。
void _workerMain(_WorkerSetup setup) {
  EchoLog.configureForwarder((record) => setup.logPort.send(record));
  final watch = Stopwatch()..start();
  try {
    ensureSherpaBindings();
  } catch (error) {
    EchoLog.error('语音', '伪流式识别 isolate 原生绑定初始化失败：$error');
    setup.ready.send(_WorkerFailed(error));
    return;
  }
  sherpa.OfflineRecognizer recognizer;
  sherpa.OfflinePunctuation? punctuation;
  try {
    recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        // 与 TieredTranscriber 共用同一全档模型配置构造。
        model: recognizerModelConfig(setup.paths, setup.glossary, setup.numThreads),
      ),
    );
    // 低档 Paraformer 自带输出无标点：与离线转写同口径，补挂独立标点模型。
    if (setup.paths.tier == ModelTier.low) {
      punctuation = sherpa.OfflinePunctuation(
        config: sherpa.OfflinePunctuationConfig(
          model: sherpa.OfflinePunctuationModelConfig(
            ctTransformer: p.join(setup.paths.punctuationDir, 'model.int8.onnx'),
            numThreads: 1,
            debug: false,
          ),
        ),
      );
    }
  } catch (error) {
    EchoLog.error('语音', '伪流式识别模型构造失败：$error');
    setup.ready.send(_WorkerFailed(error));
    return;
  }
  echoLog(
    '语音',
    '伪流式识别 worker 就绪（档位 ${setup.paths.tier.name}，'
        '耗时 ${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}s）',
  );
  final port = ReceivePort();
  setup.ready.send(_WorkerStarted(port.sendPort));
  // 主 isolate 的回包端口（握手）：_WorkerStarted 发出后的第一条消息。
  // 识别结果必须走它——ready 端口在主侧 `readyPort.first` 消费后即不再
  // 监听，继续往它发消息会被静默丢弃。
  SendPort? reply;
  port.listen((message) {
    if (message is SendPort) {
      reply = message;
      return;
    }
    if (message == 'dispose') {
      recognizer.free();
      punctuation?.free();
      port.close();
      echoLog('语音', '伪流式识别 worker 已释放');
      return;
    }
    final (int id, Float32List samples) = message as (int, Float32List);
    try {
      final stream = recognizer.createStream();
      try {
        stream.acceptWaveform(samples: samples, sampleRate: SileroVoiceDetector.kSampleRate);
        recognizer.decode(stream);
        final text = postProcessText(
          offlineResultText(recognizer, stream),
          setup.paths.tier,
          punctuation?.addPunct,
        );
        reply?.send(_RecognitionOk(id, text));
      } finally {
        stream.free();
      }
    } catch (error) {
      EchoLog.error('语音', '伪流式识别单段失败（id=$id）：$error');
      reply?.send(_RecognitionError(id, error));
    }
  });
}

/// 伪流式实时字幕器：VAD 断句 + 常驻离线识别，段末出定稿行。
final class PseudoLiveTranscriber implements LiveTranscriber {
  PseudoLiveTranscriber({
    required this.paths,
    this.glossary = const [],
    this.numThreads = 4,
    this.maxSpeechDuration = 30.0,
    SegmentRecognizer? recognizer,
    LiveSegmenter? segmenter,
  }) : _recognizer =
           recognizer ??
           _IsolateSegmentRecognizer(paths: paths, glossary: glossary, numThreads: numThreads),
       _segmenter =
           segmenter ??
           SherpaLiveSegmenter(vadModelPath: paths.vadModel, maxSpeechDuration: maxSpeechDuration) {
    echoLog(
      '语音',
      '伪流式实时字幕启动（档位 ${paths.tier.name}，'
          '最长段 ${maxSpeechDuration.toStringAsFixed(0)}s）',
    );
  }

  /// 模型路径（识别模型按 [SpeechModelPaths.tier] 分派，与离线转写同源；
  /// VAD 四档共用）。
  final SpeechModelPaths paths;

  /// 术语表（作为热词；只有 Qwen3 系识别模型支持，与高档 / max 档离线转写
  /// 同语义，其他档位忽略）。
  final List<String> glossary;

  final int numThreads;

  /// 超过该秒数的语音段由 VAD 强制切段。
  final double maxSpeechDuration;

  final SegmentRecognizer _recognizer;
  final LiveSegmenter _segmenter;
  final _linesController = StreamController<List<LiveUtterance>>.broadcast(sync: true);

  /// 已定稿的行（partial=false，按识别完成顺序追加）。
  var _finalLines = const <LiveUtterance>[];

  /// 识别排队链：串行执行保证行按段落顺序追加，也不让多段采样滞留内存。
  Future<void> _queue = Future<void>.value();

  /// 片段代数：reset 时 +1；旧片段的在途识别结果按代数丢弃，不串进新片段。
  var _generation = 0;

  var _disposed = false;

  @override
  Stream<List<LiveUtterance>> get lines => _linesController.stream;

  @override
  void push(Float32List frame) {
    if (_disposed) {
      return;
    }
    for (final span in _segmenter.push(frame)) {
      _enqueue(span);
    }
  }

  /// 把一个完成的语音段送后台识别；结果回来后追加定稿行。
  /// 单段识别失败（如模型缺失）只记日志丢段，不阻断后续段、不影响录音。
  void _enqueue(CompletedSpan span) {
    final generation = _generation;
    final start = Duration(
      microseconds:
          span.startSample * Duration.microsecondsPerSecond ~/ SileroVoiceDetector.kSampleRate,
    );
    _queue = _queue.then<void>((_) async {
      if (_disposed || generation != _generation) return;
      try {
        // 识别 isolate 已按档位做完后处理（标点 / 繁转简），这里只 trim 与丢空。
        final text = await _recognizer.recognize(span.samples);
        if (_disposed || generation != _generation) return;
        final clean = text.trim();
        if (clean.isEmpty) return;
        _finalLines = [..._finalLines, LiveUtterance(speaker: 1, text: clean, start: start)];
        _emit();
      } catch (e, st) {
        // dispose 或 reset 丢弃旧片段的识别结果属预期，不打日志。
        if (!_disposed && generation == _generation) {
          EchoLog.error('语音', '实时字幕单段识别失败，丢弃该段', e, st);
        }
      }
    });
  }

  @override
  void reset() {
    if (_disposed) {
      return;
    }
    _generation++; // 旧片段在途识别结果按代数丢弃。
    _segmenter.reset();
    _finalLines = const [];
    if (!_linesController.isClosed) {
      _linesController.add(const []);
    }
    EchoLog.debug('语音', '伪流式实时字幕重置（代数 $_generation）');
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _generation++;
    _segmenter.dispose();
    // 识别器自行处理在途识别（worker 收到 dispose 后做完当前段再释放模型；
    // 主侧等待中的 completer 以错误收尾，队列链随之安静退出）。
    _recognizer.dispose();
    if (!_linesController.isClosed) {
      _linesController.close();
    }
    echoLog('语音', '伪流式实时字幕已释放（累计 ${_finalLines.length} 条定稿行）');
  }

  void _emit() {
    if (_linesController.isClosed) {
      return;
    }
    _linesController.add(List.unmodifiable(_finalLines));
  }
}
