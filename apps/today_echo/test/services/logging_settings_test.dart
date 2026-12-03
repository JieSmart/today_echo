import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/logging_settings.dart';

void main() {
  late Directory temp;
  late EchoPaths paths;
  late LoggingSettingsService service;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('logging_settings');
    paths = EchoPaths(temp);
    await paths.ensure();
    service = LoggingSettingsService(paths);
  });

  tearDown(() => temp.delete(recursive: true));

  test('默认值：debug 构建详细+控制台开，release 信息+控制台关', () {
    final debug = LoggingSettings.defaults(debug: true);
    expect(debug.level, EchoLogLevel.debug);
    expect(debug.console, isTrue);
    expect(debug.aiExplain, isTrue);

    final release = LoggingSettings.defaults(debug: false);
    expect(release.level, EchoLogLevel.info);
    expect(release.console, isFalse);
  });

  test('save / loadSync 往返', () async {
    await service.save(
      const LoggingSettings(level: EchoLogLevel.warning, console: true, aiExplain: false),
    );
    final loaded = service.loadSync(debug: false);
    expect(loaded.level, EchoLogLevel.warning);
    expect(loaded.console, isTrue);
    expect(loaded.aiExplain, isFalse);
  });

  test('文件损坏 / 类型不符回落默认', () async {
    final file = File('${paths.configDir.path}/logging.json');
    await file.writeAsString('{broken');
    final corrupted = service.loadSync(debug: false);
    expect(corrupted.level, EchoLogLevel.info);
    expect(corrupted.console, isFalse);

    await file.writeAsString('{"level":"off","console":"yes","aiExplain":1}');
    final mismatched = service.loadSync(debug: true);
    expect(mismatched.level, EchoLogLevel.off);
    expect(mismatched.console, isTrue, reason: '非 bool 回落 debug 默认');
    expect(mismatched.aiExplain, isTrue);
  });

  test('readLoggingSettingsSync：文件不存在返回 null', () {
    expect(readLoggingSettingsSync(File('${temp.path}/none.json'), debug: false), isNull);
  });
}
