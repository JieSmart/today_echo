/// 飞书总结发布器：生成 blocks → 创建文档 → 写入内容 → 加协作者 → 发消息。
///
/// 串联 [FeishuClient] 的各步接口；任一步失败时抛出带步骤信息的
/// [FeishuPublishException]。只发送文字，不读取任何文件。
library;

import 'package:echo_core/echo_core.dart';

import '../markdown/markdown_to_feishu_blocks.dart';
import '../summary_exceptions.dart';
import 'feishu_client.dart';

/// [SummaryPublisher] 的飞书实现。
class FeishuSummaryPublisher implements SummaryPublisher {
  FeishuSummaryPublisher({
    required this.config,
    this.client,
    this.converter = const MarkdownToFeishuBlocks(),
  });

  /// 飞书应用凭据与接收人。
  final FeishuConfig config;

  /// 可注入的飞书客户端；为空时按配置懒创建（测试注入替身用）。
  FeishuClient? client;

  /// Markdown 转换器。
  final MarkdownToFeishuBlocks converter;

  /// 懒初始化客户端，便于测试注入替身。
  FeishuClient _ensureClient() =>
      client ??= FeishuClient(appId: config.appId, appSecret: config.appSecret);

  @override
  Future<String> publish({required String title, required String markdown}) async {
    // 空总结/只有标题不创建云文档：否则飞书里会留下一个空白文档，接收人点开
    // 只看到标题，既浪费一次 API 调用，也让「总结已推送」变成误导。
    if (markdown.trim().isEmpty) {
      throw const FeishuPublishException(step: '转换 Markdown', message: '总结内容为空，未创建飞书文档');
    }

    final feishu = _ensureClient();
    final blocks = _wrapSyncStep('转换 Markdown', () => converter.convert(markdown));
    if (!blocks.any(_hasBody)) {
      throw const FeishuPublishException(step: '转换 Markdown', message: '总结只有标题、没有正文，未创建飞书文档');
    }

    final documentId = await _wrapStep('创建云文档', () => feishu.createDocument(title: title));

    await _wrapStep('写入文档内容', () => feishu.createBlocks(documentId: documentId, blocks: blocks));

    final memberType = _memberTypeFor(config.receiveIdType);
    if (memberType != null) {
      // 机器人创建的文档默认只有应用可见，必须给接收人加协作者权限。
      await _wrapStep(
        '添加文档权限',
        () => feishu.addPermissionMember(
          token: documentId,
          memberType: memberType,
          memberId: config.receiveId,
          perm: 'edit',
        ),
      );
    }

    // 创建文档接口不返回域名，使用开放平台通用跳转链接。
    final documentUrl = 'https://feishu.cn/docx/$documentId';
    final overview = _extractOverview(markdown);

    await _wrapStep(
      '发送总结消息',
      () => feishu.sendMessage(
        receiveId: config.receiveId,
        receiveIdType: config.receiveIdType,
        title: title,
        overview: overview,
        documentUrl: documentUrl,
      ),
    );
    return documentUrl;
  }

  /// 是否是正文块：标题、分割线不算正文；列表/段落/代码块都算。
  bool _hasBody(Map<String, dynamic> block) {
    const headingsAndDivider = {
      MarkdownToFeishuBlocks.blockHeading1,
      MarkdownToFeishuBlocks.blockHeading2,
      MarkdownToFeishuBlocks.blockHeading3,
      MarkdownToFeishuBlocks.blockDivider,
    };
    return !headingsAndDivider.contains(block['block_type']);
  }

  /// 把 receive_id_type 映射为加权限接口的 member_type；
  /// 群聊（chat_id）无法加个人协作者，返回 null 跳过。
  String? _memberTypeFor(String receiveIdType) => switch (receiveIdType) {
    'open_id' => 'openid',
    'user_id' => 'userid',
    'unionid' => 'unionid',
    'email' => 'email',
    'openchat' => 'openchat',
    'chat_id' => null,
    _ => receiveIdType,
  };

  /// 从总结里提取「一句话概览」：第一段非标题、非列表项的正文行；
  /// 找不到就用前 100 个字符。
  String _extractOverview(String markdown) {
    String? candidate;
    for (final line in markdown.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      candidate ??= trimmed;
      final isListItem =
          trimmed.startsWith('- ') ||
          trimmed.startsWith('* ') ||
          RegExp(r'^\d+[.、)] ').hasMatch(trimmed);
      if (!isListItem) {
        candidate = trimmed;
        break;
      }
    }
    final overview = candidate ?? markdown.trim();
    return overview.length > 100 ? '${overview.substring(0, 100)}…' : overview;
  }

  /// 包裹一步异步操作：失败时抛出带步骤信息的异常（保留原因）。
  Future<T> _wrapStep<T>(String step, Future<T> Function() action) async {
    try {
      return await action();
    } on FeishuPublishException {
      rethrow; // 已带步骤信息（如 client 内部的分批描述）。
    } on Object catch (error) {
      throw FeishuPublishException(
        step: step,
        message: error is SummaryException ? error.message : '未知错误',
        cause: error,
      );
    }
  }

  T _wrapSyncStep<T>(String step, T Function() action) {
    try {
      return action();
    } on Object catch (error) {
      throw FeishuPublishException(step: step, message: '未知错误', cause: error);
    }
  }
}
