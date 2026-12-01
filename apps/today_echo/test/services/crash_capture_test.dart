import 'dart:ui' show PlatformDispatcher;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show FlutterError, FlutterErrorDetails;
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

  test('install 替换两个 handler：触发后旧 handler 被调用、报告落盘，uninstall 复原', () async {
    final store = _MemoryStore();
    var flutterOld = 0;
    var platformOld = 0;
    final oldFlutter = FlutterError.onError;
    final oldPlatform = PlatformDispatcher.instance.onError;
    void flutterHandler(FlutterErrorDetails details) => flutterOld++;
    bool platformHandler(Object error, StackTrace stack) {
      platformOld++;
      return false;
    }

    FlutterError.onError = flutterHandler;
    PlatformDispatcher.instance.onError = platformHandler;
    addTearDown(() {
      FlutterError.onError = oldFlutter;
      PlatformDispatcher.instance.onError = oldPlatform;
    });

    final capture = CrashCapture(
      store: store,
      appVersion: 'v',
      appBuild: '1',
      readRecentLogs: () async => const [],
      context: CrashContext.instance,
    )..install();

    expect(CrashCapture.current, same(capture));
    expect(FlutterError.onError, isNot(same(flutterHandler)));
    expect(PlatformDispatcher.instance.onError, isNot(same(platformHandler)));

    FlutterError.onError!(FlutterErrorDetails(exception: StateError('flutter boom')));
    expect(flutterOld, 1, reason: '安装后旧 FlutterError handler 仍须被调用');
    final platformHandled = PlatformDispatcher.instance.onError!(
      StateError('platform boom'),
      StackTrace.current,
    );
    expect(platformOld, 1, reason: '安装后旧 platform handler 仍须被调用');
    expect(platformHandled, isTrue, reason: '本层吃掉错误，避免平台直接终止');

    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(store.saved, hasLength(2));
    expect(
      store.saved.map((r) => r.message),
      containsAll([contains('flutter boom'), contains('platform boom')]),
    );

    capture.uninstall();
    expect(CrashCapture.current, isNull);
    expect(FlutterError.onError, same(flutterHandler));
    expect(PlatformDispatcher.instance.onError, same(platformHandler));
  });

  test('zone 入口历史错误经 static reportZoneError 落盘；未安装时只记日志不崩', () async {
    final store = _MemoryStore();
    CrashCapture.current = null;
    // 未安装：不抛、也不写 store。
    CrashCapture.reportZoneError(StateError('no capture'), StackTrace.current);
    expect(store.saved, isEmpty);

    final capture = CrashCapture(
      store: store,
      appVersion: 'v',
      appBuild: '1',
      readRecentLogs: () async => const [],
      context: CrashContext.instance,
    )..install();
    CrashCapture.reportZoneError(StateError('zone boom'), StackTrace.current);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(store.saved.single.errorType, 'StateError');
    expect(store.saved.single.message, contains('zone boom'));
    capture.uninstall();
  });
}
