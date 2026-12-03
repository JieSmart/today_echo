# 今日回响（TodayEcho）

全天自动录音、全程本机处理、按任务意义归置、点击才总结的声音日记——面向个人自用的 Flutter 应用（Android + macOS）。

挂上麦克风就不用再管：检测到人声才开始录（触发前 5 秒已预录，不丢开头），连续没人说话自动收尾；每段录完在本机降噪、转写、区分说话人，并判定这段是不是在谈正事——不是正事的进「最近删除」，疑似正事的等你确认；晚上回看时点一下「总结」，当天正事才发给大模型生成 Markdown 总结。一个月后仍能凭一句话搜到那天的对话。

## 四条链路

1. **录音**：VAD 人声触发 + 预录兜底 + 录制中实时字幕（本机流式模型，可选远程识别）。
2. **处理**：整段降噪 → 转写（本机三档模型；可选自部署远程 ASR，默认关闭）→ 说话人分离 → 任务意义三分类判定。
3. **总结**：用户点击才发生，不存在定时自动生成；当天确认过的正事按片段组装发给用户自配置的大模型。
4. **留存**：SQLite FTS5 中文全文检索；原始/降噪音频按保留天数到期清理，文字稿与总结永久保留。

## 隐私立场

音频与转写全部在本机完成（sherpa-onnx 本机模型），不托付给任何第三方服务商。只有文字——且只在用户点击「总结」时——才发给用户自己配置的大模型接口（Claude 协议 / Anthropic Messages API 兼容端点，地址与模型名均由用户自填，默认留空）。远程转写与远程实时字幕同样只指向用户自部署的服务，默认关闭。应用还有两处不含内容的对外请求：下载语音模型（GitHub Release / hf-mirror / ModelScope）与「检查更新」（只请求 GitHub 公开的 release 列表，仅发送应用版本与平台信息，不上传任何录音、文字或文件路径）。

## 仓库结构

pub workspace，单一 `pubspec.lock`：

| 目录 | 职责 |
|---|---|
| `apps/today_echo` | Android + macOS App：界面、后台录音服务、依赖装配 |
| `packages/echo_core` | 领域模型与模块契约（模块之间只经它通信） |
| `packages/echo_audio` | 麦克风采集、WAV 输入源与写盘 |
| `packages/echo_speech` | sherpa-onnx：VAD、降噪、转写、说话人分离、模型下载 |
| `packages/echo_data` | drift + SQLite：录音/文字稿（FTS5）/总结/设置 |
| `packages/echo_summary` | Claude 协议总结与判定、飞书发布 |
| `packages/echo_platform` | macOS 原生插件（防休眠、自启、安全作用域书签） |
| `packages/echo_acceptance` | 端到端验收测试（真实组件拼流水线） |

## 构建与运行

```bash
flutter pub get        # workspace 根目录执行
dart analyze           # 零告警为准
```

- **模型进入应用后下载**：首次启动引导会下载本机语音模型（低/中/高三档，GitHub Release 或 hf-mirror 自动选源、支持断点续传）；模型文件不进仓库。
- **测试**：纯 Dart 包（echo_core、echo_summary 等）用 `dart test`；依赖 Flutter 的（apps/today_echo、echo_acceptance）必须 `flutter test`。
- **l10n**：只改 `apps/today_echo/lib/l10n/*.arb`（中英两份），`app_localizations*.dart` 是 `flutter gen-l10n` 的生成物，不手改。
- **macOS windowing 轨道**（HUD 独立小窗）：需要 main channel SDK + 本地 nativeapi 补丁，根 `pubspec.yaml` 里已把对应 `dependency_overrides` 整段注释保留，做法见 `docs/CONTRIBUTING.md`「多窗口备注」；stable SDK 下 hosted nativeapi 可正常解析，无需补丁。
- **日志**：`EchoLog`（`packages/echo_logging`，内部 Talker）是唯一入口，六级 + `trace/traceSync`；文件由 Dart 直接写 `<数据根>/logs/app.log`（8MB 轮转），Android 服务 isolate 另写 `app.service.log`；控制台输出可在设置页开关（debug 默认开、release 默认关）。macOS `os.Logger`/unified logging、Android `android.util.Log` 与原生日志文件写入已全部退役，原生只经 `NativeLogBridge` 转发给 Dart。设置页「日志」可调等级、看最近日志、打开日志目录。崩溃报告的「最近日志」优先取 Talker 历史；有崩溃且配置了大模型时，下次启动自动生成四段大白话原因（脱敏摘要发送，设置可关）。Talker 不接任何后端，不发起网络请求。
- **崩溃收集只在本地**：不做任何云端上报。macOS 原生信号处理器写 `<数据根>/crashes/native/native-*.json`，下一轮启动导入为崩溃报告；Dart/Flutter 异常写现有崩溃库。`native.log` 和崩溃 zip 都在本机。

## 文档

- `docs/PRODUCT.md` — 产品事实（链路、口径、能力与约束）
- `docs/DESIGN.md` — 视觉与交互规范（「灯下誊写」基调）
- `docs/CONTRIBUTING.md` — 开发约定（仓库结构、规则、各链路实现备注）

## 许可

Apache-2.0，见 [LICENSE](LICENSE)。
