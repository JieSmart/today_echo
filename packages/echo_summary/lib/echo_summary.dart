/// 今日回响总结与外发层（纯 Dart 包）。
///
/// - [PromptBuilder]：把当天文字稿、日期、术语表组装成大模型消息，超长自动分块；
/// - [ClaudeSummaryGenerator]：Claude 协议（Anthropic Messages API 兼容）接口生成总结；
/// - [MarkdownToFeishuBlocks]：总结 Markdown 转飞书 docx blocks；
/// - [FeishuClient]：飞书租户令牌、云文档、权限与消息接口；
/// - [FeishuSummaryPublisher]：把总结发布为飞书云文档并通知接收人。
///
/// 隐私约束：本包任何代码只发送文字，不读取任何文件。
library;

export 'src/feishu/feishu_client.dart';
export 'src/feishu/feishu_summary_publisher.dart';
export 'src/llm/claude_summary_generator.dart';
export 'src/llm/claude_triage_judge.dart';
export 'src/llm/endpoint.dart';
export 'src/llm/model_catalog.dart';
export 'src/llm/openai_compatible_client.dart';
export 'src/llm/openai_sse.dart';
export 'src/llm/openai_triage_judge.dart';
export 'src/markdown/markdown_to_feishu_blocks.dart';
export 'src/prompt/prompt_builder.dart';
export 'src/summary_exceptions.dart';
