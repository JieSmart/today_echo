/// ChunkedRemoteTranscriber 的分段上传逻辑测试：注入假分块准备器（不碰原生
/// VAD），HTTP 层用本地 HttpServer 假冒远程 ASR，按请求序号回包。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

/// 造一个最小的 16kHz 单声道 PCM16 WAV（默认 1 秒、16000 个采样）。
List<int> wavBytes({int samples = 16000}) {
  final dataSize = samples * 2;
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
  u32(36 + dataSize);
  fourcc('WAVE');
  fourcc('fmt ');
  u32(16);
  u16(1); // PCM
  u16(1); // 单声道
  u32(16000);
  u32(32000);
  u16(2);
  u16(16);
  fourcc('data');
  u32(dataSize);
  bytes.add(Uint8List(dataSize));
  return bytes.takeBytes();
}

void main() {
  late HttpServer server;
  late String baseUrl;
  final received = <List<int>>[];
  // 按请求序号回包：缺省 200 + {'text': '段<序号>'}；可覆写为 (状态码, body)。
  final replies = <int, (int, Object?)>{};

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    received.clear();
    replies.clear();
    var hits = 0;
    server.listen((req) async {
      final index = hits++;
      final body = await req.fold<List<int>>(<int>[], (acc, chunk) => acc..addAll(chunk));
      received.add(body);
      final (status, payload) = replies[index] ?? (200, {'text': '段$index'});
      req.response.statusCode = status;
      if (payload != null) {
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(payload));
      }
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  /// 假分块准备器：把 (startSample, sampleCount) 列表写成真实 PCM16 WAV 分块；
  /// [onPrepare] 记录拿到的临时目录；[throwInstead] 非空时抛出以模拟准备失败。
  ChunkPreparer fakePreparer(
    List<(int, int)> spans, {
    void Function(String tempDir)? onPrepare,
    Object? throwInstead,
  }) {
    return (wavPath, tempDir) async {
      onPrepare?.call(tempDir);
      final error = throwInstead;
      if (error != null) {
        throw error;
      }
      return [
        for (var i = 0; i < spans.length; i++)
          () {
            final path = '$tempDir/chunk_$i.wav';
            writePcm16MonoWav(path, Float32List(spans[i].$2), 16000);
            return (startSample: spans[i].$1, sampleCount: spans[i].$2, path: path);
          }(),
      ];
    };
  }

  Future<List<Utterance>> run({required ChunkPreparer preparer, int fileSamples = 16000}) async {
    final dir = await Directory.systemTemp.createTemp('chunked_remote_test');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/seg.wav';
    File(path).writeAsBytesSync(wavBytes(samples: fileSamples));
    return ChunkedRemoteTranscriber(
      remote: RemoteTranscriber(baseUrl: baseUrl),
      vadModelPath: 'unused',
      prepareChunks: preparer,
    ).transcribe(path);
  }

  test('多段：逐段上传，文本按段起点还原成多句绝对时间', () async {
    final tempDirs = <String>[];
    final utterances = await run(
      preparer: fakePreparer(const [(16000, 32000), (64000, 16000)], onPrepare: tempDirs.add),
    );
    expect(utterances, hasLength(2));
    expect(utterances[0].text, '段0');
    expect(utterances[0].start, const Duration(seconds: 1));
    expect(utterances[0].end, const Duration(seconds: 3));
    expect(utterances[1].text, '段1');
    expect(utterances[1].start, const Duration(seconds: 4));
    expect(utterances[1].end, const Duration(seconds: 5));
    expect(received, hasLength(2));
    for (final body in received) {
      expect(utf8.decode(body, allowMalformed: true), contains('WAVE'));
    }
    // 临时分块目录已清理。
    expect(tempDirs, hasLength(1));
    expect(Directory(tempDirs.single).existsSync(), isFalse);
  });

  test('单段：一条句子，边界即该段时间', () async {
    final utterances = await run(preparer: fakePreparer(const [(8000, 8000)]));
    expect(utterances, hasLength(1));
    expect(utterances.single.start, const Duration(milliseconds: 500));
    expect(utterances.single.end, const Duration(seconds: 1));
    expect(received, hasLength(1));
  });

  test('零段（整段无语音）：不发请求，结果为空', () async {
    final utterances = await run(preparer: fakePreparer(const []));
    expect(utterances, isEmpty);
    expect(received, isEmpty);
  });

  test('空文本段被丢弃，不出空句子', () async {
    replies[0] = (200, {'text': ''});
    final utterances = await run(preparer: fakePreparer(const [(16000, 16000), (48000, 16000)]));
    expect(utterances, hasLength(1));
    expect(utterances.single.text, '段1');
    expect(utterances.single.start, const Duration(seconds: 3));
  });

  test('某段上传失败：抛 RemoteAsrException，临时目录已清理', () async {
    final tempDirs = <String>[];
    replies[1] = (400, {'error': 'boom'});
    await expectLater(
      run(preparer: fakePreparer(const [(16000, 16000), (48000, 16000)], onPrepare: tempDirs.add)),
      throwsA(isA<RemoteAsrException>()),
    );
    expect(tempDirs, hasLength(1));
    expect(Directory(tempDirs.single).existsSync(), isFalse);
  });

  test('分段准备失败：回退整片直传，句子覆盖全片', () async {
    final utterances = await run(
      preparer: fakePreparer(const [], throwInstead: StateError('VAD 不可用')),
      fileSamples: 48000,
    );
    expect(utterances, hasLength(1));
    expect(utterances.single.start, Duration.zero);
    expect(utterances.single.end, const Duration(seconds: 3));
    expect(received, hasLength(1));
    // 直传的是原始文件而非分块（multipart 文件名判别）。
    expect(utf8.decode(received.single, allowMalformed: true), contains('seg.wav'));
  });

  test('音频文件不存在：抛 StateError，不发请求', () async {
    await expectLater(
      ChunkedRemoteTranscriber(
        remote: RemoteTranscriber(baseUrl: baseUrl),
        vadModelPath: 'unused',
        prepareChunks: fakePreparer(const []),
      ).transcribe('/nonexistent/seg.wav'),
      throwsA(isA<StateError>()),
    );
    expect(received, isEmpty);
  });
}
