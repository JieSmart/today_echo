/// RemoteLiveTranscriber 的流式协议测试：本地起假服务端（HttpServer +
/// WebSocketTransformer，脚本化回 committed/pending/final），不需要真网络
/// 与 .models 夹具。覆盖：PCM 分包编码、partial 行映射、reset 收口、
/// 断线重连整段重发与显示去重。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:echo_core/echo_core.dart';
import 'package:echo_speech/echo_speech.dart';
import 'package:flutter_test/flutter_test.dart';

/// 假服务端上的一条 WebSocket 连接（收到的帧与握手信息都留档供断言）。
final class _FakeConnection {
  late WebSocket ws;
  late Uri uri;
  late String? auth;

  final binary = <Uint8List>[];
  final text = <String>[];
}

void main() {
  group('RemoteLiveTranscriber', () {
    late HttpServer server;
    final connections = <_FakeConnection>[];

    /// 连接建立时的脚本（服务端主动下发帧）。
    void Function(_FakeConnection conn)? onConnect;

    /// 收到客户端消息时的脚本（如收到 flush 回 final、按帧断线）。
    void Function(_FakeConnection conn, dynamic data)? onData;

    setUp(() async {
      connections.clear();
      onConnect = null;
      onData = null;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final ws = await WebSocketTransformer.upgrade(req);
        final conn = _FakeConnection()
          ..ws = ws
          ..uri = req.uri
          ..auth = req.headers.value(HttpHeaders.authorizationHeader);
        connections.add(conn);
        onConnect?.call(conn);
        ws.listen((data) {
          if (data is List<int>) {
            conn.binary.add(Uint8List.fromList(data));
          } else if (data is String) {
            conn.text.add(data);
          }
          onData?.call(conn, data);
        });
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    RemoteLiveTranscriber makeTranscriber({String? apiKey}) => RemoteLiveTranscriber(
      // http 前缀走 ws:// 的推导路径，顺带覆盖地址推导。
      baseUrl: 'http://127.0.0.1:${server.port}',
      apiKey: apiKey,
      // 退避缩短到毫秒级，重连用例不必等真实 1s。
      reconnectBaseDelay: const Duration(milliseconds: 20),
      maxReconnectDelay: const Duration(milliseconds: 80),
    );

    // 订阅须先于触发（控制器是 sync broadcast，事后订阅收不到已发事件）。
    Future<List<LiveUtterance>> nextLines(RemoteLiveTranscriber t) {
      final done = Completer<List<LiveUtterance>>();
      late final StreamSubscription<List<LiveUtterance>> sub;
      sub = t.lines.listen(done.complete);
      done.future.whenComplete(sub.cancel);
      return done.future.timeout(const Duration(seconds: 5));
    }

    Future<void> waitUntil(bool Function() cond) async {
      final sw = Stopwatch()..start();
      while (!cond()) {
        if (sw.elapsed > const Duration(seconds: 5)) {
          fail('等待条件超时');
        }
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    /// 一帧 [n] 个相同采样（16kHz）。
    Float32List frameOf(int n, [double value = 1.0]) => Float32List(n)..fillRange(0, n, value);

    test('push 攒约 160ms 发一包二进制，编码为 16-bit LE PCM；地址与 lang 正确', () async {
      final t = makeTranscriber();
      t
        ..push(frameOf(1280, 1.0))
        ..push(frameOf(1280, -1.0));
      await waitUntil(() => connections.isNotEmpty && connections.first.binary.isNotEmpty);

      final conn = connections.first;
      expect(conn.uri.path, '/v1/asr/ws');
      expect(conn.uri.queryParameters['lang'], 'Chinese');
      expect(conn.binary, hasLength(1));
      final pcm = conn.binary.single;
      expect(pcm.length, 2560 * 2);
      final data = ByteData.sublistView(pcm);
      expect(data.getInt16(0, Endian.little), 32767); // 1.0
      expect(data.getInt16(2 * 1280, Endian.little), -32767); // -1.0
      t.dispose();
    });

    test('apiKey 非空时握手带 Bearer 头；为空时不带', () async {
      final t = makeTranscriber(apiKey: 'k1');
      t.push(frameOf(2560));
      await waitUntil(() => connections.isNotEmpty);
      expect(connections.first.auth, 'Bearer k1');

      final t2 = makeTranscriber();
      t2.push(frameOf(2560));
      await waitUntil(() => connections.length >= 2);
      expect(connections[1].auth, isNull);
      t.dispose();
      t2.dispose();
    });

    test('partial 映射：committed 切 final 行，pending 作末尾 partial 行', () async {
      final t = makeTranscriber();
      onConnect = (c) =>
          c.ws.add(jsonEncode({'type': 'partial', 'committed': '今天天气很好。我们去了', 'pending': '公园里'}));
      final f1 = nextLines(t);
      t.push(frameOf(2560));
      final lines1 = await f1;
      expect(lines1, hasLength(2));
      expect(lines1[0].text, '今天天气很好。');
      expect(lines1[0].partial, isFalse);
      expect(lines1[0].start, const Duration(milliseconds: 160)); // 2560 采样
      expect(lines1[1].text, '我们去了公园里');
      expect(lines1[1].partial, isTrue);

      final f2 = nextLines(t);
      connections.first.ws.add(
        jsonEncode({'type': 'partial', 'committed': '今天天气很好。我们去了公园，', 'pending': '很开心'}),
      );
      final lines2 = await f2;
      // 逗号不是句末标点：committed 残余与 pending 同属末尾 partial 行。
      expect(lines2, hasLength(2));
      expect(lines2[0].text, '今天天气很好。');
      expect(lines2[0].partial, isFalse);
      expect(lines2[1].text, '我们去了公园，很开心');
      expect(lines2[1].partial, isTrue);
      t.dispose();
    });

    test('reset：先定稿发出全 final 行，flush 的 final 补尾字重发一次，最后空表', () async {
      final t = makeTranscriber();
      onConnect = (c) =>
          c.ws.add(jsonEncode({'type': 'partial', 'committed': '今天天气。明天', 'pending': '再说'}));
      final f1 = nextLines(t);
      t.push(frameOf(2560));
      await f1;

      // flush 后服务端补出尾字「了」。
      onData = (c, data) {
        if (data == 'flush') {
          c.ws.add(jsonEncode({'type': 'final', 'committed': '今天天气。明天再说了', 'pending': ''}));
        }
      };
      final events = <List<LiveUtterance>>[];
      final sub = t.lines.listen(events.add);
      t.reset();
      await waitUntil(() => events.length >= 3);

      expect(connections.first.text, contains('flush'));
      expect(events[0], hasLength(2));
      expect(events[0][0].text, '今天天气。');
      expect(events[0][0].partial, isFalse);
      expect(events[0][1].text, '明天再说'); // 尾句先定稿保住显示
      expect(events[0][1].partial, isFalse);
      expect(events[1][1].text, '明天再说了'); // final 补上的尾字并入再发
      expect(events[1][1].partial, isFalse);
      expect(events[2], isEmpty); // 契约：reset 发空表

      // reset 后新 push 属于新片段：新连接、缓冲从零开始，不混旧连接。
      t.push(frameOf(2560, 0.5));
      await waitUntil(() => connections.length >= 2 && connections[1].binary.isNotEmpty);
      expect(connections[1].binary.single.length, 5120);
      await sub.cancel();
      t.dispose();
    });

    test('断线重连：整段缓冲从头重发（含断线期间的帧），committed 续接不重复', () async {
      final t = makeTranscriber();
      onConnect = (c) {
        if (identical(c, connections.first)) {
          c.ws.add(jsonEncode({'type': 'partial', 'committed': '一二三', 'pending': '四'}));
        } else {
          c.ws.add(jsonEncode({'type': 'partial', 'committed': '一二三四五', 'pending': ''}));
        }
      };
      onData = (c, _) {
        // 第一条连接收到客户端数据后立即断线，触发退避重连。
        if (identical(c, connections.first)) {
          c.ws.close();
        }
      };
      // 持续收集行事件：partial2 可能在重连观察点之前就被处理，事后订阅收不到。
      final events = <List<LiveUtterance>>[];
      final sub = t.lines.listen(events.add);
      t.push(frameOf(2560));
      await waitUntil(() => events.isNotEmpty);
      expect(events.single.single.text, '一二三四');
      expect(events.single.single.partial, isTrue);

      // 客户端感知断线并重连（第二条连接出现）后，新 push 必然落在重连后的
      // 缓冲/新连接上，断言不依赖竞态时序。
      await waitUntil(() => connections.length >= 2);
      t.push(frameOf(2560, 0.5));
      await waitUntil(() => connections[1].binary.length >= 2);

      // 整段重发：第二条连接从片段开头收全量（首包与第一条连接一致），再接新帧。
      final resent = connections[1].binary;
      expect(resent, hasLength(2));
      expect(resent[0], connections.first.binary.first);
      expect(resent[0].length, 5120);
      expect(resent[1].length, 5120);

      await waitUntil(() => events.length >= 2);
      final lines2 = events.last;
      expect(lines2.single.text, '一二三四五'); // 续接「四五」，不与已显示重复
      expect(lines2.single.partial, isTrue);
      expect(lines2.single.start, const Duration(milliseconds: 160)); // 行 start 不回改
      await sub.cancel();
      t.dispose();
    });

    test('前缀不一致（服务端重算）：按字数差续接，字不丢', () async {
      final t = makeTranscriber();
      onConnect = (c) {
        if (identical(c, connections.first)) {
          c.ws.add(jsonEncode({'type': 'partial', 'committed': '一二三', 'pending': ''}));
        } else {
          // 重算后开头变了（前缀不一致）：按已确认字数取差集续接。
          c.ws.add(jsonEncode({'type': 'partial', 'committed': '四五六七八', 'pending': ''}));
        }
      };
      onData = (c, _) {
        if (identical(c, connections.first)) {
          c.ws.close();
        }
      };
      final events = <List<LiveUtterance>>[];
      final sub = t.lines.listen(events.add);
      t.push(frameOf(2560));
      await waitUntil(() => events.isNotEmpty);
      expect(events.single.single.text, '一二三');

      await waitUntil(() => connections.length >= 2);
      await waitUntil(() => events.length >= 2);
      // 前缀不一致按字数差续接：已显示 3 字，新 committed 5 字 → 续「七八」。
      expect(events.last.single.text, '一二三七八');
      await sub.cancel();
      t.dispose();
    });

    test('非约定 JSON：记日志并按断线处理（重连）', () async {
      final t = makeTranscriber();
      onConnect = (c) {
        if (identical(c, connections.first)) {
          c.ws.add('<html>gateway</html>');
        }
      };
      // 连接是首次 push 懒建立的；发一帧才有连接可断。
      t.push(frameOf(2560));
      await waitUntil(() => connections.length >= 2);
      expect(connections[1].uri.path, '/v1/asr/ws');
      t.dispose();
    });

    test('dispose：尽力发出 flush 后关闭，lines 流结束', () async {
      final t = makeTranscriber();
      onConnect = (c) =>
          c.ws.add(jsonEncode({'type': 'partial', 'committed': '嗯', 'pending': '好'}));
      onData = (c, data) {
        if (data == 'flush') {
          c.ws.add(jsonEncode({'type': 'final', 'committed': '嗯好', 'pending': ''}));
        }
      };
      final f1 = nextLines(t);
      t.push(frameOf(2560));
      await f1;

      final streamDone = Completer<void>();
      final sub = t.lines.listen((_) {}, onDone: streamDone.complete);
      t.dispose();
      await waitUntil(() => connections.first.text.contains('flush'));
      await streamDone.future.timeout(const Duration(seconds: 5));
      await sub.cancel();
    });
  });
}
