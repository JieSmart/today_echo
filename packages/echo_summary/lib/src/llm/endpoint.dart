/// 大模型端点 URL 归一：由 baseUrl 与 API 路径拼出最终请求地址。
///
/// 规则与各协议客户端（Claude / OpenAI 兼容）共用：
/// - baseUrl 首尾空白与尾部斜杠忽略；
/// - baseUrl 已以 `/v1` 结尾时直接追加 path，否则补 `/v1` 再追加——
///   用户在设置里常把 baseUrl 填成 `https://host` 或 `https://host/v1/`，
///   两种写法都必须得到同一个端点。
///
/// 例：`buildEndpoint('https://llm.example.com/', '/messages')` →
/// `https://llm.example.com/v1/messages`。
library;

/// 归一 baseUrl 并拼上 API 路径（path 以 `/` 开头，如 `/messages`）。
Uri buildEndpoint(String baseUrl, String path) {
  var base = baseUrl.trim();
  while (base.endsWith('/')) {
    base = base.substring(0, base.length - 1);
  }
  final full = base.endsWith('/v1') ? '$base$path' : '$base/v1$path';
  return Uri.parse(full);
}

/// `sk-` 形态 API key 的打码正则：8 位以上 base64url 字符即视为 key。
final RegExp _skLikePattern = RegExp(r'sk-[A-Za-z0-9_-]{8,}');

/// 对错误文案做 key 形态打码：`sk-…`（≥8 位）→ `sk-***`。
///
/// 用途：网关/端点的错误 message 有时会原样回显请求里的 Authorization
/// key（如「Invalid API key provided: sk-abc123…」）。异常 message 会进
/// UI 结果行与 echoLogError 日志，落盘前必须盖住。其他形态的 key 无法
/// 穷举，至少盖住最常见的 `sk-` 家族。
String maskKeyLike(String message) => message.replaceAll(_skLikePattern, 'sk-***');
