/// 一条崩溃报告的领域模型：落盘、下次启动展示与上报共用。
///
/// 覆盖 Dart / Flutter 层错误与原生层崩溃（后者由 NativeCrashScanner 从
/// `crashes/native/native-*.json` 导入）。正文只保存错误摘要、堆栈、最近
/// 日志与页面/操作线索，不保存转写或总结正文；日志行沿用 `echoLog` 的
/// 既有约定。所有文本字段在 [sanitized] 中统一脱敏。
library;

import 'dart:math';

import 'crash_report_sanitizer.dart';

/// 崩溃报告。
class CrashReport {
  const CrashReport({
    required this.id,
    required this.occurredAt,
    required this.appVersion,
    required this.platform,
    required this.osVersion,
    required this.errorType,
    required this.message,
    required this.stack,
    this.appBuild = '',
    this.recentLogs = const [],
    this.lastAction = '',
    this.recentPage = '',
    this.aiExplanation = '',
    this.displayed = false,
  });

  /// 报告 id，同时是文件名主干：`<时间戳>-<短id>`。
  final String id;

  /// 发生时间（本地时区）。
  final DateTime occurredAt;

  /// 应用版本（不含构建号），如 `0.4.0-alpha.2`。
  final String appVersion;

  /// 构建号，如 `8`；拿不到时为空。
  final String appBuild;

  /// 展示用平台名，如 `macOS` / `Android`。
  final String platform;

  /// 系统版本原文（`Platform.operatingSystemVersion`）。
  final String osVersion;

  /// 错误类型（异常 runtimeType 或 `FlutterError`）。
  final String errorType;

  final String message;

  final String stack;

  /// 最近 200 行应用日志（脱敏前原文；[sanitized] 会处理）。
  final List<String> recentLogs;

  /// 最近一次操作线索（能拿到才写，拿不到为空）。
  final String lastAction;

  /// 最近一次页面线索（能拿到才写，拿不到为空）。
  final String recentPage;

  /// AI 生成的大白话原因（空 = 未生成/无 AI 配置）；四段式，最长约 300 字。
  final String aiExplanation;

  /// 是否已经在启动提示里展示过；展示过就不再弹。
  final bool displayed;

  /// 原生层崩溃（macOS 信号 / Android 未捕获异常或 NDK 信号）的错误类型。
  ///
  /// 单测与 UI 只认这个字符串，不依赖具体平台实现。
  static const nativeCrashErrorType = 'NativeCrash';

  /// 列表/对话框用的单行摘要。
  String get summary {
    final singleLine = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (singleLine.isEmpty) return '未知错误';
    return singleLine.length <= 80 ? singleLine : '${singleLine.substring(0, 80)}…';
  }

  /// 版本展示：`0.4.0-alpha.2 (8)`。
  String get displayVersion => appBuild.isEmpty ? appVersion : '$appVersion ($appBuild)';

  /// 返回脱敏后的副本（落盘与上报前都先过这一步）。
  CrashReport sanitized() => copyWith(
    message: sanitizeCrashText(message),
    stack: sanitizeCrashText(stack),
    recentLogs: sanitizeCrashLogs(recentLogs),
    lastAction: sanitizeCrashText(lastAction),
    recentPage: sanitizeCrashText(recentPage),
    aiExplanation: sanitizeCrashText(aiExplanation),
  );

  CrashReport copyWith({
    String? id,
    DateTime? occurredAt,
    String? appVersion,
    String? appBuild,
    String? platform,
    String? osVersion,
    String? errorType,
    String? message,
    String? stack,
    List<String>? recentLogs,
    String? lastAction,
    String? recentPage,
    String? aiExplanation,
    bool? displayed,
  }) => CrashReport(
    id: id ?? this.id,
    occurredAt: occurredAt ?? this.occurredAt,
    appVersion: appVersion ?? this.appVersion,
    appBuild: appBuild ?? this.appBuild,
    platform: platform ?? this.platform,
    osVersion: osVersion ?? this.osVersion,
    errorType: errorType ?? this.errorType,
    message: message ?? this.message,
    stack: stack ?? this.stack,
    recentLogs: recentLogs ?? this.recentLogs,
    lastAction: lastAction ?? this.lastAction,
    recentPage: recentPage ?? this.recentPage,
    aiExplanation: aiExplanation ?? this.aiExplanation,
    displayed: displayed ?? this.displayed,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'occurredAt': occurredAt.toIso8601String(),
    'appVersion': appVersion,
    'appBuild': appBuild,
    'platform': platform,
    'osVersion': osVersion,
    'errorType': errorType,
    'message': message,
    'stack': stack,
    'recentLogs': recentLogs,
    'lastAction': lastAction,
    'recentPage': recentPage,
    'aiExplanation': aiExplanation,
    'displayed': displayed,
  };

  /// 容错解析：缺字段用空串/空列表兜底，坏日期回落到 epoch；绝不抛异常
  /// 打断「读取待展示崩溃」这条启动路径。
  factory CrashReport.fromJson(Map<String, Object?> json) {
    final logs = json['recentLogs'];
    return CrashReport(
      id: json['id'] as String? ?? '',
      occurredAt:
          DateTime.tryParse(json['occurredAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      appVersion: json['appVersion'] as String? ?? '',
      appBuild: json['appBuild'] as String? ?? '',
      platform: json['platform'] as String? ?? '',
      osVersion: json['osVersion'] as String? ?? '',
      errorType: json['errorType'] as String? ?? '',
      message: json['message'] as String? ?? '',
      stack: json['stack'] as String? ?? '',
      recentLogs: logs is List ? [for (final line in logs) '$line'] : const [],
      lastAction: json['lastAction'] as String? ?? '',
      recentPage: json['recentPage'] as String? ?? '',
      aiExplanation: json['aiExplanation'] as String? ?? '',
      displayed: json['displayed'] == true,
    );
  }

  /// 生成 `<yyyyMMdd-HHmmss>-<4 位十六进制>` 的 id / 文件名主干。
  static String newId(DateTime at) => '${formatTimestamp(at)}-${_randomHex(4)}';

  /// 时间戳：`yyyyMMdd-HHmmss`（本地时区）。
  static String formatTimestamp(DateTime at) =>
      '${at.year.toString().padLeft(4, '0')}'
      '${at.month.toString().padLeft(2, '0')}'
      '${at.day.toString().padLeft(2, '0')}-'
      '${at.hour.toString().padLeft(2, '0')}'
      '${at.minute.toString().padLeft(2, '0')}'
      '${at.second.toString().padLeft(2, '0')}';

  static String _randomHex(int length) {
    final random = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(random.nextInt(16).toRadixString(16));
    }
    return buffer.toString();
  }
}
