# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

只有作者本人（非技术型中文用户）。白天在线下面对面会议、讨论中工作，人离麦克风 1–3 米；MacBook 全天插电开盖放在桌上，安卓手机随身。想在晚上回看「今天干了什么」。

## Product Purpose

今日回响（工作名，候选「闻声」）全天监听麦克风：有人声自动录音，连续 5 分钟无人声停止；录完在本机降噪、转文字、区分说话人；每天 22:00 把当天文字稿发给云端大模型生成总结，存本地并推送飞书。成功 = 不用操心就有一份可信的每日记录。

## Positioning

录音与语音识别全部在本机完成，录音文件永不离开设备；只有文字发给用户自己配置的大模型。

## Operating Context

- 常驻：macOS 菜单栏 + 主窗口；Android 前台服务常驻通知。
- 首次启动需要：隐私说明、麦克风授权、下载本地语音模型（数十 MB 到约 1GB）。国内网络下 GitHub 可能慢或中断，需自动选择更快的下载源（GitHub / hf-mirror）并可续传。
- 模型分高 / 中 / 低三档：中档 SenseVoice（默认，Mac 与安卓旗舰），低档 Paraformer small（安卓中低端），高档 Qwen3-ASR 0.6B（更准、支持术语表、体积约 1GB、更慢）。切换档位时新档下载完成后自动删除旧档。

## Capabilities and Constraints

- Flutter 3.47 / Material 3，Android + macOS 优先，将来 iOS/Windows/Linux 并开源（Apache-2.0）。
- 界面中英双语（中文为主），Lucide 图标。
- 产品名集中在 `AppIdentity` 一处配置，尚未最终确定。
- 未定：飞书与智谱的真实联调。

## Brand Commitments

- 主色橄榄绿 `#5B7C3E`，录音中状态红橙 `#C9412E`（已获用户批准）。
- 名字「今日回响」的意象：一天的声音在夜里回响成文字。

## Evidence on Hand

无真实用户、无评测数据；模型准确率只引用上游公开说法，不得编造指标。

## Product Principles

1. 隐私是机制不是口号：界面要让人看见「录音留在本机」。
2. 默认就对：自动检查、自动推荐、自动选源，用户只需确认。
3. 诚实的数字：大小、速度、剩余时间、剩余空间都给真实值，不估不吹。
4. 不打扰：后台常驻但安静，只在需要用户时出声。

## Accessibility & Inclusion

所有图标按钮有语义标签；支持系统字号放大到 200% 不溢出；颜色对比 ≥ AA。
