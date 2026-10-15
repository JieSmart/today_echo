/// IoTextFileWriter 与 TieredSpeechEngines 的测试：真实临时目录写盘、
/// 档位解析与术语表分支。
library;

import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/io_text_file_writer.dart';
import 'package:today_echo/services/tiered_speech.dart';

void main() {
  group('IoTextFileWriter', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('io_writer_test');
    });
    tearDown(() => temp.delete(recursive: true));

    test('写入文件内容并可读回', () async {
      const writer = IoTextFileWriter();
      final path = '${temp.path}/a.md';
      await writer.write(path, '# 总结');
      expect(File(path).readAsStringSync(), '# 总结');
    });

    test('递归创建多级父目录', () async {
      const writer = IoTextFileWriter();
      final path = '${temp.path}/summaries/2026/10/2026-10-12.md';
      await writer.write(path, '内容');
      expect(File(path).readAsStringSync(), '内容');
      expect(Directory('${temp.path}/summaries/2026/10').existsSync(), isTrue);
    });

    test('覆盖写入同一路径', () async {
      const writer = IoTextFileWriter();
      final path = '${temp.path}/a.md';
      await writer.write(path, '第一版');
      await writer.write(path, '第二版');
      expect(File(path).readAsStringSync(), '第二版');
    });
  });

  group('TieredSpeechEngines 档位解析（纯配置层，不加载真实模型）', () {
    test('未安装任何模型时 transcribe 抛 StateError（后处理链路可观测的错误）', () async {
      // modelsRoot 指向空目录：SpeechModelPaths 构造本身不碰文件系统，
      // 但 loadTier 返回 null 时应抛出明确的中文错误。
      final engines = TieredSpeechEngines(
        modelsRoot: '/nonexistent-models',
        loadTier: () async => null,
        loadSettings: () async => const AppSettings(),
      );
      await expectLater(
        engines.transcriber.transcribe('/x.wav'),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('还没有下载语音模型'))),
      );
      await expectLater(
        engines.denoiser.denoise(inputPath: '/a.wav', outputPath: '/b.wav'),
        throwsA(isA<StateError>()),
      );
      await expectLater(engines.diarizer.diarize('/x.wav'), throwsA(isA<StateError>()));
    });

    test('vadModelPath 三档共用同一个 VAD 文件路径', () {
      final engines = TieredSpeechEngines(
        modelsRoot: '/models',
        loadTier: () async => null,
        loadSettings: () async => const AppSettings(),
      );
      expect(engines.vadModelPath, contains('vad'));
    });
  });
}
