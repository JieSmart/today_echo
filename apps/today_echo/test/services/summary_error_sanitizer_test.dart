/// 总结错误文案净化测试：SummaryException 人话、504 HTML 归一、超长截断、空串。
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:today_echo/services/summary_error_sanitizer.dart';

void main() {
  group('sanitizeSummaryError', () {
    test('SummaryException：剥前缀与人话 message 保留', () {
      expect(
        sanitizeSummaryError('SummaryException: 未配置大模型 API Key，请先在设置中填写'),
        '未配置大模型 API Key，请先在设置中填写',
      );
    });

    test('SummaryException：去掉「（原因：…）」技术尾巴', () {
      expect(
        sanitizeSummaryError('SummaryException: 大模型鉴权失败（HTTP 401），请检查 API key（原因： DioException）'),
        '大模型鉴权失败（HTTP 401），请检查 API key',
      );
    });

    test('各 SummaryException 子类前缀都认', () {
      expect(
        sanitizeSummaryError('SummaryNetworkException: 大模型请求超时'),
        '大模型请求超时',
      );
      expect(
        sanitizeSummaryError('SummaryRetriableException: 大模型限流（429），请稍后重试'),
        '大模型限流（429），请稍后重试',
      );
      expect(
        sanitizeSummaryError('SummaryAuthException: 大模型鉴权失败（HTTP 403）'),
        '大模型鉴权失败（HTTP 403）',
      );
      expect(
        sanitizeSummaryError('SummaryQuotaException: 大模型额度不足（402）'),
        '大模型额度不足（402）',
      );
      expect(
        sanitizeSummaryError('FeishuPublishException: 飞书发布失败（创建云文档）：网络错误'),
        '飞书发布失败（创建云文档）：网络错误',
      );
    });

    test('504 网关 HTML 原文归一为人话，不出现 HTML 痕迹', () {
      final html =
          '<html>\r\n<head><title>504 Gateway Time-out</title></head>\r\n'
          '<body>\r\n<center><h1>504 Gateway Time-out</h1></center>\r\n'
          '<hr><center>openresty</center>\r\n</body>\r\n</html>';
      final result = sanitizeSummaryError(html);
      expect(result, '总结服务暂时不可用（网络或网关超时），请稍后重试');
      expect(result, isNot(contains('<')));
      expect(result, isNot(contains('openresty')));
    });

    test('DOCTYPE 开头的网关页归一', () {
      final result = sanitizeSummaryError(
        '<!DOCTYPE html><html><head><meta charset="utf-8"></head><body>504</body></html>',
      );
      expect(result, '总结服务暂时不可用（网络或网关超时），请稍后重试');
    });

    test('含 502 / bad gateway 特征的短文本归一', () {
      expect(
        sanitizeSummaryError('Bad Gateway'),
        '总结服务暂时不可用（网络或网关超时），请稍后重试',
      );
      expect(
        sanitizeSummaryError('upstream returned 502'),
        '总结服务暂时不可用（网络或网关超时），请稍后重试',
      );
    });

    test('超长普通异常（非 HTML）：整体也按垃圾归一，不把 300 字贴上屏', () {
      final long = 'x' * 300;
      final result = sanitizeSummaryError('Exception: $long');
      expect(result, '总结服务暂时不可用（网络或网关超时），请稍后重试');
    });

    test('接近上限的正常长度异常：走保留分支并截断到 80 字', () {
      // 200 字以内（不触发垃圾判定）但超过 80 字（触发截断）。
      final body = 'y' * 150;
      final result = sanitizeSummaryError('StateError: $body');
      // 括号内的细节 = 整段原文截断到 80 字 + 省略号（截断对整段做，
      // 含异常类名前缀）。
      final inner = result.substring('生成失败，请稍后重试（'.length, result.length - 1);
      expect(inner.startsWith('StateError: '), isTrue);
      expect(inner.endsWith('…'), isTrue);
      expect(inner, hasLength(80 + 1));
    });

    test('普通短异常：原文完整保留', () {
      expect(
        sanitizeSummaryError('Exception: 额度不足'),
        '生成失败，请稍后重试（Exception: 额度不足）',
      );
    });

    test('空串与纯空白：给通用失败提示', () {
      expect(sanitizeSummaryError(''), '生成失败，请稍后重试');
      expect(sanitizeSummaryError('   \n  '), '生成失败，请稍后重试');
    });

    test('短 HTML 片段（无 doctype 无 504）也按垃圾归一', () {
      expect(
        sanitizeSummaryError('<center><h1>Service Unavailable</h1></center>'),
        '总结服务暂时不可用（网络或网关超时），请稍后重试',
      );
    });

    test('与人话正常 message 冲突时不误伤：不含特征的技术短句走保留分支', () {
      // 无 HTML、无网关码、长度正常：按普通异常保留原文。
      expect(
        sanitizeSummaryError('SocketException: Connection refused'),
        '生成失败，请稍后重试（SocketException: Connection refused）',
      );
    });
  });
}
