import 'package:echo_core/echo_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:today_echo/services/crash_report/crash_capture.dart';
import 'package:today_echo/services/crash_report/crash_context.dart';

final class _MemoryStore implements CrashReportStore {
  final saved = <CrashReport>[];

  @override
  Future<void> save(CrashReport report) async => saved.add(report);

  @override
  Future<List<CrashReport>> loadAll() async => List.unmodifiable(saved);

  @override
  Future<CrashReport?> oldestPending() async {
    for (final report in saved) {
      if (!report.displayed) return report;
    }
    return null;
  }

  @override
  Future<void> markDisplayed(String id) async {}
}

void main() {
  setUp(() => CrashContext.instance.reset());

  test('capture 把版本、平台、页面线索与最近日志整理成脱敏报告', () async {
    CrashContext.instance
      ..recordPage('设置')
      ..recordAction('切换页面');
    final store = _MemoryStore();
    final capture = CrashCapture(
      store: store,
      appVersion: '0.4.0-alpha.2',
      appBuild: '8',
      readRecentLogs: () async => const ['[启动] api_key=value-x'],
      context: CrashContext.instance,
    );

    await capture.capture(StateError('boom token=value-y'), StackTrace.fromString('#0 main'));

    expect(store.saved, hasLength(1));
    final report = store.saved.single;
    expect(report.appVersion, '0.4.0-alpha.2');
    expect(report.appBuild, '8');
    expect(report.errorType, 'StateError');
    expect(report.message, contains('boom'));
    expect(report.message, isNot(contains('value-y')));
    expect(report.recentLogs.single, isNot(contains('value-x')));
    expect(report.recentPage, '设置');
    expect(report.lastAction, '切换页面');
    expect(report.id, matches(RegExp(r'^\d{8}-\d{6}-[0-9a-f]{4}$')));
  });

  test('同一错误短时间内重复上报只留一份现场', () async {
    final store = _MemoryStore();
    final capture = CrashCapture(
      store: store,
      appVersion: '0.4.0-alpha.2',
      appBuild: '8',
      readRecentLogs: () async => const [],
      context: CrashContext.instance,
    );
    final error = StateError('same');
    final stack = StackTrace.fromString('#0 same');

    await capture.capture(error, stack);
    await capture.capture(error, stack);

    expect(store.saved, hasLength(1));
  });

  test('日志读取失败不影响报告落盘', () async {
    final store = _MemoryStore();
    final capture = CrashCapture(
      store: store,
      appVersion: '0.4.0-alpha.2',
      appBuild: '8',
      readRecentLogs: () async => throw StateError('log file broken'),
      context: CrashContext.instance,
    );

    await capture.capture(StateError('boom'), StackTrace.current);

    expect(store.saved.single.recentLogs, isEmpty);
  });
}
