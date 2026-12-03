/// Dart / Flutter 层崩溃捕获：框架错误、未捕获异步错误、zone 错误。
///
/// 只覆盖 Dart 侧；原生崩溃（Metal/AVAudio/Android 进程被杀）不在本期
/// 范围，也不会被这里捕获。写入时机在 `FlutterError.onError` /
/// `PlatformDispatcher.onError` / `runZonedGuarded` 汇入后异步落盘，失败
/// 只记日志，不再抛回业务。
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:echo_core/echo_core.dart';
import 'package:flutter/foundation.dart' show FlutterError, FlutterErrorDetails;

import 'crash_context.dart';

typedef CrashLogReader = Future<List<String>> Function();

final class CrashCapture {
  CrashCapture({
    required this.store,
    required this.appVersion,
    required this.appBuild,
    required this.readRecentLogs,
    required this.context,
  });

  final CrashReportStore store;
  final CrashLogReader readRecentLogs;
  final CrashContext context;

  final String appVersion;
  final String appBuild;

  /// 当前进程已安装的捕获器（`main` 的 zone 回调从这里取；未安装为 null）。
  static CrashCapture? current;

  void Function(FlutterErrorDetails)? _previousFlutterError;
  ErrorCallback? _previousPlatformError;

  String? _lastFingerprint;
  DateTime? _lastFingerprintAt;

  /// 安装到 Flutter 框架与平台调度器；可重复调用（先恢复旧处理器）。
  void install() {
    uninstall();
    current = this;
    _previousFlutterError = FlutterError.onError;
    FlutterError.onError = _onFlutterError;
    _previousPlatformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = _onPlatformError;
    EchoLog.info(EchoTag.startup, '崩溃捕获已安装（Dart/Flutter 层）');
  }

  void uninstall() {
    EchoLog.verbose(EchoTag.startup, '卸载崩溃捕获');
    if (identical(current, this)) current = null;
    if (_previousFlutterError != null) {
      FlutterError.onError = _previousFlutterError;
      _previousFlutterError = null;
    }
    if (_previousPlatformError != null) {
      PlatformDispatcher.instance.onError = _previousPlatformError;
      _previousPlatformError = null;
    }
  }

  void _onFlutterError(FlutterErrorDetails details) {
    final previous = _previousFlutterError;
    if (previous != null) {
      previous(details);
    } else {
      FlutterError.presentError(details);
    }
    echoLogError('后台错误', 'Flutter 框架错误', details.exception, details.stack);
    unawaited(capture(details.exception, details.stack, errorType: 'FlutterError'));
  }

  bool _onPlatformError(Object error, StackTrace stack) {
    final previous = _previousPlatformError;
    // 先让旧处理器看到错误（若有），但本层始终吃掉，避免平台直接终止。
    previous?.call(error, stack);
    echoLogError('后台错误', '未捕获的异步错误', error, stack);
    unawaited(capture(error, stack));
    return true;
  }

  /// `runZonedGuarded` 的错误入口（main 里接线；未安装捕获器时只打日志）。
  void handleZoneError(Object error, StackTrace stack) {
    echoLogError('后台错误', '未捕获的 zone 错误', error, stack);
    unawaited(capture(error, stack));
  }

  /// 把一次异常整理成报告并落盘；可单测直接调用。
  Future<void> capture(Object error, StackTrace? stack, {String? errorType}) async {
    final watch = Stopwatch()..start();
    final now = DateTime.now();
    final fingerprint = '${error.runtimeType}:$error:${stack ?? ''}';
    final lastAt = _lastFingerprintAt;
    if (_lastFingerprint == fingerprint &&
        lastAt != null &&
        now.difference(lastAt) < const Duration(seconds: 2)) {
      // 同一个错误经常同时经框架与平台/zone 上报，只留一份现场。
      EchoLog.debug(EchoTag.diagnostics, '跳过 2 秒内重复的崩溃现场（${error.runtimeType}）');
      return;
    }
    _lastFingerprint = fingerprint;
    _lastFingerprintAt = now;
    EchoLog.debug(EchoTag.diagnostics, '整理崩溃现场：${errorType ?? error.runtimeType}');

    List<String> logs = const [];
    try {
      logs = await readRecentLogs();
      EchoLog.verbose(EchoTag.diagnostics, '读取崩溃现场日志 ${logs.length} 行');
    } catch (logError, logStack) {
      echoLogError('后台错误', '读取崩溃现场日志失败', logError, logStack);
    }

    final report = CrashReport(
      id: CrashReport.newId(now),
      occurredAt: now,
      appVersion: appVersion,
      appBuild: appBuild,
      platform: _platformLabel(),
      osVersion: Platform.operatingSystemVersion,
      errorType: errorType ?? error.runtimeType.toString(),
      message: '$error',
      stack: stack?.toString() ?? '',
      recentLogs: logs,
      lastAction: context.lastAction ?? '',
      recentPage: context.recentPage ?? '',
    ).sanitized();

    try {
      await store.save(report);
      EchoLog.info(EchoTag.diagnostics, '崩溃报告已落盘（${report.id}，${watch.elapsedMilliseconds}ms）');
    } catch (saveError, saveStack) {
      echoLogError('后台错误', '崩溃报告落盘失败', saveError, saveStack);
    }
  }

  String _platformLabel() {
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isAndroid) return 'Android';
    return Platform.operatingSystem;
  }

  /// 给 `main` 的 zone 回调用的静态入口（未安装时只打日志）。
  static void reportZoneError(Object error, StackTrace stack) {
    final capture = current;
    if (capture == null) {
      echoLogError('后台错误', '未捕获的 zone 错误（捕获器未安装）', error, stack);
      return;
    }
    capture.handleZoneError(error, stack);
  }
}
