# 调研：AudioScript「声稿」——同类项目代码级对比

日期：2026-11-17。调研对象：https://github.com/niyongsheng/AudioScript（浅克隆 `git clone --depth 1` 至 /tmp 读码）。
对比基准：今日回响 `docs/PRODUCT.md` + 仓库代码（本文件只记 AudioScript 侧事实与结论，不重复今日回响文档）。

## 一、AudioScript 是什么

**一句话**：跨平台桌面「离线同传字幕工具」——监听系统声音/麦克风，把外语播客、视频、会议实时转成「原文 + 译文」双语悬浮字幕，识别与翻译全部本机完成。

- 终点：**实时看懂**（正在播的内容，边听边看字幕）。
- 用户：看外语内容的人（播客、视频、线上会议）。
- 平台：macOS 14.2+ / Windows 10+ / Ubuntu 24（纯桌面，无移动端）。
- 活跃度：382 stars、126 commits、最新提交 2026-11-17（很活跃）；MIT 开源，有官网（audioscript.looplooptech.com）。
- 代码量：Rust 后端约 21k 行（21 个模块），React/TS 前端约 16k 行。

### 技术栈（与今日回响对照）

| 层 | AudioScript | 今日回响 |
|---|---|---|
| 外壳 | Tauri 2.12（Rust + WebView） | Flutter 3.47（原生渲染） |
| 前端 | React 19 + TS + Vite + Tailwind | Flutter widgets |
| ASR | sherpa-onnx 1.13（Rust crate） | sherpa_onnx 1.13.8（Dart 包，同一上游） |
| VAD | Silero VAD（sherpa-onnx 内） | Silero VAD（sherpa-onnx 内） |
| 翻译 | CTranslate2 本地 NMT（opus-mt / LMT-60 / NLLB-200）+ macOS 26 系统翻译 | 无翻译；判定义务与总结走用户自配云端 LLM |
| 系统音频 | flexaudio（Core Audio Process Tap / WASAPI loopback / PipeWire） | 无（只采麦克风） |
| 悬浮窗 | tauri-nspanel（跨全屏 NSPanel） | desktop_multi_window 子窗 HUD |
| 存储 | V0.1 无持久化（内存真相源 + Markdown 手动导出） | drift + SQLite（FTS5 检索） |
| 遥测 | Aptabase 匿名统计 + Sentry 崩溃上报（默认开，可关） | 无遥测 |

## 二、核心链路（读码归纳）

```
采集（系统声音/指定应用/麦克风/混合，flexaudio）
  → 16kHz 单声道（采集层重采样，TARGET_SAMPLE_RATE 全局不变量）
  → 100ms 切块（1600 采样点），采集回调不推理
  → Silero VAD 切句（流式引擎）或 VAD 切段（离线 Qwen3）
  → AsrEngine trait：feed_pcm 返回 delta（partial/final），flush 收尾
  → TranscriptStore 段落状态机：partial → final → edited（用户编辑后永久锁定）
  → 只翻 final（partial 每 100ms 整句改写，不浪费算力）
  → 翻译 worker 线程（有界队列 32，溢出丢最旧，失败置 failed 不阻断）
  → Tauri event 节流 ≥100ms 广播 → 悬浮窗 / 主窗口
  → 用户手动导出 Markdown（只含 final/edited）
```

关键机制：
1. **三态段落 + revision**：同一 `id` 跨 partial→final 保持，`revision` 递增；`edited` 永久锁定，引擎输出永不覆盖；崩溃最多丢当前未定稿一句。SPEC §4.2 明确「partial MUST NOT 落盘」。
2. **端点检测显式赋值**：sherpa-onnx 默认端点阈值全是 0.0，只开开关会「出字但永不切分」——SPEC 要求验收必须断言端点触发（`default_profile_is_interpretation` 等测试钉住；默认同传预设 rule2=0.8s / rule3=8s）。
3. **静音诊断体系**（§6.1，今日回响最值得借鉴的一块）：
   - 虚拟回环设备「打开成功但返回数字静音」陷阱：枚举时标 `isLoopback`，只视觉提示不自动切换；
   - 音频心跳：每 5s 统计 RMS，`rms < 1e-4`（约 -80dBFS）判静音记 WARN，阈值刻意留低（宁可漏报不误报故障）；
   - **分场景提示文案**：按「有没有出过字 × 音源类型」给不同诊断（出过字 → 多半只是暂时无音频；没出字 + 回环 → 确认播放器出声 / 检查权限；没出字 + 麦克风 → 未授权/被占用/虚拟设备）；
   - **probe_loopback 主动自测**：会话开始前试采 5.5s 读 `terminal_error()`，区分 `TapRejected`（权限被拒，已证明）与 `SilentWhilePlaying`（强指向未证明）；首次创建 tap 弹授权窗期间拿 0 帧 → 自动重测一次。
4. **语言不匹配检测**：识别文本与源语言设置持续不一致（20s 窗口内 ≥3 段、80% 不匹配）时跳过翻译并广播提示——防止把英文当中文翻出垃圾。
5. **int8 量化纪律**：只量化 encoder/joiner，**decoder 必须保持 fp32**（解码器量化伤准确率不成比例；Nemotron 官方归档除外）。与今日回响 max 档调研结论一致。
6. **模型分发**：内置 58MB 轻量 zipformer（零配置离线可用）+ 可选下载 X-ASR 162MB / 高精度 190MB / Nemotron 651MB / Qwen3 972MB；下载后运行时裁剪（fp32 权重、chunk-size 变体、test_wavs 全剪掉）；`model-catalog.json` 必填 sha256/sizeBytes；模型目录可改、查找先自定义后默认。
7. **冷启动 ~1.3s**：预算 200ms 未达标，计划 setup 预建引擎（未实施）。
8. **失败可见**（§11.1）：静默失败是主要故障形态，初始化/注册/路径解析失败必须写日志；用户可感知的失败必须同时上界面给下一步动作。

## 三、与今日回响的定位对比

**不是竞品，是相邻产品**。交集只有「本机 ASR + 托盘常驻 + 悬浮窗 + 模型管理」这层底座；终点完全不同：

| 维度 | AudioScript | 今日回响 |
|---|---|---|
| 终点 | 正在播放的内容**实时看懂** | 一天结束后**回看当天正事 + 日后检索** |
| 录音触发 | 用户手动开始/停止会话 | VAD 自动触发、全天无感、预录兜底 |
| 音源 | 系统声音回环（主）/ 指定应用（1-4 个）/ 麦克风 / 混合 | 仅麦克风 |
| 语言 | 29+ 语言识别、中英互译为主 | 中文为主，无翻译 |
| 处理链 | 实时流式 ASR + 实时 NMT（只翻 final） | 录后降噪 → 归一化 → 整段转写 → 说话人分离 → 三分类 |
| 大模型 | **无云端依赖**（纯本地 NMT） | 判定自动发文字 + 总结点击才发（用户自配 LLM） |
| 留存 | **无持久化**（内存 + 手动导出 Markdown；SQLite 落库属 V0.2，当前代码未见） | SQLite FTS5 全文检索 + 保留策略 + 总结永久 |
| 隐私 | 全本机离线，但**默认开** Aptabase/Sentry（可关） | 零遥测，隐私是红线（音频只在本机/自部署服务） |
| 平台 | macOS / Windows / Linux 桌面 | macOS + Android |
| 开源 | 已开源（MIT）+ 官网 | 计划开源（Apache-2.0），未开源 |

**结构差异要点**：
- AudioScript 是「会话式」：一次会话从头到尾连续转写，段落状态机在内存，导出才落盘；今日回响是「片段式」：VAD 触发分段、每段独立落库，天然适合跨天检索与保留策略。这是两种数据模型，不是谁更优。
- AudioScript 把「实时性」做到极致（partial 100ms 级刷新、只翻 final 控延迟、同传预设 8s 最长句）；今日回响把「事后性」做到极致（点击才总结、三分类、可检索）。
- 遥测立场相反：AudioScript 默认开匿名统计 + 崩溃上报（README 明示）；今日回响零遥测。**此点不建议学。**

## 四、可借鉴给今日回响的点（按价值排序）

1. **系统声音 / 指定应用采集**（价值：中-高，成本：大）。今日回响只采麦克风，录不到线上会议里对方的声音、播客、播放器内容。AudioScript 的 flexaudio 方案（macOS Core Audio Process Tap、Windows WASAPI loopback、Linux PipeWire）是现成的路线图；macOS 需要额外 `NSAudioCaptureUsageDescription` 权限 + 屏幕录制类 TCC。**注意**：这与今日回响「人离麦克风 1–3 米线下会议」的主场景不冲突，是补场景（线上会议）。可选模型：新增「系统声音」音源或并入现有录音链路。进 BACKLOG 候选。
2. **「采集成功但永远静音」主动自测**（价值：中，成本：小-中）。今日回响有 15s 无帧看门狗（收尾重建），但那是断流检测；AudioScript 的 probe（试采 5.5s 读 terminal_error、0 帧自动重测一次）针对的是「打开成功、回调正常、但数字静音」的假正常，与今日回响 TCC 被拒路径（E2 未实测）正对。可借鉴到今日回响监听启动的麦克风自测。
3. **分场景静音提示文案**（价值：中，成本：小）。按「有没有出过字 × 音源」给不同诊断文案，比今日回响单一「电平接近零」提示更有用（今日回响已有状态可见，但文案粒度可参考）。
4. **decoder 保持 fp32 的量化纪律**（价值：中，成本：无）。今日回响 max 档已实际遵循（Qwen3-1.7B 官方 int8），可把这条写进 CONTRIBUTING 作为选型硬规则。
5. **模型目录可改 + 查找顺序**（价值：低-中，成本：小）。AudioScript 支持自定义模型目录、查找先自定义后默认。今日回响模型目录目前固定；换大容量盘时有用。
6. **语言不匹配检测**（价值：低，成本：小）。今日回响无翻译，但「识别语言与预期不符」对三分类判定也有意义（英文会议被当中文判定）；不过今日回响判定是云端 LLM 有自适应，非必须。

**不借鉴**：遥测（隐私红线冲突）；NLLB-200 的 CC-BY-NC 许可模型（非商业限制与 Apache-2.0 开源目标冲突）；「关闭窗口语义」的差异（AudioScript 托盘是唯一退出路径，今日回响已有自己的托盘菜单口径）。

## 五、AudioScript 未覆盖、今日回响独有的能力（反向确认差异）

说话人分离与声纹复校验、三分类任务判定、点击才总结（SSE 流式 + map-reduce）、周总结、FTS5 全文检索、保留策略、最近删除/待确认流转、重新转写、连续记录天数、多源模型下载（GitHub Release/hf-mirror/ModelScope）、磁盘空间保护、音源断流自愈看门狗——这些都是今日回响已落地而 AudioScript 没有的。**结论：今日回响的「记忆与总结」终点没有现成替代品；AudioScript 的「实时字幕」终点与今日回响不重叠。**

## 六、附：AudioScript 工程纪律值得抄的两条

1. SPEC.md 用 RFC 2119（MUST/MUST NOT）写硬规则，章节号被代码与测试引用（`default_profile_is_interpretation` 等测试直接钉规范）——文档不是描述而是约束。今日回响三文档（PRODUCT/DESIGN/CONTRIBUTING）是「描述已落地事实」口径，各有取舍，不照搬。
2. 测试直接钉「看起来像成功」的坑（端点阈值默认 0.0 → 出字但永不切分），并要求验收断言行为而不只是「出字了」——与今日回响「可观察的验收标准」原则一致，可提醒验收用例设计。
