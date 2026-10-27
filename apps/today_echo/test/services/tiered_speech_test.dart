/// 远程转写分发测试：开→先走远程；远程失败→回退本机（无模型时报「未下载」）；
/// 关→直接本机，远程服务零请求。
library;

import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/tiered_speech.dart';

void main() {
  group('TieredSpeechEngines 远程转写分发', () {
    late HttpServer server;
    late int port;
    late String baseUrl;
    var hits = 0;
    String? lastAuth;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      port = server.port;
      baseUrl = 'http://127.0.0.1:$port';
      hits = 0;
      lastAuth = null;
      server.listen((req) async {
        hits++;
        lastAuth = req.headers.value(HttpHeaders.authorizationHeader);
        await req.drain<void>();
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({'text': '远程结果'}));
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    Future<(List<Utterance>, Object?)> transcribe(
      AppSettings settings, {
      Future<String?> Function(String key)? loadSecret,
      String? baseUrlOverride,
    }) async {
      final dir = await Directory.systemTemp.createTemp('tiered_dispatch_test');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/seg.wav';
      File(path).writeAsBytesSync([1, 2, 3]); // 内容不重要：本机路径必然抛「未下载模型」

      final engines = TieredSpeechEngines(
        modelsRoot: '${dir.path}/models',
        loadTier: () async => null, // 本机永远没装模型
        loadSettings: () async => settings,
        loadSecret: loadSecret,
      );
      try {
        return (await engines.transcriber.transcribe(path), null);
      } catch (e) {
        return (const <Utterance>[], e);
      }
    }

    test('开关开：走远程拿到结果，不碰本机模型', () async {
      final (utterances, error) = await transcribe(
        AppSettings(asrRemoteEnabled: true, asrBaseUrl: baseUrl),
      );
      expect(error, isNull);
      expect(utterances.single.text, '远程结果');
      expect(hits, 1);
    });

    test('远程失败：回退本机路径（报「未下载模型」）', () async {
      await server.close(force: true);
      final (utterances, error) = await transcribe(
        AppSettings(asrRemoteEnabled: true, asrBaseUrl: 'http://127.0.0.1:$port'),
      );
      expect(error, isA<StateError>());
      expect((error as StateError).message, contains('还没有下载语音模型'));
      expect(utterances, isEmpty);
      expect(hits, 0);
    });

    test('开关关：直接走本机路径，远程服务零请求', () async {
      final (_, error) = await transcribe(
        AppSettings(asrRemoteEnabled: false, asrBaseUrl: baseUrl),
      );
      expect(error, isA<StateError>());
      expect(hits, 0);
    });

    test('baseUrl 为空白：等同关闭，走本机', () async {
      final (_, error) = await transcribe(AppSettings(asrRemoteEnabled: true, asrBaseUrl: '   '));
      expect(error, isA<StateError>());
      expect(hits, 0);
    });

    test('配置了 apiKey：请求带 Bearer 头', () async {
      final (utterances, error) = await transcribe(
        AppSettings(asrRemoteEnabled: true, asrBaseUrl: baseUrl),
        loadSecret: (key) async => key == SecretKeys.asrApiKey ? 'sk-test' : null,
      );
      expect(error, isNull);
      expect(utterances.single.text, '远程结果');
      expect(lastAuth, 'Bearer sk-test');
    });

    test('未配置 apiKey：请求不带 Authorization 头', () async {
      await transcribe(AppSettings(asrRemoteEnabled: true, asrBaseUrl: baseUrl));
      expect(lastAuth, isNull);
    });
  });
}
