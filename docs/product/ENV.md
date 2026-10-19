# 本机能力盘点

- 时间：2026-10-19 14:26；系统：Darwin arm64；项目：~/CodeProjects/today_echo
- 结论：**本机没有 Flutter / Dart 工具链，也没有 Xcode 与 CocoaPods**，无法执行 `pub get` / `analyze` / `test` / `build`。

## 浏览器（调研、原型走查都按这个顺序选：ZCode 内置 → ego-browser → 跳过）

| 顺序 | 能力 | 状态 | 谁能用 | 用法 |
|---|---|---|---|---|
| 1 | ZCode 内置浏览器（browser-use 插件） | 已安装（本会话有 `mcp__node_repl__js`） | **仅主智能体** | 读 `browser-use/0.5.1/skills/control-browser/SKILL.md`；只能打开 http(s)，本地原型先起 `python3 -m http.server` |
| 2 | ego-browser（ego lite，带用户登录态） | 可用 | 主智能体和子智能体 | 读 `~/.agents/skills/ego-browser/SKILL.md` 后用 `ego-browser nodejs` |
| 3 | 跳过浏览器 | - | 所有人 | 调研改用 GitHub API（curl）+ WebFetch；原型走查用 Chrome 无头或纯文字检查 |

## 原型与走查

| 能力 | 状态 | 用法 |
|---|---|---|
| `walk-prototype.sh` | 可用 | 引擎自动选 ego-browser → Chrome 无头 → 纯文字 |
| computer-use | 可用 | **仅主智能体**，用于操作 macOS 桌面 App |
| android-dev | 可用 | Android 模拟器安装、点击、截图 |
| visualize | 可用 | 在对话里内嵌 HTML |

## 开发工具链（实测）

| 工具 | 状态 |
|---|---|
| node / npm / pnpm / python3 / java / docker / git | 可用 |
| flutter / dart / fvm | **不可用**（`command not found`，全盘未找到 SDK） |
| Xcode / CocoaPods | **未安装**（`xcode-select -p` 指向 CommandLineTools） |
| `~/development/flutter_main`（CONTRIBUTING 记录的 main SDK） | **不存在** |
| `~/development/patches/nativeapi`（pubspec override） | **不存在** |

## 项目已有约定

- `AGENTS.md`：开发不落 main，功能与修复在 git worktree 开分支；交前 `dart analyze` 零告警、`dart format .` 无 diff、按包跑测试。
- `docs/PRODUCT.md`（产品事实）、`docs/DESIGN.md`（视觉规范）、`docs/CONTRIBUTING.md`（开发约定）。
- `docs/product/` 为本轮 product-loop 新建，原有三份文档不迁移，只做一致性核对。

## 相关技能读后结论

| 技能 | 能做什么 | 用在哪个阶段 | 替代了什么 |
|---|---|---|---|
| product-loop | 闭环体检、走查、实现、交付的完整流程 | 全程 | 无 |
| echo-qa（项目子 agent） | 跑 analyze 与按包测试，只验不改 | 阶段 5 验收 | 手写逐包命令（因工具链缺失未能执行） |
| computer-use | 真实操作 macOS 桌面 App、截图 | 阶段 5 走查真产品 | 无法自动验证桌面界面（本轮未用） |
| ego-browser | 带登录态的完整浏览器自动化 | 阶段 3/5 原型走查 | 自写截图脚本（本轮不需要） |

## 全部技能（22 个）

android-dev、computer-use、control-browser、diagnosing-commands、diagnosing-hooks、diagnosing-mcp、diagnosing-plugins、diagnosing-skills、docx、ego-browser、ios-dev、pdf、plugin-creator、pptx、product-loop、restore-legacy-sessions、skill-creator、visualize、web-gui-tester、xlsx、zcode-configuration-guide、dynamic-workflows。
