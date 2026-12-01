import 'dart:io';

import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory temp;
  late EchoPaths paths;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('echo_report_config');
    paths = EchoPaths(Directory('${temp.path}/TodayEcho'));
    await paths.ensure();
  });

  tearDown(() => temp.delete(recursive: true));

  test('文件缺失 / JSON 损坏时回落为空配置（无 token）', () async {
    final repo = ReportConfigRepository(paths);
    expect((await repo.load()).hasGithubToken, isFalse);

    await paths.reportConfigFile.writeAsString('{oops');
    expect((await repo.load()).hasGithubToken, isFalse);
  });

  test('读取 config/report.json 的 githubToken', () async {
    await paths.reportConfigFile.writeAsString('{"githubToken":"fake-token-value"}');
    final config = await ReportConfigRepository(paths).load();
    expect(config.hasGithubToken, isTrue);
    expect(config.githubToken, 'fake-token-value');
  });

  test('save 后能读回，空白 token 视为无 token', () async {
    final repo = ReportConfigRepository(paths);
    await repo.save(const CrashReportConfig(githubToken: '  '));
    expect((await repo.load()).hasGithubToken, isFalse);
  });
}
