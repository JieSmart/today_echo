/// 日志设置（`config/logging.json`）：等级、控制台、崩溃 AI 解释。
///
/// 与 UiPrefs 同族：同步读、排队原子写，坏文件/类型不符回落构建默认值。
/// 等级用 [EchoLogLevel] 名称持久化，未来新增档位保持向后兼容。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:echo_core/echo_core.dart';
import 'package:echo_data/echo_data.dart' show EchoPaths;

final class LoggingSettings {
  const LoggingSettings({required this.level, required this.console, required this.aiExplain});

  final EchoLogLevel level;
  final bool console;
  final bool aiExplain;

  /// debug 构建默认详细 + 控制台开；release 默认 info + 控制台关。
  static LoggingSettings defaults({required bool debug}) => LoggingSettings(
    level: debug ? EchoLogLevel.debug : EchoLogLevel.info,
    console: debug,
    aiExplain: true,
  );

  LoggingSettings copyWith({EchoLogLevel? level, bool? console, bool? aiExplain}) =>
      LoggingSettings(
        level: level ?? this.level,
        console: console ?? this.console,
        aiExplain: aiExplain ?? this.aiExplain,
      );

  Map<String, Object?> toJson() => {
    'level': level.name,
    'console': console,
    'aiExplain': aiExplain,
  };

  /// 容错解析：未知等级 / 非 bool 回落 [fallback] 对应字段。
  factory LoggingSettings.fromJson(
    Map<String, Object?> json, {
    required LoggingSettings fallback,
  }) => LoggingSettings(
    level: EchoLogLevel.fromName(json['level'] as String?),
    console: json['console'] is bool ? json['console']! as bool : fallback.console,
    aiExplain: json['aiExplain'] is bool ? json['aiExplain']! as bool : fallback.aiExplain,
  );
}

/// 从指定文件同步读日志设置；文件缺失 / 损坏返回 null。
LoggingSettings? readLoggingSettingsSync(File file, {required bool debug}) {
  final fallback = LoggingSettings.defaults(debug: debug);
  try {
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is Map<String, Object?>) {
      return LoggingSettings.fromJson(decoded, fallback: fallback);
    }
    return fallback;
  } on Exception {
    return null;
  }
}

/// 日志设置的读写服务（数据根由装配处注入）。
base class LoggingSettingsService {
  LoggingSettingsService(this._paths);

  final EchoPaths _paths;

  File get _file => File('${_paths.configDir.path}/logging.json');

  /// 日志目录与文件（设置页「打开日志目录 / 查看最近日志」用）。
  Directory get logsDir => _paths.logs;
  File get appLogFile => _paths.appLogFile;
  File get serviceLogFile => _paths.serviceLogFile;

  Future<void>? _writeQueue;

  /// 同步读设置：缺失 / 损坏 / 类型不符回落 [LoggingSettings.defaults]。
  LoggingSettings loadSync({required bool debug}) =>
      readLoggingSettingsSync(_file, debug: debug) ?? LoggingSettings.defaults(debug: debug);

  /// 保存设置（原子写、串行化）：调用方负责异常兜底。
  Future<void> save(LoggingSettings settings) {
    final snapshot = jsonEncode(settings.toJson());
    final previous = _writeQueue;
    final next = () async {
      if (previous != null) {
        try {
          await previous;
        } catch (_) {}
      }
      await _file.parent.create(recursive: true);
      final tmp = File('${_file.path}.tmp');
      await tmp.writeAsString('$snapshot\n', flush: true);
      await tmp.rename(_file.path);
    }();
    _writeQueue = next;
    return next;
  }
}
