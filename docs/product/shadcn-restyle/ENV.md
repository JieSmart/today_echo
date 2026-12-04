# 本机能力盘点

- 时间：2026-12-03 18:14；系统：Darwin arm64；项目：/Users/jiesmart/CodeProjects/today_echo

## 浏览器（调研、原型走查都按这个顺序选：ZCode 内置 → ego-browser → 跳过）

| 顺序 | 能力 | 状态 | 谁能用 | 用法 |
|---|---|---|---|---|
| 1 | ZCode 内置浏览器（browser-use 插件） | 已启用 | **仅主智能体** | 主智能体看自己的工具列表里有没有 node_repl 的 js 工具（通常叫 mcp__node_repl__js），有才算可用。用法读 /Users/jiesmart/.zcode/cli/plugins/cache/zcode-plugins-official/browser-use/0.5.3/skills/control-browser/SKILL.md；只能打开 http(s) 地址，看本地原型要先起本地服务（如 `node <技能目录>/scripts/serve.mjs 8000 原型目录`） |
| 2 | ego-browser（ego lite，带用户登录态） | 可用 | 主智能体和子智能体 | 先跑 `ego-browser skill` 读手册，再用 `ego-browser nodejs`；scripts/walk-prototype.sh 默认优先用它截图 |
| 3 | 跳过浏览器 | - | 所有人 | 调研改用 GitHub API（curl）+ WebFetch；原型走查用本机 Chrome 无头截图，没有 Chrome 就只做文字层检查 |

## 其他调研来源

| 能力 | 状态 | 用法 |
|---|---|---|
| GitHub API（curl） | 可用 | `curl https://api.github.com/search/repositories?q=...`，README 用 raw.githubusercontent.com |
| WebFetch | 由会话决定 | 读已知网址；不要拿 DuckDuckGo 当搜索入口（常被人机验证拦截） |

## 原型与走查

| 能力 | 状态 | 用法 |
|---|---|---|
| 原型逐屏截图 scripts/walk-prototype.sh | 引擎：ego-browser、Chrome 无头 | 子智能体也能用；自动按 ego-browser → Chrome → 纯文字 的顺序选 |
| 技能 web-gui-tester | 可用 | 网页黑盒测试方法，配合内置浏览器，仅主智能体；/Users/jiesmart/.zcode/cli/plugins/cache/zcode-plugins-official/browser-use/0.5.3/skills/web-gui-tester/SKILL.md |
| 技能 control-browser | 可用 | ZCode 内置浏览器，仅主智能体；/Users/jiesmart/.zcode/cli/plugins/cache/zcode-plugins-official/browser-use/0.5.3/skills/control-browser/SKILL.md |
| 技能 computer-use | 可用 | 仅主智能体可用，不能派给子智能体；/Users/jiesmart/.zcode/cli/plugins/cache/zcode-plugins-official/computer-use/0.6.6/skills/computer-use/SKILL.md |
| 技能 android-dev | 可用 | Android 模拟器安装、点击、截图；/Users/jiesmart/.zcode/cli/plugins/cache/zcode-plugins-official/android-emulator/0.1.3/skills/android-dev/SKILL.md |
| 技能 ios-dev | 可用 | iOS 模拟器安装、点击、截图；/Users/jiesmart/.zcode/cli/plugins/cache/zcode-plugins-official/ios-simulator/0.1.0/skills/ios-dev/SKILL.md |
| 技能 visualize | 可用 | 在对话里内嵌展示 HTML（设计方向预览）；/Users/jiesmart/.zcode/cli/plugins/cache/zcode-plugins-official/visualize/0.1.2/skills/visualize/SKILL.md |

## 开发工具链

| 工具 | 状态 |
|---|---|
| node | 有 |
| npm | 有 |
| pnpm | 有 |
| flutter | 有 |
| dart | 有 |
| xcodebuild | 有 |
| xcrun | 有 |
| swift | 有 |
| go | 有 |
| cargo | 有 |
| java | 有 |
| docker | 有 |
| git | 有 |
| iOS 模拟器 | 有 |

## 看图能力

- 未发现视觉兜底；若当前模型不能看图，走查以导出的可见文字为主，截图交用户确认

## 项目已有约定

- AGENTS.md
- README.md
- docs/PRODUCT.md
- docs/DESIGN.md
- pubspec.yaml

## 相关技能读后结论（总指挥填写）

跟本次产品相关的技能，读完 SKILL.md 后每个写一行：它能做什么 / 这次用在哪个阶段 / 替代了哪种自己写的做法。

| 技能 | 能做什么 | 用在哪个阶段 | 替代了什么 |
|---|---|---|---|
| product-loop | 全流程指挥：建轮、阶段闸门、派子智能体、进度看板与甘特 | 全程 | 自建任务清单与口头进度 |
| shadcn | shadcn/ui 组件规则、组合规范与语义色原则（Web 版规则可映射到 Flutter 版） | 阶段 3-4 | 自拟组件组合规范 |
| better-layout | 分组/对齐/响应式/长文本/镜像布局检查清单 | 阶段 3、5 | 自拟布局检查项 |
| computer-use | 桌面 App 真实点击与截图，仅主智能体可用 | 阶段 5 | 无法自动化的 GUI 操作 |
| android-dev | Android 模拟器安装/点击/截图 | 阶段 5（如有模拟器） | 手工 Android 走查 |
| ego-browser | 浏览器真实点击与截图（调研、原型走查兜底） | 阶段 1/3 | 手工网页检查 |

## 全部技能（77 个）

- afk（插件 interfaces）
- ai-memory-durable-pages（插件 ai-memory）
- ai-memory-handoff（插件 ai-memory）
- ai-memory-learning-maintenance（插件 ai-memory）
- ai-memory-messaging（插件 ai-memory）
- ai-memory-retrieval（插件 ai-memory）
- ai-memory-routing-install（插件 ai-memory）
- android-dev（插件 android-emulator）
- better-accessibility（插件 interfaces）
- better-colors（插件 interfaces）
- better-interface（插件 interfaces）
- better-layout（插件 interfaces）
- better-motion（插件 interfaces）
- better-typography（插件 interfaces）
- better-ui（插件 interfaces）
- better-writing（插件 interfaces）
- break（插件 interfaces）
- build-design（插件 interfaces）
- codespace（插件 github）
- commit（插件 github）
- computer-use（插件 computer-use）
- control-browser（插件 browser-use）
- defuddle（插件 obsidian）
- design（插件 design）
- diagnosing-commands（插件 zcode-guide）
- diagnosing-hooks（插件 zcode-guide）
- diagnosing-mcp（插件 zcode-guide）
- diagnosing-plugins（插件 zcode-guide）
- diagnosing-skills（插件 zcode-guide）
- docx-viewer（插件 documents）
- docx（插件 documents）
- ego-browser（用户技能）
- excalidraw-diagram（插件 obsidian）
- excalidraw（插件 excalidraw）
- explain-interface（插件 interfaces）
- find-skills（用户技能）
- gist（插件 github）
- interface-review（插件 interfaces）
- ios-dev（插件 ios-simulator）
- issue（插件 github）
- json-canvas（插件 obsidian）
- knap（插件 obsidian）
- mermaid-visualizer（插件 obsidian）
- migrate-radix-to-base（项目技能）
- mnemos（插件 mnemos）
- obsidian-bases（插件 obsidian）
- obsidian-cli（插件 obsidian）
- obsidian-markdown（插件 obsidian）
- pdf-viewer（插件 pdf）
- pdf（插件 pdf）
- plugin-creator（插件 plugin-creator）
- pptx-viewer（插件 presentations）
- pptx（插件 presentations）
- product-loop（插件 product-loop）
- pr（插件 github）
- rea-video（用户技能）
- release（插件 github）
- repo（插件 github）
- restore-legacy-sessions（插件 restore-legacy-sessions）
- secret（插件 github）
- setup（插件 github）
- setup（插件 obsidian）
- shadcn（项目技能）
- site-deploy（插件 zcode-site）
- skill-creator（插件 skill-creator）
- state-machine（插件 interfaces）
- status（插件 ai-memory）
- upskill（插件 interfaces）
- variant（插件 interfaces）
- visualize（插件 visualize）
- web-gui-tester（插件 browser-use）
- workflow-run（插件 github）
- xlsx-viewer（插件 spreadsheets）
- xlsx（插件 spreadsheets）
- zcode-configuration-guide（插件 zcode-guide）
