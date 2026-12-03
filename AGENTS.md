# AGENTS.md — 今日回响 · 项目习惯引导

> 面向在本仓库干活的 AI agent：这里写项目的全貌和做事的习惯，不是逐步操作手册。具体怎么做由你判断，只要不出下面这条轨道。细节以三份文档为准：`docs/PRODUCT.md`（产品事实）、`docs/DESIGN.md`（视觉规范）、`docs/CONTRIBUTING.md`（开发约定）。

## 项目是什么

「今日回响」——全天自动录音、全程本机处理、按任务意义归置、点击才总结的声音日记。四条链路：录音（降噪→VAD→预录→实时转写）→ 处理（说话人分离→三分类判定）→ 总结（用户点击才发生）→ 留存（FTS5 检索、到期清理）。唯一用户是作者本人（非技术型中文用户）。隐私是红线：音频与转写全部本机完成，只有文字在用户点击总结时发给用户自己配置的大模型接口；检查更新只向 GitHub 发版本号与平台。

## 仓库地图

pub workspace，单 `pubspec.lock`：`apps/today_echo`（Android + macOS App：界面、后台录音服务、依赖装配）+ `packages/` 八包——core（领域模型与模块契约）、audio（采集/WAV）、speech（sherpa-onnx：VAD/降噪/转写/分离）、data（drift+SQLite，FTS5；LLM 供应商域配置存数据根 `config/llm.json`）、summary（双协议大模型总结+飞书）、update（GitHub 版本检查与安装包下载）、platform（macOS 原生）、acceptance（端到端验收）。模块之间只经 echo_core 契约通信。职责分表见 CONTRIBUTING.md。

## 做事习惯

- **开发不落在 main 上**：新功能与修复在 git worktree 里开分支干（`git worktree add .worktrees/wt_<主题> -b feat|fix|restyle/<主题>`，`.worktrees/` 已 ignore），main 只收验收过的合并。能并行的任务各开一个 worktree、文件域不重叠。纯文档、单行级小修例外。worktree 放项目内是为了 IDEA MCP 能直接索引到（符号与主检出同名会双份，IDEA 级重构注意指对文件）。**合并进 main 后随手清理**：`git worktree remove` 删工作树目录、`git branch -d` 删已并分支，不留残骸。
- **提交小步、中文说清意图**：一个提交说清做了什么与为什么，提交历史是写给验收者看的。
- **交前自验**：`dart analyze` 零告警、`dart format .` 无 diff、受影响的包跑测试。运行器按包分：纯 Dart 包（echo_core、echo_summary）`dart test`；其余（echo_data/echo_audio/echo_speech/echo_platform/echo_acceptance/apps）必须 `flutter test`。
- **测试跟着行为走**：公开类有测试；音频逻辑用 WAV 文件或合成采样做确定性验证。
- **文档跟代码走**：`docs/` 三文档描述已落地的事实，代码变了要追平；UI 信息不进 PRODUCT，产品行为不进 DESIGN。
- **能用子 agent 就分担**：`.zcode/agents/` 四个——worktree-dev（通用开发）、echo-qa（只验不改）、ui-polish（视觉对齐）、docs-sync（文档回写）。主 agent 管分工与验收。

## 基调与红线

- 视觉基调「Prism 液态玻璃」（prism_ui，git 锁 ref `6c47901`，2026-11-23 拍板；主题主色 2026-11-24 由琥珀换蓝）：蓝做 ColorScheme seed（`ColorStyle.tinted` 压饱和度）、暖纸/夜墨底（`#F1EEE8` / `#0D1015`）、**玻璃只给浮起来的东西**（浮动 dock、弹窗、菜单、Banner、浮动 sheet、HUD 子窗——透明窗采不到壁纸，只有玻璃 tint 质感无真模糊），固定表面不玻璃（页面/卡片/列表/桌面侧栏）；颜色是状态不是装饰（蓝 = 录制与主动、青瓷 = 监听/确认、青灰 = 处理中、dangerInk = 危险），琥珀已全退役、无绿色系（青瓷是唯一豁免）、无多色渐变，色值只从 `EchoColors` token 取（页面不出现裸 `Color(0x…)`，自绘件深/亮档与说话人五色例外集中在定义处）。**青瓷/青灰/dangerInk 走页面显式色通道**（TonalChip 显式传色、危险按钮 style 传 dangerInk），不取 ColorSchemeExtension（success/warning/destructive 是库固定绿/橙/iOS 红）——界面不许出现库默认绿/橙。交互行为基准是 `docs/今日回响 产品设计原型/`（其视觉语言已作废，只取行为），组件行为以 `.agents/skills/prism-ui/references/` 为准，冲突以 DESIGN.md §8.2 裁决记录为准。细节见 `docs/DESIGN.md`（Prism 液态玻璃规范，迁移轮 UI.md 的落地版）。
- **Material 已清零，不引回**：apps/today_echo 无 `material.dart` import、无 Material 本地化委托、无 go_router；与 Material 同名的控件（Switch/TextField/Slider/Chip…）一律 `prism.` 前缀。gpt_markdown 是唯一例外（内部有 Material 控件），必须经 `GptMarkdownTheme` 显式配色接线（见 DESIGN.md §4.9），否则落紫色回落主题。
- l10n 只改 `.arb` 源文件（中英两份）；`app_localizations*.dart` 是生成物，不手改（改完跑 `flutter gen-l10n` 重建）。
- LLM 层是双协议（Anthropic Messages 兼容 + OpenAI 兼容 `/v1/chat/completions`）：baseUrl 记得带 `/v1`（`endpoint.dart` 的 buildEndpoint 会补）；maxTokens 给足（≥128000），thinking 块吃满预算会得到空 content。三类密钥（LLM key、远程 ASR key、飞书 App Secret）明文存数据根 `config/llm.json`，不再存 SQLite SecretStore。
- 模型文件、录音文件、生成目录不进库。

## 踩过的坑

- FittedBox 子级必须自然宽（定宽子级被恒定缩小）；行式条目左右分置用 `ListRow` 的 `title`/`trailing` 插槽（旧 `SplitRow` 已随 Prism 迁移退役，5 文件 24 处消费点全换），**不要用 Wrap + spaceBetween**——Wrap 的 spaceBetween 要求子级自然宽，子级一撑满宽就每次必折行（设置行、下载清单都踩过）。
- 自组下拉锚点值文本用普通 `Text` + `Flexible`，**不用 `PopupValueText`**——其内部 AnimatedSize 在窗口尺寸变化 / 减少动效零时长下触发库内 RenderAnimatedSize 断言（debug 崩；设置页文字大小/飞书锚点都已分叉）。
- prism_ui 按钮 disabled 翻转是框架级断言脆弱点：`onPressed` null↔非 null 跨帧变化 + 特定重建时序会触发 Flutter `assert(!_dirty)`（debug 崩）。生产树 PrismApp 壳实测不触发，但页面测试一律走 `pumpPage`（PrismApp 壳）规避；「生成中禁用」等按钮落地时走查 Android debug 真机验证一次。
- **`flutter test` 必须在包目录内运行**：workspace 根跑会构建空资产束，prism_ui 的 shader 资产（`ink_sparkle.frag`）缺失会让按钮按压系用例误红（实测 today_page_test 从根跑红、从 `apps/today_echo` 跑全绿）。纯 Dart 包（echo_core、echo_summary）仍是 `dart test`。
- Material 组件（含 gpt_markdown 内部）需要 Material ThemeData 祖先，没有就断言崩溃或静默失效；本仓库已 Material 清零，唯一例外是 gpt_markdown——总结页 `_markdownHost` 用 `GptMarkdownTheme` 显式包一层（DESIGN.md §4.9）。
- 桌面 840px 断点起双栏（`AppViewScope` / `prism.ViewScope`）；textScaler 2.0、窄宽度不溢出是验收口径（应用级「文字大小」× 系统 2.0 最坏组合也要验）。
- window_manager 开不了第二个窗口（HUD 现走 desktop_multi_window 独立子窗，见 CONTRIBUTING「多窗口备注」）；setAsFrameless 不可逆。
- desktop_multi_window 子窗：create 返回 ≠ 子 engine 就绪（早期 channel 推送抛 CHANNEL_UNREGISTERED/NO_HANDLER，推送要尽力而为 + 就绪握手补快照）；反复 create/destroy 有句柄泄漏（上游 #484），HUD 用「一次创建 + show/hide 复用」。透明窗口必须清 `FlutterViewController.backgroundColor`（Flutter 3.7.0 起默认黑，只清窗口层会被烤成不透明黑）；别开 `isMovableByWindowBackground`——AppKit 原生拖动会在 pan 达 touch slop 前吞事件，松手 tap 误触「恢复主窗」，拖动走手势 → startDrag 通道 → performDrag。HUD 透明窗采不到壁纸，玻璃只有 tint 质感无真模糊（`LiquidGlassStyle.regular` pane；DESIGN.md §5.2），且玻璃 pane 是 RenderProxyBox——`GestureDetector` 需 `HitTestBehavior.opaque` 才能整窗起手拖动。
- AnimationController 会随状态反复建/拆的 State 必须用 TickerProviderStateMixin：Single 版一生只发一个 ticker（旧控制器 dispose 后也不重置），第二次建即抛 multiple tickers（HUD 呼吸点）。
- **日志已全量迁 Talker（2026-12）**：唯一入口 `EchoLog`（`packages/echo_logging`，echo_core re-export），内部 Talker 历史 + observer 写 `<数据根>/logs/app.log`（8MB 轮转）与控制台；Android 服务 isolate 写 `app.service.log` 并转发主 isolate；HUD 只转发。**每个 engine/isolate 的静态 sink 独立，必须显式 configure**；`Isolate.run` 一律用 `runLoggedIsolate`，`Isolate.spawn` 传 `IsolateLogChannel.sendPort`，否则 isolate 内日志静默。macOS `os.Logger`/unified logging/`NSLog`、Android `android.util.Log`、原生 `NativeLog` 文件写入全部退役，原生只经 `NativeLogBridge.write(level, tag, message)` 转发。等级设置存 `config/logging.json`，Flutter/原生/服务 isolate 统一跟随。

---
轨道就这一条：本机跑、Prism 液态玻璃、文字不出设备、main 只收验收过的合并。轨道之内，细节你定。
