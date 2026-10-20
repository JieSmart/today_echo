/// 录制中的实时转写：sherpa-onnx 流式 zipformer（中英双语）封装。
///
/// 喂入已写盘的采样帧（与 [LiveTranscriber] 契约一致），边解码边给出当前
/// 片段的全部转写行：
/// - 文本有变化时通过 [lines] 发出（已定稿行 + 末尾一条 partial 行）；
/// - endpoint（句尾静音约 1.2 秒，或单句超过约 20 秒）到达时当前行定稿
///   （partial=false），下一句话开新行；
/// - [reset] 供新片段开始时清空行并复位识别状态；
/// - 识别文本做 token 级清洗（见 [cleanLiveTokens]）：中文 token 间去空格、
///   英文按词空格、统一转简体。
///
/// 解码在调用线程同步执行：int8 zipformer 单线程处理 32ms 帧在桌面与移动端
/// 都是毫秒级，与 Silero VAD 同粒度（AutoRecorder 逐帧调用）。
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show LiveTranscriber, LiveUtterance, echoLog;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../native_init.dart';
import 'traditional_to_simplified.dart';

/// 流式实时转写器（OnlineRecognizer + 单个长驻 OnlineStream）。
final class SherpaLiveTranscriber implements LiveTranscriber {
  /// [encoderPath] / [decoderPath] / [joinerPath] / [tokensPath] 指向
  /// streaming-zipformer 双语模型的四个 int8 文件。
  SherpaLiveTranscriber({
    required String encoderPath,
    required String decoderPath,
    required String joinerPath,
    required String tokensPath,
    this.sampleRate = 16000,
    int numThreads = 1,
  }) {
    ensureSherpaBindings();
    _recognizer = sherpa.OnlineRecognizer(
      sherpa.OnlineRecognizerConfig(
        model: sherpa.OnlineModelConfig(
          transducer: sherpa.OnlineTransducerModelConfig(
            encoder: encoderPath,
            decoder: decoderPath,
            joiner: joinerPath,
          ),
          tokens: tokensPath,
          numThreads: numThreads,
          provider: 'cpu',
          debug: false,
          // modelType 留空：sherpa 按模型自带元数据选择结构（该双语模型是
          // 旧版 streaming zipformer，显式写 'zipformer2' 会在初始化时崩溃）。
        ),
        enableEndpoint: true,
        rule1MinTrailingSilence: 2.4,
        rule2MinTrailingSilence: 1.2,
        rule3MinUtteranceLength: 20,
      ),
    );
    _stream = _recognizer.createStream();
    echoLog('语音', '实时字幕引擎初始化成功');
  }

  /// 模型要求的采样率（与录音链路一致）。
  final int sampleRate;

  late final sherpa.OnlineRecognizer _recognizer;
  late final sherpa.OnlineStream _stream;
  final _linesController = StreamController<List<LiveUtterance>>.broadcast(sync: true);

  /// 已定稿的行（partial=false，按定稿顺序）。
  var _finalLines = const <LiveUtterance>[];

  /// 当前句的假设文本；空串表示这句还没说出任何字。
  var _partial = '';

  /// 自上次 reset 以来累计喂入的采样数。
  var _samples = 0;

  /// 当前行的起始采样位置（本句第一个字出现的那一帧的开头）。
  var _lineStartSamples = 0;

  var _disposed = false;

  @override
  Stream<List<LiveUtterance>> get lines => _linesController.stream;

  @override
  void push(Float32List frame) {
    if (_disposed) {
      return;
    }
    _stream.acceptWaveform(samples: frame, sampleRate: sampleRate);
    _samples += frame.length;
    while (_recognizer.isReady(_stream)) {
      _recognizer.decode(_stream);
    }
    final text = cleanLiveTokens(_recognizer.getResult(_stream).tokens);
    if (text != _partial) {
      if (_partial.isEmpty && text.isNotEmpty) {
        // 本句第一个字出现：这一帧的开头即行起始（展示用近似值）。
        _lineStartSamples = _samples - frame.length;
      }
      _partial = text;
      _emit();
    }
    if (_recognizer.isEndpoint(_stream)) {
      if (_partial.isNotEmpty) {
        _finalLines = [..._finalLines, _partialLine().copyWith(partial: false)];
        _partial = '';
        _emit();
      }
      _recognizer.reset(_stream);
    }
  }

  @override
  void reset() {
    if (_disposed) {
      return;
    }
    _recognizer.reset(_stream);
    _finalLines = const [];
    _partial = '';
    _samples = 0;
    _lineStartSamples = 0;
    if (!_linesController.isClosed) {
      _linesController.add(const []);
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _stream.free();
    _recognizer.free();
    if (!_linesController.isClosed) {
      _linesController.close();
    }
  }

  /// 当前句的 partial 行（text 为 [_partial]）。
  LiveUtterance _partialLine() => LiveUtterance(
    speaker: 1,
    text: _partial,
    start: Duration(microseconds: _lineStartSamples * Duration.microsecondsPerSecond ~/ sampleRate),
    partial: true,
  );

  void _emit() {
    if (_linesController.isClosed) {
      return;
    }
    _linesController.add([..._finalLines, if (_partial.isNotEmpty) _partialLine()]);
  }
}

/// 清洗流式识别的 token 序列为可读文本：
/// - 英文 BPE 的 `▁` 是词首标记，转为词间空格；无 `▁` 的续片直接续写；
/// - 中文 token 之间不留空格；
/// - 全文统一繁转简（该模型偶尔输出繁体字）。
String cleanLiveTokens(List<String> tokens) {
  final buf = StringBuffer();
  for (final raw in tokens) {
    final wordStart = raw.startsWith('▁');
    final piece = wordStart ? raw.substring(1) : raw;
    if (piece.isEmpty) {
      continue;
    }
    if (!_isCjk(piece) && buf.isNotEmpty && wordStart) {
      buf.write(' ');
    }
    buf.write(piece);
  }
  return toSimplified(buf.toString());
}

/// 中文（含全角符号与扩展区）按码位粗判：码位 ≥ 0x2E80 的 CJK 区块间不留空格。
bool _isCjk(String piece) => piece.runes.every((r) => r >= 0x2E80 && r <= 0x9FFF);
