/// 崩溃日志脱敏：落盘与上报前统一走这里。
///
/// 目标是「凭据值不离开设备」，不是做通用 PII 清洗：
/// - `mnk_` / `sk-` 开头的供应商密钥整段替换为 `***`；
/// - `Bearer <token>` 的 token 部分替换为 `***`；
/// - `api_key` / `token` / `secret` / `password` 等键后面的值替换为 `***`
///   （兼容 `key=value`、`key: value` 与 JSON `"key": "value"`）。
///
/// 日志本身的既有约定（不写转写/总结正文）不变；本函数不负责删正文，
/// 只保证凭据不会因为异常信息或堆栈被带出去。
library;

/// 一条文本的脱敏结果。
String sanitizeCrashText(String input) {
  if (input.isEmpty) return input;
  var text = input;

  // 供应商密钥前缀：mnk_xxx / sk-xxx（含 sk-proj- 之类的长串）。
  text = text.replaceAll(RegExp(r'(?<![A-Za-z0-9])mnk_[A-Za-z0-9._\-]+'), '***');
  text = text.replaceAll(RegExp(r'(?<![A-Za-z0-9])sk-[A-Za-z0-9._\-]+'), '***');

  // Bearer 认证头：保留 Bearer 前缀，只替换凭据本体。
  text = text.replaceAllMapped(
    RegExp(r'(\bBearer\s+)([A-Za-z0-9._~+/=\-]+)', caseSensitive: false),
    (match) => '${match.group(1)}***',
  );

  // 常见键的值：api_key=xxx / "token": "xxx" / secret: xxx。
  const keyNames =
      r'(?:api[_-]?key|apikey|access[_-]?token|refresh[_-]?token|github[_-]?token|'
      r'token|secret|password|passwd|pwd)';
  // JSON / YAML 风格的带引号键与值。
  text = text.replaceAllMapped(
    RegExp('(["\']$keyNames["\']\\s*[:=]\\s*)(["\'])(.*?)(\\2)', caseSensitive: false),
    (match) => '${match.group(1)}${match.group(2)}***${match.group(4)}',
  );
  // key=value / key: value（值到空白、逗号、分号、& 或右括号为止）。
  text = text.replaceAllMapped(
    RegExp('(\\b$keyNames\\b\\s*[:=]\\s*)([^\\s,;&\\)\\]}]+)', caseSensitive: false),
    (match) => '${match.group(1)}***',
  );

  return text;
}

/// 批量脱敏日志行。
List<String> sanitizeCrashLogs(Iterable<String> lines) => [
  for (final line in lines) sanitizeCrashText(line),
];
