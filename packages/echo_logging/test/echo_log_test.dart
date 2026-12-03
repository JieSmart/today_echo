import 'dart:io';

import 'package:echo_logging/echo_logging.dart';
import 'package:test/test.dart';

void main() {
  setUp(EchoLog.reset);
  tearDown(EchoLog.reset);

  List<String> capture(void Function() action, {EchoLogLevel level = EchoLogLevel.verbose}) {
    final lines = <String>[];
    EchoLog.configure(level: level);
    EchoLog.setLineSink(lines.add);
    action();
    return lines;
  }

  test('info：一行一条，格式 [时间][INFO][标签] 事件', () {
    final lines = capture(() => EchoLog.info(EchoTag.recorder, '开始监听'));
    expect(lines, hasLength(1));
    expect(lines.single, matches(RegExp(r'^\[\d{2}:\d{2}:\d{2}\.\d{3}\]\[INFO\]\[录音\] 开始监听$')));
  });

  test('error：附错误与缩进堆栈', () {
    final lines = capture(() {
      try {
        throw StateError('写盘失败');
      } catch (error, stackTrace) {
        EchoLog.error(EchoTag.recorder, '片段收尾失败', error, stackTrace);
      }
    });
    expect(lines, hasLength(1));
    expect(lines.single.split('\n').first, contains('[ERROR][录音] 片段收尾失败：Bad state: 写盘失败'));
    expect(lines.single.split('\n'), hasLength(greaterThan(2)));
    expect(lines.single.split('\n')[1].startsWith('    '), isTrue);
  });

  test('error：无堆栈时不附加空行', () {
    final lines = capture(() => EchoLog.error(EchoTag.summary, '推送失败', Exception('x'), null));
    expect(lines.single.split('\n'), hasLength(1));
  });

  test('等级过滤：warning 阈值丢弃 info/debug，保留 warning/error', () {
    final lines = capture(() {
      EchoLog.debug(EchoTag.data, 'debug');
      EchoLog.info(EchoTag.data, 'info');
      EchoLog.warning(EchoTag.data, 'warning');
      EchoLog.error(EchoTag.data, 'error');
    }, level: EchoLogLevel.warning);
    expect(lines, hasLength(2));
    expect(lines.first, contains('[WARN][数据] warning'));
    expect(lines.last, contains('[ERROR][数据] error'));
  });

  test('off：全部静默', () {
    final lines = capture(() {
      EchoLog.error(EchoTag.data, 'error');
      EchoLog.critical(EchoTag.data, 'critical');
    }, level: EchoLogLevel.off);
    expect(lines, isEmpty);
  });

  test('文件 sink 同步落盘', () {
    final temp = Directory.systemTemp.createTempSync('echo_logging');
    addTearDown(() => temp.deleteSync(recursive: true));
    final file = File('${temp.path}/logs/app.log');
    EchoLog.configure(level: EchoLogLevel.info, file: file);

    EchoLog.info(EchoTag.startup, '写入文件');

    expect(file.existsSync(), isTrue);
    expect(file.readAsStringSync(), contains('[INFO][启动] 写入文件'));
  });

  test('Talker 历史可用于崩溃报告 recentLines', () {
    EchoLog.configure(level: EchoLogLevel.verbose);
    EchoLog.info(EchoTag.startup, '第一条');
    EchoLog.warning(EchoTag.startup, '第二条');

    final lines = EchoLog.recentLines(maxLines: 10);
    expect(lines, hasLength(2));
    expect(lines.first, contains('第一条'));
    expect(lines.last, contains('第二条'));
  });

  test('trace：成功记 enter/exit，失败记 error 并 rethrow', () async {
    final lines = capture(() {}, level: EchoLogLevel.debug);
    EchoLog.setLineSink(lines.add);

    expect(await EchoLog.trace(EchoTag.data, 'load', () async => 1), 1);
    expect(lines.first, contains('→ load'));
    expect(lines.last, contains('← load'));

    lines.clear();
    await expectLater(
      EchoLog.trace<int>(EchoTag.data, 'fail', () async => throw StateError('boom')),
      throwsStateError,
    );
    expect(lines.first, contains('→ fail'));
    expect(lines.last, contains('[ERROR][数据] fail 失败'));
  });

  test('forwarder：子 isolate 模式只转发，不写文件/Talker', () {
    final forwarded = <Map<String, Object?>>[];
    EchoLog.configureForwarder(forwarded.add, level: EchoLogLevel.verbose);

    EchoLog.info(EchoTag.speech, '子 isolate');

    expect(forwarded, hasLength(1));
    expect(forwarded.single['tag'], '语音');
    expect(forwarded.single['level'], 'info');
    expect(EchoLog.recentLines(), isEmpty);
  });

  test('recordExternal：还原原生/转发记录并进历史', () {
    EchoLog.configure(level: EchoLogLevel.verbose);

    EchoLog.recordExternalMap({
      'time': DateTime(2026, 12, 3, 12, 0).toIso8601String(),
      'level': 'warning',
      'tag': '原生',
      'message': '原生日志一行',
    });

    expect(EchoLog.recentLines().single, contains('[WARN][原生] 原生日志一行'));
  });

  test('runLoggedIsolate：子 isolate 日志转回父 isolate', () async {
    EchoLog.configure(level: EchoLogLevel.verbose);
    final lines = <String>[];
    EchoLog.setLineSink(lines.add);

    final result = await runLoggedIsolate(() async {
      EchoLog.info(EchoTag.data, '子 isolate 日志');
      return 42;
    });
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(result, 42);
    expect(lines.any((line) => line.contains('子 isolate 日志')), isTrue);
  });

  test('echoShortId / echoLogOrigin', () {
    expect(echoShortId('20261020-143025-123'), '143025-123');
    expect(echoShortId('seg-1'), 'seg-1');
    expect(echoLogOrigin('https://llm.example.com/v1/messages'), 'https://llm.example.com');
    expect(echoLogOrigin('not a url'), '（无法解析的地址）');
  });
}
