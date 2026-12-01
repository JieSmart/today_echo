import 'dart:io';

import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('echo_log_sink');
  });

  tearDown(() => temp.delete(recursive: true));

  test('超过上限轮转到 .1，只保留 1 份旧文件', () async {
    final file = File('${temp.path}/logs/app.log');
    final sink = RotatingFileLogSink(file, maxBytes: 60);

    for (var i = 0; i < 20; i++) {
      sink.write('line-$i-0123456789');
    }

    expect(file.existsSync(), isTrue);
    expect(File('${file.path}.1').existsSync(), isTrue);
    expect(file.lengthSync(), lessThanOrEqualTo(60));
    // 轮转后的当前文件接续写新行。
    expect(file.readAsStringSync(), contains('line-19-0123456789'));
    // 只保留一份旧文件，不生成 .2。
    expect(File('${file.path}.2').existsSync(), isFalse);
  });

  test('LogTailReader 只取最后 N 行并去掉末尾空行', () async {
    final file = File('${temp.path}/app.log');
    await file.writeAsString('a\nb\nc\nd\n');

    expect(await LogTailReader.readTail(file, maxLines: 2), ['c', 'd']);
    expect(await LogTailReader.readTail(file, maxLines: 10), ['a', 'b', 'c', 'd']);
    expect(await LogTailReader.readTail(File('${temp.path}/none.log')), isEmpty);
  });
}
