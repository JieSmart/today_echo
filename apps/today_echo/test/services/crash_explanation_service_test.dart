import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/crash_explanation_service.dart';

final class _FakeCompleter implements LlmTextCompleter {
  _FakeCompleter(this.reply);

  final String reply;
  String? system;
  String? user;

  @override
  Future<String> complete({required String system, required String user, int? maxTokens}) async {
    this.system = system;
    this.user = user;
    return reply;
  }
}

void main() {
  late Directory temp;
  late EchoPaths paths;
  late LlmConfigRepository llmConfig;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('crash_ai');
    paths = EchoPaths(temp);
    await paths.ensure();
    llmConfig = LlmConfigRepository(paths);
  });

  tearDown(() => temp.delete(recursive: true));

  Future<void> writeConfig({
    String summaryProvider = 'p1',
    String summaryModel = 'm1',
    String judgeProvider = '',
    String judgeModel = '',
    bool enabled = true,
  }) async {
    final file = LlmConfigFile.fromJson({
      'schemaVersion': 1,
      'providers': [
        {
          'id': 'p1',
          'name': '测试供应商',
          'protocol': 'openaiCompatible',
          'baseUrl': 'https://llm.example.com/v1',
          'apiKey': 'sk-test',
          'enabled': enabled,
          'models': [
            {'id': 'm1'},
          ],
        },
      ],
      'assignments': {
        'summaryProviderId': summaryProvider,
        'summaryModelId': summaryModel,
        'judgeProviderId': judgeProvider,
        'judgeModelId': judgeModel,
      },
    });
    await llmConfig.save(file);
  }

  CrashReport report() => CrashReport(
    id: '20261203-120000-abcd',
    occurredAt: DateTime(2026, 12, 3, 12),
    appVersion: '0.4.0',
    appBuild: '21',
    platform: 'macOS',
    osVersion: 'macOS 27',
    errorType: 'StateError',
    message: 'boom',
    stack: '#0 main',
    recentLogs: const ['[12:00:00.000][INFO][启动] 应用启动'],
  );

  test('resolveCrashLlm：总结指派优先，其次判定，最后第一个启用供应商', () async {
    await writeConfig();
    final file = await llmConfig.load();
    expect(resolveCrashLlm(file)?.config.model, 'm1');

    final judgeOnly = LlmConfigFile.fromJson({
      'schemaVersion': 1,
      'providers': [
        {
          'id': 'p1',
          'name': 'P',
          'protocol': 'anthropic',
          'baseUrl': 'https://x/v1',
          'apiKey': 'k',
          'enabled': true,
          'models': [
            {'id': 'm1'},
            {'id': 'm2'},
          ],
        },
      ],
      'assignments': {
        'summaryProviderId': '',
        'summaryModelId': '',
        'judgeProviderId': 'p1',
        'judgeModelId': 'm2',
      },
    });
    expect(resolveCrashLlm(judgeOnly)?.config.model, 'm2');
    expect(resolveCrashLlm(judgeOnly)?.protocol, LlmProtocol.anthropic);

    final fallback = LlmConfigFile.fromJson({
      'schemaVersion': 1,
      'providers': [
        {
          'id': 'p9',
          'name': 'P9',
          'protocol': 'openaiCompatible',
          'baseUrl': 'https://x/v1',
          'apiKey': 'k',
          'enabled': true,
          'models': [
            {'id': 'first'},
          ],
        },
      ],
      'assignments': {
        'summaryProviderId': '',
        'summaryModelId': '',
        'judgeProviderId': '',
        'judgeModelId': '',
      },
    });
    expect(resolveCrashLlm(fallback)?.config.model, 'first');
    expect(resolveCrashLlm(LlmConfigFile.empty()), isNull);
  });

  test('explain：有配置时生成并净化，prompt 带报告内容', () async {
    await writeConfig();
    final completer = _FakeCompleter('```text\n结论：没事\n依据：日志正常\n```');
    final service = CrashExplanationService(
      llmConfig: llmConfig,
      completerFactory: (_, _) => completer,
    );

    final text = await service.explain(report());

    expect(text, contains('结论：没事'));
    expect(text, isNot(contains('```')));
    expect(completer.system, contains('崩溃诊断助手'));
    expect(completer.user, contains('【崩溃类型】StateError'));
    expect(completer.user, contains('boom'));
    expect(completer.user, contains('[启动] 应用启动'));
  });

  test('explain：关闭 / 无配置 / 补全失败都返回 null', () async {
    final disabled = CrashExplanationService(
      llmConfig: llmConfig,
      enabled: () => false,
      completerFactory: (_, _) => _FakeCompleter('x'),
    );
    expect(await disabled.explain(report()), isNull);

    final noConfig = CrashExplanationService(
      llmConfig: llmConfig,
      completerFactory: (_, _) => _FakeCompleter('x'),
    );
    expect(await noConfig.explain(report()), isNull);

    await writeConfig();
    final failing = CrashExplanationService(
      llmConfig: llmConfig,
      completerFactory: (_, _) => _ThrowingCompleter(),
    );
    expect(await failing.explain(report()), isNull);
  });

  test('文件报告 JSON 保留 aiExplanation', () {
    final original = report().copyWith(aiExplanation: '结论：内存不足');
    final decoded = CrashReport.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, Object?>,
    );
    expect(decoded.aiExplanation, '结论：内存不足');
  });
}

final class _ThrowingCompleter implements LlmTextCompleter {
  @override
  Future<String> complete({required String system, required String user, int? maxTokens}) async =>
      throw StateError('模型挂了');
}
