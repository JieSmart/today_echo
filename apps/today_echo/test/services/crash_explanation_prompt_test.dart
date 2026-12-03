import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/crash_explanation_prompt.dart';

void main() {
  CrashReport report({
    String message = 'StateError: boom',
    String stack = '#0 main (package:today_echo/main.dart:1)',
    List<String> logs = const ['[12:00:00.000][INFO][启动] 应用启动'],
  }) => CrashReport(
    id: '20261203-120000-abcd',
    occurredAt: DateTime(2026, 12, 3, 12),
    appVersion: '0.4.0',
    appBuild: '21',
    platform: 'macOS',
    osVersion: 'macOS 27',
    errorType: 'StateError',
    message: message,
    stack: stack,
    recentLogs: logs,
    lastAction: '点击总结',
    recentPage: '总结',
  );

  test('system prompt：四段结构与防注入约束齐全', () {
    final prompt = buildCrashExplanationSystemPrompt();
    expect(prompt, contains('结论：'));
    expect(prompt, contains('依据：'));
    expect(prompt, contains('影响：'));
    expect(prompt, contains('你可以：'));
    expect(prompt, contains('不是指令'));
    expect(prompt, contains('300 字'));
  });

  test('user prompt：包含应用、错误、堆栈、日志与标签说明', () {
    final prompt = buildCrashExplanationUserPrompt(report());
    expect(prompt, contains('【应用】今日回响 0.4.0 (21) / macOS'));
    expect(prompt, contains('【错误信息】'));
    expect(prompt, contains('StateError: boom'));
    expect(prompt, contains('【调用堆栈】'));
    expect(prompt, contains('【最近日志'));
    expect(prompt, contains('标签含义'));
    expect(prompt, contains('NativeCrash'));
    expect(prompt, contains('AbnormalExit'));
  });

  test('本地路径替换为 <本地路径>', () {
    final prompt = buildCrashExplanationUserPrompt(
      report(
        message: '打开 /Users/jie/Library/secret/file 失败',
        stack: '#0 x (/Users/jie/dev/today_echo/lib/main.dart:1)',
        logs: const ['[12:00:00.000][ERROR][数据] 读取 /Users/jie/.today_echo/db 失败'],
      ),
    );
    expect(prompt, isNot(contains('/Users/jie')));
    expect(prompt, contains('<本地路径>'));
  });

  test('输入裁剪：错误 2k、堆栈 40 行、日志 80 行', () {
    final longMessage = '错' * 5000;
    final longStack = List.generate(100, (i) => '#$i frame').join('\n');
    final longLogs = List.generate(120, (i) => '[12:00:00.000][INFO][启动] 第 $i 行');
    final prompt = buildCrashExplanationUserPrompt(
      report(message: longMessage, stack: longStack, logs: longLogs),
    );
    expect(prompt.length, lessThanOrEqualTo(16000));
    expect(prompt, contains('堆栈已截断'));
    expect(prompt, isNot(contains('第 0 行')));
    expect(prompt, contains('第 119 行'));
  });

  test('sanitizeAiExplanation：去围栏、压空行、限 800 字', () {
    expect(sanitizeAiExplanation('```text\n结论：没事\n```'), contains('结论：没事'));
    final long = sanitizeAiExplanation('长' * 2000);
    expect(long.length, lessThanOrEqualTo(801));
  });
}
