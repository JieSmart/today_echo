/// 转写/分离失败路径：WAV 缺失/损坏/截断、模型文件缺失或截断（ONNX 加载前的
/// 可读错误）、多路转写前置检查，以及原生库回退目录选择（含完全缺失返回 null）。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

/// 最小 16 kHz 单声道 PCM16 WAV（全静音）。
Uint8List pcm16Wav({int samples = 1600, int sampleRate = 16000}) {
  final dataSize = samples * 2;
  final bytes = BytesBuilder();
  void fourcc(String s) => bytes.add(ascii.encode(s));
  void u32(int v) => bytes.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void u16(int v) => bytes.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
  fourcc('RIFF');
  u32(36 + dataSize);
  fourcc('WAVE');
  fourcc('fmt ');
  u32(16);
  u16(1);
  u16(1);
  u32(sampleRate);
  u32(sampleRate * 2);
  u16(2);
  u16(16);
  fourcc('data');
  u32(dataSize);
  bytes.add(Uint8List(dataSize));
  return bytes.takeBytes();
}

void main() {
  late Directory temp;
  late String wavPath;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('echo_speech_failure_');
    wavPath = '${temp.path}/audio.wav';
    File(wavPath).writeAsBytesSync(pcm16Wav());
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  group('TieredTranscriber 输入预检', () {
    test('WAV 不存在：给出可读原因，不进入原生识别', () async {
      final transcriber = TieredTranscriber(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        transcriber.transcribe('${temp.path}/missing.wav'),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('音频文件不存在'))),
      );
    });

    test('WAV 只有垃圾内容：报「损坏/不是有效 RIFF」，不产出空稿', () async {
      File(wavPath).writeAsStringSync('this is not a wave file at all'.padRight(100, '!'));
      final transcriber = TieredTranscriber(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        transcriber.transcribe(wavPath),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('音频文件损坏'), contains('RIFF')),
          ),
        ),
      );
    });

    test('WAV 头被截断（<44 字节）：报 WAV 头不完整', () async {
      File(wavPath).writeAsBytesSync(pcm16Wav().sublist(0, 20));
      final transcriber = TieredTranscriber(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        transcriber.transcribe(wavPath),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('WAV 头不完整'))),
      );
    });

    test('模型文件不存在：一次列出缺失文件，提示重新下载，不进入原生加载', () async {
      final transcriber = TieredTranscriber(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        transcriber.transcribe(wavPath),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('本机转写模型缺失或损坏'), contains('重新下载')),
          ),
        ),
      );
    });

    test('模型文件被截断（ONNX 过小）：按损坏处理，不进入原生加载', () async {
      final paths = SpeechModelPaths('${temp.path}/models', ModelTier.medium);
      for (final path in paths.transcriptionModelFiles) {
        if (path.endsWith('.onnx')) {
          File(path).createSync(recursive: true);
          File(path).writeAsBytesSync(List<int>.filled(64, 7));
        } else {
          File(path).createSync(recursive: true);
          File(path).writeAsStringSync('tokens');
        }
      }
      final transcriber = TieredTranscriber(paths: paths);
      await expectLater(
        transcriber.transcribe(wavPath),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('本机转写模型缺失或损坏'), contains('model.int8.onnx')),
          ),
        ),
      );
    });

    test('多路转写：原始音频损坏时在启动 isolate 前失败', () async {
      File(wavPath).writeAsStringSync('bad');
      final transcriber = TieredTranscriber(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        transcriber.transcribeMultiPass(rawPath: wavPath),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('音频文件损坏'))),
      );
    });

    test('多路转写：原始音频路径为空时明确拒绝（只剩降噪版不足以多路）', () async {
      final transcriber = TieredTranscriber(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        transcriber.transcribeMultiPass(rawPath: ''),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('原始音频已被清理'))),
      );
    });

    test('非 16 kHz WAV：模型缺失也先报采样率不支持的 ArgumentError', () async {
      File(wavPath).writeAsBytesSync(pcm16Wav(sampleRate: 44100, samples: 4410));
      // 先过模型预检，再由 isolate 内 readWave 报采样率错误；模型缺失会先挡住，
      // 所以这里用最小合法文件布局（内容不参与采样率检查），确保走到采样率检查。
      final paths = SpeechModelPaths('${temp.path}/models', ModelTier.medium);
      for (final path in paths.transcriptionModelFiles) {
        if (path.endsWith('.onnx')) {
          File(path).createSync(recursive: true);
          File(path).writeAsBytesSync(List<int>.filled(2048, 7));
        } else {
          File(path).createSync(recursive: true);
          File(path).writeAsStringSync('tokens');
        }
      }
      await expectLater(
        TieredTranscriber(paths: paths).transcribe(wavPath),
        throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains('44100'))),
      );
    });
  });

  group('SherpaDiarizer 输入预检', () {
    test('WAV 不存在：给出可读原因，不进入原生分离', () async {
      final diarizer = SherpaDiarizer(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        diarizer.diarize('${temp.path}/missing.wav'),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('音频文件不存在'))),
      );
    });

    test('WAV 损坏：报音频损坏，不返回「单人」假结果', () async {
      File(wavPath).writeAsStringSync('not wave');
      final diarizer = SherpaDiarizer(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        diarizer.diarize(wavPath),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('音频文件损坏'))),
      );
    });

    test('分离模型缺失：报模型缺失/损坏，提示重新下载', () async {
      final diarizer = SherpaDiarizer(
        paths: SpeechModelPaths('${temp.path}/models', ModelTier.medium),
      );
      await expectLater(
        diarizer.diarize(wavPath),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('说话人分离模型缺失或损坏'), contains('重新下载')),
          ),
        ),
      );
    });
  });

  group('原生库回退选择', () {
    test('SHERPA_ONNX_PATH 有效时优先使用', () {
      final path = selectFallbackLibPath(
        override: '/custom/sherpa',
        home: '/home/u',
        directoryExists: (p) => p == '/custom/sherpa',
        hostedEntries: const ['sherpa_onnx_macos-1.0.0'],
      );
      expect(path, '/custom/sherpa');
    });

    test('覆盖路径不存在时回落到 pub-cache 最高版本', () {
      final path = selectFallbackLibPath(
        override: '/custom/missing',
        home: '/home/u',
        directoryExists: (p) =>
            p == '/home/u/.pub-cache/hosted/pub.dev/sherpa_onnx_macos-2.0.0/macos',
        hostedEntries: const ['sherpa_onnx_macos-1.0.0', 'sherpa_onnx_macos-2.0.0'],
      );
      expect(path, '/home/u/.pub-cache/hosted/pub.dev/sherpa_onnx_macos-2.0.0/macos');
    });

    test('原生库完全缺失：返回 null（上层据此报「无法定位原生库」而不是静默空结果）', () {
      expect(
        selectFallbackLibPath(
          override: null,
          home: '/home/u',
          directoryExists: (_) => false,
          hostedEntries: const ['sherpa_onnx_macos-1.0.0'],
        ),
        isNull,
      );
      expect(
        selectFallbackLibPath(
          override: null,
          home: null,
          directoryExists: (_) => true,
          hostedEntries: const [],
        ),
        isNull,
      );
      expect(
        selectFallbackLibPath(
          override: null,
          home: '/home/u',
          directoryExists: (_) => true,
          hostedEntries: const ['unrelated-1.0.0'],
        ),
        isNull,
      );
    });

    test('真实环境下能定位到当前平台的 sherpa_onnx_macos 目录', () {
      final path = resolveFallbackLibPath();
      expect(path, isNotNull, reason: '测试机应已安装 sherpa_onnx_macos');
      expect(Directory(path!).existsSync(), isTrue);
      expect(path, contains('sherpa_onnx_macos-'));
    });
  });
}
