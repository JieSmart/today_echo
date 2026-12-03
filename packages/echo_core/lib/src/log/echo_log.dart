/// 应用日志行：全仓唯一的日志生产出口。
///
/// 其余代码一律经 [echoLog] / [echoLogError] 打日志，不直接 `print` /
/// `debugPrint`。Dart 只负责生产「一行一事」的日志行，控制台输出已退役：
/// macOS 上由原生层统一落 `logs/native.log` 并写入 unified logging，Android
/// 由原生层写 logcat 与同一相对路径的 `native.log`；没有注册 sink 的测试 /
/// 纯 Dart 环境保持静默。
///
/// - **标签是中文链路名**，定死十一个：`启动`、`录音`、`语音`、`判定`、`总结`、
///   `留存`、`数据`、`配置`、`平台`、`窗口`，另有 `后台错误` 专门承接
///   各处 onError 回调汇入的异常；
/// - **一行一事**：一行说清一个事件，简明中文、带关键数据（片段 id 取时间段
///   `HHMMSS-mmm`、时长 `X.Xs` / `Nms`、句数 / 字数）；
/// - **隐私红线**：不打 API Key / token / webhook 凭据；不打转写与总结的文本
///   全文（只打长度 / 句数 / 标题）；baseUrl 只打 scheme + host；
/// - **高频流绝不打**：电平、VAD 帧、实时字幕逐句结果、流水线逐条进度都不打日志；
/// - 输出是同步的，可以安全插在事件点，不改变异步时序。
library;

/// 日志 sink：每条日志交给它一份完整行（含时间与标签）。
///
/// 默认 null 时静默丢弃（不会退回 stdout）。App 启动时指向 macOS 原生
/// `NativeLogSink`（`logs/native.log` + unified logging），崩溃收集再从
/// 文件尾部读最近 200 行。sink 自身抛错会被吞掉，绝不让日志拖垮业务。
typedef EchoLogSink = void Function(String line);

EchoLogSink? _sink;

/// 安装 / 替换日志 sink；传 null 解除（测试收尾用）。
void setEchoLogSink(EchoLogSink? sink) => _sink = sink;

/// 输出一条事件日志：`[HH:mm:ss.SSS][标签] 事件`。
void echoLog(String tag, String message) {
  _emit('[${_timestamp()}][$tag] $message');
}

/// 输出一条错误日志：同格式，附错误与（可选的）堆栈。
void echoLogError(String tag, String message, Object error, StackTrace? stackTrace) {
  final stack = stackTrace == null ? '' : '\n$stackTrace';
  _emit('[${_timestamp()}][$tag] $message：$error$stack');
}

void _emit(String line) {
  final sink = _sink;
  if (sink == null) return;
  try {
    sink(line);
  } catch (_) {
    // 日志落盘失败不能反过来打断业务。
  }
}

/// 片段 id 的日志短形。
///
/// 生产 id 形如 `20261020-143025-123`，前 8 位是日期、单日走查里区分不了
/// 片段，因此取时间段 `143025-123`；其他格式（测试自造 id）原样返回。
String echoShortId(String id) {
  if (id.length == 19 && id[8] == '-' && id[15] == '-') {
    return id.substring(9);
  }
  return id;
}

/// URL 的日志形：只保留 scheme + host（如 `https://llm.example.com`）。
///
/// 给大模型 baseUrl 之类的地址打日志用：不落路径与 query，杜绝误打凭据。
String echoLogOrigin(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.host.isEmpty) {
    return '（无法解析的地址）';
  }
  return '${uri.scheme}://${uri.host}';
}

/// 当前时刻的 `HH:mm:ss.SSS`。
String _timestamp() {
  final now = DateTime.now();
  return '${_two(now.hour)}:${_two(now.minute)}:${_two(now.second)}'
      '.${now.millisecond.toString().padLeft(3, '0')}';
}

String _two(int value) => value.toString().padLeft(2, '0');
