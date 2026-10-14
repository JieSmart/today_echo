# echo_summary

今日回响的总结与外发层（**纯 Dart**）：Claude 协议（Anthropic Messages API 兼容）大模型生成每日总结、发布飞书
云文档并通知接收人。隐私约束：只发送文字（文字稿 + 术语表），不读取任何文件。

实现 echo_core 的 `SummaryGenerator` 与 `SummaryPublisher` 契约。

## 主要类

- `PromptBuilder`：当天文字稿 + 日期 + 术语表 → 提示词；超长按字符预算 map-reduce
  分块（`singleUser` / `mapUsers` / `reduceUser`）。
- `ClaudeSummaryGenerator`：Claude 协议（Anthropic Messages API 兼容）的
  `POST /v1/messages` dio 直连（智谱 GLM 的 Anthropic 兼容端点等），低 temperature，
  429/5xx 指数退避重试，超长自动 map-reduce。
- `MarkdownToFeishuBlocks`：总结 Markdown → 飞书 docx block JSON（标题、段落、
  列表、行内样式、代码块、分割线）。
- `FeishuClient`：飞书开放平台 dio 直连（租户令牌、创建文档、写块、加协作者、发消息）。
- `FeishuSummaryPublisher`：串联上述步骤发布总结；失败抛携带步骤信息的
  `FeishuPublishException`。
- 异常体系见 `summary_exceptions.dart`：底层 HTTP / SDK 错误统一转成中文消息异常。

## 测试

```bash
dart test   # 本包目录；纯 Dart，不依赖 Flutter
```
