/// 日志设置的 Riverpod 入口：等级/控制台即时生效并落盘。
library;

import 'dart:async';

import 'package:echo_core/echo_core.dart' hide Notifier;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/app_logging.dart';
import '../../services/logging_settings.dart';

/// 日志设置持久化服务（装配层 override）。
final loggingSettingsServiceProvider = Provider<LoggingSettingsService>(
  (ref) => throw UnimplementedError('装配层须 override loggingSettingsServiceProvider'),
);

/// 运行中把等级下发给 Android 服务 isolate（装配层 override；桌面为 null）。
final androidTaskLogLevelProvider = Provider<void Function(EchoLogLevel)?>((ref) => null);

final class LoggingSettingsController extends Notifier<LoggingSettings> {
  @override
  LoggingSettings build() => ref.watch(loggingSettingsServiceProvider).loadSync(debug: kDebugMode);

  void setLevel(EchoLogLevel level) {
    if (state.level == level) return;
    state = state.copyWith(level: level);
    appLogging.setLevel(level);
    ref.read(androidTaskLogLevelProvider)?.call(level);
    EchoLog.info('配置', '日志等级切换为 ${level.name}');
    unawaited(_persist());
  }

  void setConsole(bool enabled) {
    if (state.console == enabled) return;
    state = state.copyWith(console: enabled);
    appLogging.setConsole(enabled);
    EchoLog.info('配置', '控制台日志${enabled ? '开启' : '关闭'}');
    unawaited(_persist());
  }

  void setAiExplain(bool enabled) {
    if (state.aiExplain == enabled) return;
    state = state.copyWith(aiExplain: enabled);
    EchoLog.info('配置', '崩溃 AI 解释${enabled ? '开启' : '关闭'}');
    unawaited(_persist());
  }

  Future<void> _persist() async {
    try {
      await ref.read(loggingSettingsServiceProvider).save(state);
    } catch (error, stackTrace) {
      EchoLog.error('配置', '日志设置落盘失败', error, stackTrace);
    }
  }
}

final loggingSettingsProvider = NotifierProvider<LoggingSettingsController, LoggingSettings>(
  LoggingSettingsController.new,
);
