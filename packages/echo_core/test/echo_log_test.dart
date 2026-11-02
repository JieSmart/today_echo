/// `echoLog` / `echoLogError` / `echoShortId` 的行为测试。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart';
import 'package:test/test.dart';

void main() {
  /// 在捕获 print 的 Zone 里执行 [action]，返回捕获到的行。
  List<String> capturePrint(void Function() action) {
    final lines = <String>[];
    runZoned(
      action,
      zoneSpecification: ZoneSpecification(print: (self, parent, zone, line) => lines.add(line)),
    );
    return lines;
  }

  test('echoLog：一行一条，格式 [HH:mm:ss.SSS][标签] 事件', () {
    final lines = capturePrint(() => echoLog('录音', '开始监听'));
    expect(lines, hasLength(1));
    expect(lines.single, matches(RegExp(r'^\[\d{2}:\d{2}:\d{2}\.\d{3}\]\[录音\] 开始监听$')));
  });

  test('echoLogError：附错误与堆栈', () {
    final lines = capturePrint(() {
      try {
        throw StateError('写盘失败');
      } catch (error, stackTrace) {
        echoLogError('录音', '片段收尾失败', error, stackTrace);
      }
    });
    expect(lines, hasLength(1));
    expect(lines.single.split('\n').first, contains('[录音] 片段收尾失败：Bad state: 写盘失败'));
    // 第二行起是堆栈。
    expect(lines.single.split('\n'), hasLength(greaterThan(2)));
  });

  test('echoLogError：无堆栈时不附加空行', () {
    final lines = capturePrint(() => echoLogError('总结', '推送失败', Exception('x'), null));
    expect(lines.single.split('\n'), hasLength(1));
  });

  test('echoShortId：生产 id 取时间段，其他格式原样返回', () {
    expect(echoShortId('20261020-143025-123'), '143025-123');
    expect(echoShortId('seg-1'), 'seg-1');
  });

  test('echoLogOrigin：只保留 scheme + host，不落路径与 query', () {
    expect(echoLogOrigin('https://llm.example.com/v1/messages'), 'https://llm.example.com');
    expect(echoLogOrigin('http://localhost:8080/v1/'), 'http://localhost');
    expect(echoLogOrigin('not a url'), '（无法解析的地址）');
  });
}
