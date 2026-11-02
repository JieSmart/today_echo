/// 每日总结与外发的契约：调用云端大模型、推送飞书、读取密钥。实现在 echo_summary。
///
/// 大模型走 Claude 协议（Anthropic Messages API 兼容接口）。
/// 隐私约束：这里的任何实现只允许发送文字，绝不读取或上传音频文件。
library;

/// 一段带时间与说话人的文字稿，作为总结输入。
final class SummaryInputSegment {
  const SummaryInputSegment({required this.startedAt, required this.lines});

  final DateTime startedAt;

  /// 已格式化好的行，如 `[09:30:15] 说话人 1：……`。
  final List<String> lines;
}

/// 云端大模型（Claude 协议 / Anthropic Messages API 兼容接口）的连接配置。
///
/// baseUrl 与 model 均由调用方从用户设置传入（baseUrl 需带 `/v1`），默认值为空、
/// 不预填任何厂商端点；生产装配见 app 端 summary_assembly.dart。
final class LlmConfig {
  const LlmConfig({
    this.baseUrl = '',
    this.model = '',
    required this.apiKey,
  });

  final String baseUrl;
  final String model;
  final String apiKey;
}

/// 根据当天的文字稿生成 Markdown 总结。
abstract interface class SummaryGenerator {
  /// [glossary] 为用户的术语表，用于纠正转写中的专有名词拼写。
  Future<String> generate({
    required DateTime day,
    required List<SummaryInputSegment> segments,
    List<String> glossary = const [],
  });
}

/// 飞书自建应用的凭据与接收人。
final class FeishuConfig {
  const FeishuConfig({
    required this.appId,
    required this.appSecret,
    required this.receiveId,
    this.receiveIdType = 'open_id',
  });

  final String appId;
  final String appSecret;

  /// 接收消息的用户或群 id。
  final String receiveId;

  /// `open_id` / `user_id` / `chat_id` / `email` 等。
  final String receiveIdType;
}

/// 把总结写成飞书云文档，并给接收人发一条附文档链接的消息。
abstract interface class SummaryPublisher {
  /// 返回创建好的云文档链接。
  Future<String> publish({required String title, required String markdown});
}

/// 密钥存储，只用来放 API key 与飞书密钥。
///
/// 生产实现是 SQLite 配置库（`ConfigStore` 加 `secret.` 前缀）；系统钥匙串
/// 只在旧版配置的一次性迁移里作为来源读取。
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

/// [SecretStore] 中使用的键名。
abstract final class SecretKeys {
  static const llmApiKey = 'llm.api_key';

  /// 远程 ASR 服务的可选鉴权 key（服务端当前不校验，预留收紧时使用）。
  static const asrApiKey = 'asr.api_key';
  static const feishuAppSecret = 'feishu.app_secret';
}
