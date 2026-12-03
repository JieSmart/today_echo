/// 今日回响日志层：`EchoLog` 是唯一的日志入口，内部由 Talker 收集。
///
/// 设计要点：
/// - 生产端按等级过滤，未达等级的日志不建字符串、不进 Talker；
/// - Talker 负责历史（最近 2000 条）；observer 把每条写到文件 + 控制台；
/// - 文件由 Dart 同步落盘（[RotatingFileLogSink]，8MB 轮转保留 1 份旧档），
///   不再使用任何系统日志工具（os.Logger / NSLog / android.util.Log）；
/// - 每个 engine / isolate 的 EchoLog 独立：主进程写 `app.log`，Android
///   服务 isolate 写 `app.service.log`，子 isolate 可配置为经 SendPort
///   转发到父 isolate。
library;

import 'dart:io';

import 'package:talker/talker.dart';

import 'rotating_file_log_sink.dart';

/// 日志等级（数值越大越严重；[off] 为关闭阈值）。
enum EchoLogLevel {
  verbose(0, 'VERBOSE'),
  debug(1, 'DEBUG'),
  info(2, 'INFO'),
  warning(3, 'WARN'),
  error(4, 'ERROR'),
  critical(5, 'CRITICAL'),
  off(6, 'OFF');

  const EchoLogLevel(this.severity, this.label);

  final int severity;
  final String label;

  /// 当前阈值是否允许 [level] 通过。
  bool allows(EchoLogLevel level) => level.severity >= severity && this != off;

  static EchoLogLevel fromName(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return EchoLogLevel.info;
  }
}

/// 规范化标签：标签是中文链路名，新代码优先用 [EchoTag]。
abstract final class EchoTag {
  static const startup = '启动';
  static const recorder = '录音';
  static const speech = '语音';
  static const triage = '判定';
  static const summary = '总结';
  static const retention = '留存';
  static const data = '数据';
  static const config = '配置';
  static const platform = '平台';
  static const window = '窗口';
  static const update = '更新';
  static const hud = 'HUD';
  static const diagnostics = '诊断';
  static const backgroundError = '后台错误';
  static const native = '原生';
}

/// 一条日志记录（可跨 isolate 传输；error/stack 已转成字符串）。
final class EchoLogRecord {
  const EchoLogRecord({
    required this.time,
    required this.level,
    required this.tag,
    required this.message,
    this.error,
    this.stackTrace,
  });

  final DateTime time;
  final EchoLogLevel level;
  final String tag;
  final String message;
  final String? error;
  final String? stackTrace;

  /// 文件/控制台的单行格式；堆栈续行缩进四格，便于 tail 阅读。
  String format() {
    final buffer = StringBuffer('[')
      ..write(_timestamp(time))
      ..write('][')
      ..write(level.label)
      ..write('][')
      ..write(tag)
      ..write('] ')
      ..write(message);
    final errorText = error;
    if (errorText != null && errorText.isNotEmpty) {
      buffer.write('：$errorText');
    }
    final stack = stackTrace;
    if (stack != null && stack.isNotEmpty) {
      for (final line in stack.split('\n')) {
        buffer.write('\n    ');
        buffer.write(line);
      }
    }
    return buffer.toString();
  }

  Map<String, Object?> toMap() => {
    'time': time.toIso8601String(),
    'level': level.name,
    'tag': tag,
    'message': message,
    if (error != null) 'error': error,
    if (stackTrace != null) 'stack': stackTrace,
  };

  factory EchoLogRecord.fromMap(Map<Object?, Object?> map) => EchoLogRecord(
    time: DateTime.tryParse(map['time'] as String? ?? '') ?? DateTime.now(),
    level: EchoLogLevel.fromName(map['level'] as String?),
    tag: map['tag'] as String? ?? '',
    message: map['message'] as String? ?? '',
    error: map['error'] as String?,
    stackTrace: map['stack'] as String?,
  );
}

/// 跨 isolate 转发：子 isolate 把记录交给父 isolate（通常是 SendPort.send）。
typedef EchoLogForwarder = void Function(Map<String, Object?> record);

/// 旧测试兼容出口（`setEchoLogSink`）：拿到格式化后的行。
typedef EchoLogLineSink = void Function(String line);

/// 日志中心。
final class EchoLog {
  EchoLog._();

  static EchoLogLevel _level = EchoLogLevel.info;
  static bool _console = false;
  static RotatingFileLogSink? _fileSink;
  static EchoLogForwarder? _forwarder;
  static EchoLogLineSink? _lineSink;
  static final List<String> _pendingFileLines = <String>[];
  static const int _maxPendingFileLines = 500;
  static Talker? _talker;

  static const int defaultMaxFileBytes = 8 * 1024 * 1024;
  static const int defaultMaxHistoryItems = 2000;

  static EchoLogLevel get level => _level;
  static bool get consoleEnabled => _console;

  /// 配置本 isolate/engine 的日志出口。
  ///
  /// - [file] 非空：写该文件（主进程 `logs/app.log`；服务 isolate
  ///   `logs/app.service.log`）；传 null 表示不写文件（HUD/子 isolate）。
  /// - [forwarder] 非空：改为转发到父 isolate（不建 Talker、不写文件）。
  static void configure({
    EchoLogLevel? level,
    bool? console,
    File? file,
    EchoLogForwarder? forwarder,
  }) {
    if (level != null) _level = level;
    if (console != null) _console = console;
    if (file != null) {
      _fileSink = RotatingFileLogSink(file, maxBytes: defaultMaxFileBytes);
      // 文件 sink 就绪前已经产生过日志（原生早期 flush、装配早期行）：
      // 按原顺序补写，避免这些行只在控制台/历史里、不进 app.log。
      if (_pendingFileLines.isNotEmpty) {
        final pending = List<String>.of(_pendingFileLines);
        _pendingFileLines.clear();
        for (final line in pending) {
          _fileSink!.write(line);
        }
      }
    } else if (forwarder == null) {
      _fileSink = null;
    }
    _forwarder = forwarder;
    if (forwarder == null) _talker ??= _createTalker();
  }

  /// 只改等级/控制台，不动文件与转发（设置页即时调整用）。
  static void setLevel(EchoLogLevel level) => _level = level;
  static void setConsole(bool enabled) => _console = enabled;

  /// 子 isolate 用：把记录交给父 isolate。
  static void configureForwarder(EchoLogForwarder forwarder, {EchoLogLevel? level}) {
    _forwarder = forwarder;
    if (level != null) _level = level;
  }

  /// 测试收尾：恢复默认并清空历史。
  static void reset() {
    _level = EchoLogLevel.info;
    _console = false;
    _fileSink = null;
    _forwarder = null;
    _lineSink = null;
    _pendingFileLines.clear();
    _talker = null;
  }

  /// 旧测试兼容：安装逐行 sink（不影响 Talker/文件）。
  static void setLineSink(EchoLogLineSink? sink) => _lineSink = sink;

  static void verbose(String tag, String message) => _emit(EchoLogLevel.verbose, tag, message);
  static void debug(String tag, String message) => _emit(EchoLogLevel.debug, tag, message);
  static void info(String tag, String message) => _emit(EchoLogLevel.info, tag, message);
  static void warning(String tag, String message) => _emit(EchoLogLevel.warning, tag, message);
  static void error(String tag, String message, [Object? error, StackTrace? stackTrace]) =>
      _emit(EchoLogLevel.error, tag, message, error: error, stackTrace: stackTrace);
  static void critical(String tag, String message, [Object? error, StackTrace? stackTrace]) =>
      _emit(EchoLogLevel.critical, tag, message, error: error, stackTrace: stackTrace);

  /// 外部记录（原生桥、父/子 isolate 转发）进入本 isolate 的 Talker。
  static void recordExternal(EchoLogRecord record) {
    if (!_level.allows(record.level)) return;
    _lineSink?.call(record.format());
    _rememberForFile(record);
    _talker?.log(record.format(), logLevel: _talkerLevel(record.level));
  }

  static void recordExternalMap(Map<Object?, Object?> map) =>
      recordExternal(EchoLogRecord.fromMap(map));

  /// 最近日志尾部（崩溃报告用）；优先 Talker 历史。
  static List<String> recentLines({int maxLines = 200}) {
    final talker = _talker;
    if (talker == null) return const [];
    final items = talker.history;
    if (items.isEmpty) return const [];
    final start = items.length > maxLines ? items.length - maxLines : 0;
    return [
      for (final data in items.skip(start))
        if (data is TalkerLog)
          data.message ?? data.generateTextMessage()
        else
          data.generateTextMessage(),
    ];
  }

  static void clearHistory() => _talker?.cleanHistory();

  /// 复杂异步函数的 enter/exit/耗时/异常一条龙（verbose 门槛，debug 级）。
  ///
  /// [details] 延迟求值：等级不够时不会构建参数摘要。
  static Future<T> trace<T>(
    String tag,
    String name,
    Future<T> Function() body, {
    String Function()? details,
  }) async {
    if (!_level.allows(EchoLogLevel.debug)) return body();
    final extra = details?.call();
    debug(tag, extra == null || extra.isEmpty ? '→ $name' : '→ $name（$extra）');
    final watch = Stopwatch()..start();
    try {
      final result = await body();
      debug(tag, '← $name（${watch.elapsedMilliseconds}ms）');
      return result;
    } catch (error, stackTrace) {
      EchoLog.error(tag, '$name 失败（${watch.elapsedMilliseconds}ms）', error, stackTrace);
      rethrow;
    }
  }

  /// 同步版 [trace]。
  static T traceSync<T>(String tag, String name, T Function() body, {String Function()? details}) {
    if (!_level.allows(EchoLogLevel.debug)) return body();
    final extra = details?.call();
    debug(tag, extra == null || extra.isEmpty ? '→ $name' : '→ $name（$extra）');
    final watch = Stopwatch()..start();
    try {
      final result = body();
      debug(tag, '← $name（${watch.elapsedMilliseconds}ms）');
      return result;
    } catch (error, stackTrace) {
      EchoLog.error(tag, '$name 失败（${watch.elapsedMilliseconds}ms）', error, stackTrace);
      rethrow;
    }
  }

  static void _emit(
    EchoLogLevel level,
    String tag,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!_level.allows(level)) return;
    final record = EchoLogRecord(
      time: DateTime.now(),
      level: level,
      tag: tag,
      message: message,
      error: error?.toString(),
      stackTrace: stackTrace?.toString(),
    );
    final forwarder = _forwarder;
    if (forwarder != null) {
      // 服务 isolate 等“文件 + 转发”模式：先落自己的文件，再交给父 isolate
      // 进主 Talker；不走本 isolate 的 Talker，避免双写。
      _fileSink?.write(record.format());
      forwarder(record.toMap());
      return;
    }
    _lineSink?.call(record.format());
    _rememberForFile(record);
    _talker?.log(record.format(), logLevel: _talkerLevel(level));
  }

  /// 文件 sink 未就绪时先记在内存里（上限 500 行），attachFile 时补写。
  static void _rememberForFile(EchoLogRecord record) {
    if (_fileSink != null || _forwarder != null) return;
    if (_pendingFileLines.length >= _maxPendingFileLines) {
      _pendingFileLines.removeAt(0);
    }
    _pendingFileLines.add(record.format());
  }

  static Talker _createTalker() => Talker(
    settings: TalkerSettings(
      useConsoleLogs: false,
      useHistory: true,
      maxHistoryItems: defaultMaxHistoryItems,
    ),
    observer: const _EchoObserver(),
  );

  static LogLevel _talkerLevel(EchoLogLevel level) => switch (level) {
    EchoLogLevel.verbose => LogLevel.verbose,
    EchoLogLevel.debug => LogLevel.debug,
    EchoLogLevel.info => LogLevel.info,
    EchoLogLevel.warning => LogLevel.warning,
    EchoLogLevel.error => LogLevel.error,
    EchoLogLevel.critical => LogLevel.critical,
    EchoLogLevel.off => LogLevel.critical,
  };
}

/// Talker observer：把每条消息写文件 + 控制台。
final class _EchoObserver extends TalkerObserver {
  const _EchoObserver();

  @override
  void onLog(TalkerData log) => _write(log.message ?? log.generateTextMessage());

  @override
  void onError(TalkerError err) => _write(err.generateTextMessage());

  @override
  void onException(TalkerException err) => _write(err.generateTextMessage());

  void _write(String line) {
    EchoLog._fileSink?.write(line);
    if (EchoLog._console) {
      // ignore: avoid_print
      print(line);
    }
  }
}

/// 旧 API 兼容：普通日志 = info。
void echoLog(String tag, String message) => EchoLog.info(tag, message);

/// 旧 API 兼容：错误日志 = error。
void echoLogError(String tag, String message, Object error, StackTrace? stackTrace) =>
    EchoLog.error(tag, message, error, stackTrace);

/// 旧测试兼容：安装逐行 sink；传 null 解除。
void setEchoLogSink(EchoLogLineSink? sink) => EchoLog.setLineSink(sink);

/// 片段 id 的日志短形（生产 id 前 8 位是日期，单日走查里区分不了片段）。
String echoShortId(String id) {
  if (id.length == 19 && id[8] == '-' && id[15] == '-') {
    return id.substring(9);
  }
  return id;
}

/// URL 的日志形：只保留 scheme + host。
String echoLogOrigin(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.host.isEmpty) {
    return '（无法解析的地址）';
  }
  return '${uri.scheme}://${uri.host}';
}

String _timestamp(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}'
      '.${time.millisecond.toString().padLeft(3, '0')}';
}
