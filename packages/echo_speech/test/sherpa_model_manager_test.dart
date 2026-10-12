/// SherpaModelManager 的单元测试：用假下载器与假模型清单验证
/// 下载 → 校验大小 → 解压 → 原子发布 → 就绪的完整流程与失败清理。
library;

import 'dart:io';

import 'package:archive/archive.dart';
import 'package:echo_core/echo_core.dart' show ModelDownloadProgress, SpeechModelKind;
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 可编程的假下载器：按 URL 返回内容，分多次发进度，记录调用。
final class FakeDownloader implements ModelDownloader {
  FakeDownloader(this.contents);

  /// url → 文件内容。
  final Map<String, List<int>> contents;

  int callCount = 0;

  @override
  Stream<int> download({required String url, required String savePath}) async* {
    callCount++;
    final bytes = contents[url];
    if (bytes == null) {
      throw StateError('假下载器没有配置 $url');
    }
    // 模拟分三段到达。
    for (var i = 0; i < bytes.length; i += 1) {
      yield i + 1;
    }
    await File(savePath).parent.create(recursive: true);
    await File(savePath).writeAsBytes(bytes, flush: true);
  }
}

/// 构造假 tar.bz2（成员名 → 内容）。
List<int> fakeTarBz2(Map<String, List<int>> members) {
  final archive = Archive();
  for (final entry in members.entries) {
    archive.add(ArchiveFile.bytes(entry.key, entry.value));
  }
  return BZip2Encoder().encode(TarEncoder().encode(archive));
}

/// 测试用小模型清单：vad 单文件 + asr 归档。
Map<SpeechModelKind, SpeechModelSpec> fakeSpecs() => {
  SpeechModelKind.vad: SpeechModelSpec(
    kind: SpeechModelKind.vad,
    url: 'https://example.invalid/silero_vad.onnx',
    expectedBytes: 8,
    requiredFiles: ['silero_vad.onnx'],
  ),
  SpeechModelKind.asr: SpeechModelSpec(
    kind: SpeechModelKind.asr,
    url: 'https://example.invalid/asr.tar.bz2',
    expectedBytes: fakeTarBz2({
      'fake-sense-voice/model.int8.onnx': [1, 2, 3],
      'fake-sense-voice/tokens.txt': [4, 5],
      'fake-sense-voice/test_wavs/zh.wav': [6, 7, 8],
    }).length,
    archiveRoot: 'fake-sense-voice',
    requiredFiles: ['fake-sense-voice/model.int8.onnx', 'fake-sense-voice/tokens.txt'],
  ),
};

void main() {
  late Directory tempRoot;
  late FakeDownloader downloader;
  late SherpaModelManager manager;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('echo_speech_test_');
    downloader = FakeDownloader({
      'https://example.invalid/silero_vad.onnx': [9, 8, 7, 6, 5, 4, 3, 2],
      'https://example.invalid/asr.tar.bz2': fakeTarBz2({
        'fake-sense-voice/model.int8.onnx': [1, 2, 3],
        'fake-sense-voice/tokens.txt': [4, 5],
        'fake-sense-voice/test_wavs/zh.wav': [6, 7, 8],
      }),
    });
    manager = SherpaModelManager(
      modelsRoot: tempRoot.path,
      specs: fakeSpecs(),
      downloader: downloader,
    );
  });

  tearDown(() {
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  group('初始状态', () {
    test('isReady 为 false，各 kind 未就绪', () async {
      expect(await manager.isReady(), isFalse);
      expect(manager.isKindReady(SpeechModelKind.vad), isFalse);
      expect(manager.isKindReady(SpeechModelKind.asr), isFalse);
    });
  });

  group('ensureAll', () {
    test('下载 → 解压 → 就绪，文件落在 <root>/<kind>/ 下', () async {
      final progress = await manager.ensureAll().toList();

      expect(await manager.isReady(), isTrue);
      expect(File(p.join(tempRoot.path, 'vad', 'silero_vad.onnx')).readAsBytesSync(), [
        9,
        8,
        7,
        6,
        5,
        4,
        3,
        2,
      ]);
      expect(
        File(p.join(tempRoot.path, 'asr', 'fake-sense-voice', 'tokens.txt')).readAsBytesSync(),
        [4, 5],
      );
      // 归档之外的成员不落盘（按 archiveRoot 过滤）。
      expect(
        File(p.join(tempRoot.path, 'asr', 'fake-sense-voice', 'test_wavs')).existsSync(),
        isFalse,
      );

      // 两个 kind 各有一条终态进度事件，received == total == expected。
      final finals = progress.where((e) => e.receivedBytes == e.totalBytes).toList();
      expect(finals.map((e) => e.kind), containsAll([SpeechModelKind.vad, SpeechModelKind.asr]));
      for (final e in progress) {
        expect(e.totalBytes, greaterThan(0));
        expect(e.receivedBytes, lessThanOrEqualTo(e.totalBytes));
      }
    });

    test('已就绪的模型跳过下载', () async {
      await manager.ensureAll().drain<void>();
      expect(downloader.callCount, 2);

      await manager.ensureAll().drain<void>();
      expect(downloader.callCount, 2, reason: '第二次不应再下载');
      expect(await manager.isReady(), isTrue);
    });

    test('下载大小不符 → 报错且清理临时目录', () async {
      downloader.contents['https://example.invalid/silero_vad.onnx'] = [1, 2, 3];

      await expectLater(manager.ensureAll().drain<void>(), throwsA(isA<SpeechModelException>()));
      expect(Directory(p.join(tempRoot.path, '.tmp')).existsSync(), isFalse);
      expect(Directory(p.join(tempRoot.path, 'vad')).existsSync(), isFalse);
    });

    test('下载中途失败 → 报错且清理临时目录', () async {
      downloader.contents.remove('https://example.invalid/silero_vad.onnx');

      await expectLater(manager.ensureAll().drain<void>(), throwsA(isA<StateError>()));
      expect(Directory(p.join(tempRoot.path, '.tmp')).existsSync(), isFalse);
    });

    test('上次失败留下的 .tmp 会在下次 ensureAll 时被清理后重试', () async {
      // 先制造一次失败。
      downloader.contents['https://example.invalid/silero_vad.onnx'] = [1];
      await expectLater(manager.ensureAll().drain<void>(), throwsA(isA<SpeechModelException>()));

      // 恢复正确内容后重试成功。
      downloader.contents['https://example.invalid/silero_vad.onnx'] = [9, 8, 7, 6, 5, 4, 3, 2];
      await manager.ensureAll().drain<void>();
      expect(await manager.isReady(), isTrue);
    });

    test('进度事件按下载进度递增', () async {
      final vadProgress = <ModelDownloadProgress>[];
      await for (final event in manager.ensureAll()) {
        if (event.kind == SpeechModelKind.vad) {
          vadProgress.add(event);
        }
      }
      // 假下载器逐字节发进度。
      expect(vadProgress.map((e) => e.receivedBytes).toList(), [
        1, 2, 3, 4, 5, 6, 7, 8, // 下载中的事件
        8, // 发布完成的终态事件
      ]);
    });
  });
}
