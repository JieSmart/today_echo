/// 录制中的实时转写：sherpa-onnx 流式模型（zipformer / paraformer，见实时
/// 字幕目录）封装。
///
/// 喂入已写盘的采样帧（与 [LiveTranscriber] 契约一致），边解码边给出当前
/// 片段的全部转写行：
/// - 文本有变化时通过 [lines] 发出（已定稿行 + 末尾一条 partial 行）；
/// - endpoint（句尾静音约 0.8 秒，或单句超过约 8 秒）到达时当前行定稿
///   （partial=false），下一句话开新行——同传档预设（见 [kEndpointRule2]），
///   实时字幕更快出字；正式转写不受影响（录后整段转写兜底）；
/// - [reset] 供新片段开始时清空行并复位识别状态；
/// - 识别文本做 token 级清洗（见 [cleanLiveTokens]）：中文 token 间去空格、
///   英文按词空格、字节回退 token 解码、统一转简体。
/// - push 接收 AutoRecorder 已条件化的 PCM（唯一增益所有者），这里不再做
///   任何电平归一化——否则会二次放大；VAD 与增益都由上游基于 raw 决定。
///
/// 解码在调用线程同步执行：与 Silero VAD 同粒度（AutoRecorder 逐帧调用）；
/// xlarge 单线程一帧 32ms 解码约十几毫秒（M 系桌面实测），跟不上实时时以
/// 增大延迟换完整性，不丢帧。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart' show EchoLog, LiveTranscriber, LiveUtterance, echoLog;
import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../model_manifest.dart';
import '../native_init.dart';
import 'traditional_to_simplified.dart';

/// 实时字幕端点规则（sherpa-onnx OnlineRecognizerConfig）——同传档预设。
///
/// 只开 `enableEndpoint` 不显式赋值会让三规则全为 0.0（sherpa Rust 侧
/// 默认），表现为「出字但永不切分」，故三值必须显式钉住（测试断言非 0）。
/// rule1 是引擎「无语音容忍」阈值（2.4s，sherpa 标准）；rule2 / rule3 取
/// 同传档：停顿 0.8s 即定稿、单句 8s 强制切——实时字幕更快出字。正式转写
/// 不依赖这些值（录后整段转写兜底）。
const double kEndpointRule1SilenceSeconds = 2.4;
const double kEndpointRule2SilenceSeconds = 0.8;
const double kEndpointRule3UtteranceSeconds = 8.0;

/// 流式实时转写器（OnlineRecognizer + 单个长驻 OnlineStream）。
final class SherpaLiveTranscriber implements LiveTranscriber {
  /// 按实时字幕目录型号构造：zipformer 走 transducer（encoder/decoder/joiner/
  /// tokens 四文件），paraformer 走 paraformer（encoder/decoder/tokens 三文件）。
  /// [dir] 为该型号的模型目录；型号未知或文件不符会抛异常，由调用方降级纯录制。
  ///
  /// 伪流式（pseudo）不经这里构造——它没有流式模型目录，由装配层直接构造
  /// PseudoLiveTranscriber（复用档位离线识别模型）。
  factory SherpaLiveTranscriber.forOption({required LiveAsrOptionDef option, required String dir}) {
    return switch (option.engine) {
      LiveAsrEngine.zipformer => SherpaLiveTranscriber(
        encoderPath: p.join(dir, 'encoder.int8.onnx'),
        decoderPath: p.join(dir, 'decoder.onnx'),
        joinerPath: p.join(dir, 'joiner.int8.onnx'),
        tokensPath: p.join(dir, 'tokens.txt'),
      ),
      LiveAsrEngine.paraformer => SherpaLiveTranscriber.paraformer(
        encoderPath: p.join(dir, 'encoder.int8.onnx'),
        decoderPath: p.join(dir, 'decoder.int8.onnx'),
        tokensPath: p.join(dir, 'tokens.txt'),
      ),
      LiveAsrEngine.pseudo => throw ArgumentError.value(
        option.id,
        'option',
        '伪流式实时字幕不走 sherpa 流式模型（应装配 PseudoLiveTranscriber）',
      ),
    };
  }

  /// zipformer（transducer）型号构造：[encoderPath] / [decoderPath] /
  /// [joinerPath] / [tokensPath] 指向模型的四个文件（encoder int8，
  /// decoder/joiner 官方包原样）。
  factory SherpaLiveTranscriber({
    required String encoderPath,
    required String decoderPath,
    required String joinerPath,
    required String tokensPath,
    int sampleRate = 16000,
    int numThreads = 1,
  }) {
    return SherpaLiveTranscriber._fromConfig(
      modelConfig: sherpa.OnlineModelConfig(
        transducer: sherpa.OnlineTransducerModelConfig(
          encoder: encoderPath,
          decoder: decoderPath,
          joiner: joinerPath,
        ),
        tokens: tokensPath,
        numThreads: numThreads,
        provider: 'cpu',
        debug: false,
        // modelType 留空：sherpa 按模型自带元数据自动识别结构。
      ),
      sampleRate: sampleRate,
    );
  }

  /// paraformer 型号构造（encoder/decoder/tokens 三文件）。
  factory SherpaLiveTranscriber.paraformer({
    required String encoderPath,
    required String decoderPath,
    required String tokensPath,
    int sampleRate = 16000,
    int numThreads = 1,
  }) {
    return SherpaLiveTranscriber._fromConfig(
      modelConfig: sherpa.OnlineModelConfig(
        paraformer: sherpa.OnlineParaformerModelConfig(encoder: encoderPath, decoder: decoderPath),
        tokens: tokensPath,
        numThreads: numThreads,
        provider: 'cpu',
        debug: false,
      ),
      sampleRate: sampleRate,
    );
  }

  SherpaLiveTranscriber._fromConfig({
    required sherpa.OnlineModelConfig modelConfig,
    this.sampleRate = 16000,
  }) {
    ensureSherpaBindings();
    _recognizer = sherpa.OnlineRecognizer(
      sherpa.OnlineRecognizerConfig(
        model: modelConfig,
        enableEndpoint: true,
        rule1MinTrailingSilence: kEndpointRule1SilenceSeconds,
        rule2MinTrailingSilence: kEndpointRule2SilenceSeconds,
        rule3MinUtteranceLength: kEndpointRule3UtteranceSeconds,
      ),
    );
    _stream = _recognizer.createStream();
    echoLog('语音', '实时字幕引擎初始化成功（采样率 $sampleRate）');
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
    // 契约：frame 已由 AutoRecorder 条件化，不再二次归一化。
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
    EchoLog.debug('语音', '实时字幕重置（新片段开始）');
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
    echoLog('语音', '实时字幕引擎已释放（累计 ${_finalLines.length} 条定稿行）');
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

/// 清洗流式识别的 token 序列为可读文本。两种词片风格按整流判定（流里出现
/// `▁` 即 zipformer BPE）：
/// - BPE：`▁` 是词首标记，转为词间空格；无 `▁` 的续片直接续写；
/// - paraformer：无 `▁`，词中续片以 `@@` 结尾（如 `and@@` + `roid` →
///   `android`），去 `@@` 无缝续写；词边界用「上一 token 是否以 @@ 结尾」
///   判定，英文词间补空格；
/// - 中文 token 之间不留空格；
/// - 全文统一繁转简（模型偶尔输出繁体字）。
String cleanLiveTokens(List<String> tokens) {
  final isBpe = tokens.any((t) => t.startsWith('▁') && !t.contains('<0x'));
  final buf = StringBuffer();
  // 上一 token 以 @@ 结尾时为真：当前 token 是同一英文词的续片，不补空格。
  var midWord = false;
  // 缓冲末尾已是空白（模型输出的空白 token）时不再补词间空格，避免双空格。
  var lastWasSpace = false;
  // 字节回退 token（如 <0xE8>）：生僻字按 UTF-8 字节输出，攒齐后一次解码。
  final byteBuf = <int>[];

  void flushBytes() {
    if (byteBuf.isEmpty) {
      return;
    }
    // 只解码完整 UTF-8 序列：一个字的字节在 token 流里总是连续出现，凑不齐
    // 只可能是被 endpoint 切句切碎的残片（无信息量），丢弃而不出替换符。
    final take = _completeUtf8PrefixLength(byteBuf);
    if (take > 0) {
      buf.write(utf8.decode(byteBuf.sublist(0, take)));
      lastWasSpace = false;
      midWord = false;
    }
    byteBuf.clear();
  }

  for (final raw in tokens) {
    if (raw.isEmpty) {
      continue;
    }
    final byteMatch = _byteTokenPattern.firstMatch(raw);
    if (byteMatch != null) {
      byteBuf.add(int.parse(byteMatch.group(1)!, radix: 16));
      continue;
    }
    flushBytes();
    var piece = raw;
    final wordStart = !isBpe || piece.startsWith('▁');
    if (piece.startsWith('▁')) {
      piece = piece.substring(1);
    }
    if (piece.endsWith('@@')) {
      piece = piece.substring(0, piece.length - 2);
    }
    if (piece.isEmpty) {
      continue;
    }
    if (piece.trim().isEmpty) {
      // 模型输出的空白 token 原样保留，也不当作词边界。
      buf.write(piece);
      lastWasSpace = true;
      midWord = false;
      continue;
    }
    if (!_isCjk(piece) && buf.isNotEmpty && wordStart && !midWord && !lastWasSpace) {
      buf.write(' ');
    }
    buf.write(piece);
    lastWasSpace = false;
    midWord = raw.endsWith('@@');
  }
  flushBytes();
  return toSimplified(buf.toString());
}

/// 从字节序列中取出最长完整 UTF-8 前缀的长度（非法首字节处截断）。
int _completeUtf8PrefixLength(List<int> bytes) {
  var i = 0;
  while (i < bytes.length) {
    final b = bytes[i];
    final len = b < 0x80
        ? 1
        : (b >= 0xC2 && b < 0xE0)
        ? 2
        : (b >= 0xE0 && b < 0xF0)
        ? 3
        : (b >= 0xF0 && b < 0xF5)
        ? 4
        : 0;
    if (len == 0 || i + len > bytes.length) {
      return i;
    }
    i += len;
  }
  return i;
}

/// 字节回退 token 的形态：`<0xE8>`（大小写十六进制均可）。
final RegExp _byteTokenPattern = RegExp(r'^<0x([0-9A-Fa-f]{2})>$');

/// 中文（含全角符号与扩展区）按码位粗判：码位 ≥ 0x2E80 的 CJK 区块间不留空格。
bool _isCjk(String piece) => piece.runes.every((r) => r >= 0x2E80 && r <= 0x9FFF);
