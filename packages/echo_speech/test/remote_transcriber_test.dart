import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

/// 不走环境代理的 Dio：dart:io 的 HttpClient 默认按 HTTP_PROXY 等环境变量找代理，
/// 本机若设了代理，127.0.0.1 死端口会被代理拦成 502，连接拒绝用例就测不出来了。
/// 全部用例显式注入 DIRECT，让测试结果只取决于本机回环，不取决于 shell 环境。
RemoteTranscriber buildTranscriber({required String baseUrl, String? apiKey}) {
  final dio =
      Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(minutes: 10),
          ),
        )
        ..httpClientAdapter = IOHttpClientAdapter(
          createHttpClient: () => HttpClient()..findProxy = (_) => 'DIRECT',
        );
  return RemoteTranscriber(baseUrl: baseUrl, apiKey: apiKey, dio: dio);
}

/// 造一个最小的 16kHz 单声道 PCM16 WAV（默认 1 秒、16000 个采样）。
List<int> wavBytes({int samples = 16000, int sampleRate = 16000}) {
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
  u32(sampleRate);
  u32(sampleRate * 2); // byteRate = sampleRate * blockAlign
  u16(2); // blockAlign
  u16(16); // 位深
  fourcc('data');
  u32(dataSize);
  bytes.add(Uint8List(dataSize));
  return bytes.takeBytes();
}

void main() {
  group('RemoteTranscriber', () {
    late HttpServer server;
    late String baseUrl;
    late Future<void> Function(HttpRequest, List<int>) handle;
    final received =
        <({String method, String path, String? auth, List<int> body, String? contentType})>[];

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUrl = 'http://127.0.0.1:${server.port}';
      handle = (req, body) async {
        req.response.statusCode = 404;
        req.response.write('not found');
        await req.response.close();
      };
      received.clear();
      server.listen((req) async {
        final body = await req.fold<List<int>>(<int>[], (acc, chunk) => acc..addAll(chunk));
        received.add((
          method: req.method,
          path: req.uri.path,
          auth: req.headers.value(HttpHeaders.authorizationHeader),
          body: body,
          contentType: req.headers.contentType?.toString(),
        ));
        await handle(req, body);
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    Future<void> reply(int status, Object json) async {
      handle = (req, _) async {
        req.response.statusCode = status;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(json));
        await req.response.close();
      };
    }

    Future<(List<Utterance>, dynamic)> runTranscribe({
      String? apiKey,
      String? baseUrlOverride,
      List<int> wav = const [],
      bool writeRealWav = true,
    }) async {
      final dir = await Directory.systemTemp.createTemp('remote_asr_test');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/seg.wav';
      File(path).writeAsBytesSync(writeRealWav ? wavBytes() : (wav.isEmpty ? [1, 2, 3] : wav));
      final t = buildTranscriber(baseUrl: baseUrlOverride ?? baseUrl, apiKey: apiKey);
      try {
        return (await t.transcribe(path), null);
      } catch (e) {
        return (<Utterance>[], e);
      }
    }

    test('成功：整段文本拼成覆盖全片的单句，时长取自 WAV 头而非 duration_ms', () async {
      await reply(200, {'text': '你好世界', 'duration_ms': 999, 'infer_ms': 5});
      final (utterances, error) = await runTranscribe();
      expect(error, isNull);
      expect(utterances, hasLength(1));
      expect(utterances.single.text, '你好世界');
      expect(utterances.single.start, Duration.zero);
      expect(utterances.single.end, const Duration(seconds: 1));
    });

    test('请求打到 /v1/asr，multipart 携带 WAV 字节；带 apiKey 时发 Bearer 头', () async {
      await reply(200, {'text': 'ok'});
      final (utterances, error) = await runTranscribe(apiKey: 'k1');
      expect(error, isNull);
      expect(utterances.single.text, 'ok');
      expect(received, hasLength(1));
      final req = received.single;
      expect(req.method, 'POST');
      expect(req.path, '/v1/asr');
      expect(req.auth, 'Bearer k1');
      expect(req.contentType, startsWith('multipart/form-data'));
      expect(utf8.decode(req.body, allowMalformed: true), contains('WAVE'));
    });

    test('不带 apiKey 时无 Authorization 头', () async {
      await reply(200, {'text': 'ok'});
      await runTranscribe();
      expect(received.single.auth, isNull);
    });

    test('baseUrl 尾斜杠不影响端点路径', () async {
      await reply(200, {'text': 'ok'});
      await runTranscribe(baseUrlOverride: '$baseUrl/');
      expect(received.single.path, '/v1/asr');
    });

    test('非 200 抛 RemoteAsrException，消息并入服务端 error 字段', () async {
      await reply(400, {'error': 'pcm byte length must be a positive even number'});
      final (_, error) = await runTranscribe();
      expect(error, isA<RemoteAsrException>());
      final e = error as RemoteAsrException;
      expect(e.statusCode, 400);
      expect(e.message, contains('pcm byte length'));
    });

    test('200 但返回体不是约定 JSON 时抛格式异常', () async {
      handle = (req, _) async {
        req.response.statusCode = 200;
        req.response.write('<html>gateway</html>');
        await req.response.close();
      };
      final (_, error) = await runTranscribe();
      expect(error, isA<RemoteAsrException>());
      expect((error as RemoteAsrException).message, contains('JSON'));
    });

    test('服务不可达（连接拒绝）抛无状态码的 RemoteAsrException', () async {
      final dead = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = dead.port;
      await dead.close();
      final (_, error) = await runTranscribe(baseUrlOverride: 'http://127.0.0.1:$port');
      expect(error, isA<RemoteAsrException>());
      expect((error as RemoteAsrException).statusCode, isNull);
    });

    test('服务返回空文本（整段无语音）时得到空文字稿', () async {
      await reply(200, {'text': ''});
      final (utterances, error) = await runTranscribe();
      expect(error, isNull);
      expect(utterances, isEmpty);
    });

    test('WAV 头解析失败时回退 duration_ms', () async {
      await reply(200, {'text': '回退', 'duration_ms': 2000});
      final (utterances, error) = await runTranscribe(writeRealWav: false);
      expect(error, isNull);
      expect(utterances.single.end, const Duration(seconds: 2));
    });
  });
}
