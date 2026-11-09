/// 总结失败的错误文案净化：任何异常文本进 UI / 通知前先过这里。
///
/// 背景（2026-10-21 走查第 4 轮）：网关 504 时错误页与系统通知直接展示
/// 网关 HTML 原文——非技术用户看到整段 `<html><body>...504...` 完全无法
/// 理解。规则：
/// - 已是总结层异常系列（`SummaryException:` 等）：剥技术前缀与
///   「（原因：…）」尾巴，保留人话 message；
/// - 疑似技术垃圾（HTML 标签 / DOCTYPE / 网关状态码特征 / 超长）：归一为
///   「总结服务暂时不可用」，不附原文；
/// - 其余普通异常：保留原文但截断到 80 字附在人话提示后（供粗略排查）。
///
/// 纯函数、无依赖，UI（summary_page）与通知（summary_assembly）共用，
/// 保证两处口径一致。
library;

/// 总结层异常 toString 的技术前缀（echo_summary 的异常体系）。
const _exceptionPrefixes = [
  'SummaryException:',
  'SummaryRetriableException:',
  'SummaryNetworkException:',
  'SummaryAuthException:',
  'SummaryQuotaException:',
  'SummaryResponseFormatException:',
  'FeishuPublishException:',
  'FeishuApiException:',
];

/// 判定为技术垃圾的长度上限。
const _garbageLengthLimit = 200;

/// 普通异常保留在提示里的原文长度上限。
const _detailLengthLimit = 80;

/// 把异常文本变成用户语言（见库注释的规则）。
String sanitizeSummaryError(String raw) {
  final text = raw.trim();
  if (text.isEmpty) {
    return '生成失败，请稍后重试';
  }

  for (final prefix in _exceptionPrefixes) {
    if (text.startsWith(prefix)) {
      return _humanMessage(text.substring(prefix.length).trim());
    }
  }

  if (_looksLikeTechnicalGarbage(text)) {
    return '总结服务暂时不可用（网络或网关超时），请稍后重试';
  }

  final detail = text.length > _detailLengthLimit
      ? '${text.substring(0, _detailLengthLimit)}…'
      : text;
  return '生成失败，请稍后重试（$detail）';
}

/// 已知异常系列的正文：去掉「（原因：…）」技术尾巴，超长时截断兜底。
String _humanMessage(String rest) {
  final paren = rest.indexOf('（原因：');
  final message = paren > 0 ? rest.substring(0, paren) : rest;
  if (message.length > _detailLengthLimit) {
    return '${message.substring(0, _detailLengthLimit)}…';
  }
  return message;
}

/// 是否疑似网关 / 代理吐回的技术垃圾（HTML、状态码、超长文本）。
bool _looksLikeTechnicalGarbage(String text) {
  if (text.length > _garbageLengthLimit) {
    return true;
  }
  final lower = text.toLowerCase();
  if (lower.contains('<!doctype') ||
      lower.contains('<html') ||
      lower.contains('html>') ||
      lower.contains('<body') ||
      lower.contains('<head')) {
    return true;
  }
  if (RegExp(r'<[a-zA-Z][^>]*>').hasMatch(text)) {
    return true; // HTML 标签（<center>、<hr/> 等）
  }
  return lower.contains('504') ||
      lower.contains('502') ||
      lower.contains('gateway timeout') ||
      lower.contains('bad gateway');
}
