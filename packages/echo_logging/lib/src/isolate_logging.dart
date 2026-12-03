/// 跨 isolate 日志：子 isolate 里的 `EchoLog` 经 SendPort 回父 isolate，
/// 由父 isolate 的 Talker 统一落盘/历史。
library;

import 'dart:async';
import 'dart:isolate';

import 'echo_log.dart';

/// 父 isolate 侧接收子 isolate 日志记录的端口。
///
/// 用法：
/// ```dart
/// final channel = IsolateLogChannel();
/// final isolate = await Isolate.spawn(entry, channel.sendPort);
/// ...
/// channel.close();
/// ```
/// 子 isolate 入口里调用 `EchoLog.configureForwarder((record) => port.send(record))`。
final class IsolateLogChannel {
  IsolateLogChannel() {
    _port = RawReceivePort(_onRecord);
  }

  late final RawReceivePort _port;

  SendPort get sendPort => _port.sendPort;

  void close() => _port.close();

  void _onRecord(Object? message) {
    if (message is Map) {
      EchoLog.recordExternalMap(message);
    }
  }
}

/// `Isolate.run` 的日志版：子 isolate 内的 `EchoLog` 自动转发回父 isolate。
///
/// 只替换 `Isolate.run`，闭包内原有的 `echoLog` / `EchoLog.*` 无需改动。
Future<T> runLoggedIsolate<T>(FutureOr<T> Function() computation) async {
  final channel = IsolateLogChannel();
  final port = channel.sendPort;
  try {
    return await Isolate.run(() {
      EchoLog.configureForwarder((record) => port.send(record));
      return computation();
    });
  } finally {
    channel.close();
  }
}
