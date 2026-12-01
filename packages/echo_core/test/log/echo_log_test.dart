import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

void main() {
  tearDown(() => setEchoLogSink(null));

  test('echoLog 同时把完整行交给 sink', () {
    final lines = <String>[];
    setEchoLogSink(lines.add);

    echoLog('启动', '数据目录就绪');

    expect(lines, hasLength(1));
    expect(lines.single, contains('[启动] 数据目录就绪'));
    expect(lines.single, matches(RegExp(r'^\[\d{2}:\d{2}:\d{2}\.\d{3}\]')));
  });

  test('echoLogError 把错误与堆栈交给 sink', () {
    final lines = <String>[];
    setEchoLogSink(lines.add);

    echoLogError('后台错误', '后台任务异常', StateError('boom'), StackTrace.fromString('#0 test'));

    expect(lines.single, contains('后台任务异常：Bad state: boom'));
    expect(lines.single, contains('#0 test'));
  });

  test('sink 抛错不会打断日志调用', () {
    setEchoLogSink((_) => throw StateError('sink 坏了'));

    expect(() => echoLog('启动', '仍然可用'), returnsNormally);
  });
}
