import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/app_logging.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(EchoLog.reset);

  test('install 后按等级过滤并写入 Talker 历史', () {
    final logging = AppLogging(level: EchoLogLevel.warning, console: false)..install();

    echoLog('数据', 'info 行');
    echoLogError('数据', 'error 行', StateError('boom'), StackTrace.current);

    final lines = logging.recentLines(maxLines: 10);
    expect(lines, hasLength(1));
    expect(lines.single, contains('[ERROR][数据] error 行'));
  });

  test('setLevel 即时生效', () {
    final logging = AppLogging(level: EchoLogLevel.warning, console: false)..install();
    echoLog('数据', '被过滤');
    logging.setLevel(EchoLogLevel.verbose);
    echoLog('数据', '放行');

    final lines = logging.recentLines(maxLines: 10);
    expect(lines, hasLength(1));
    expect(lines.single, contains('放行'));
  });

  test('attachFile 后写 app.log', () {
    final temp = Directory.systemTemp.createTempSync('today_echo_logging');
    addTearDown(() => temp.deleteSync(recursive: true));
    final file = File('${temp.path}/logs/app.log');
    final logging = AppLogging(level: EchoLogLevel.info, console: false)..install();
    logging.attachFile(file);

    echoLog('启动', '文件行');

    expect(file.existsSync(), isTrue);
    expect(file.readAsStringSync(), contains('[INFO][启动] 文件行'));
  });
}
