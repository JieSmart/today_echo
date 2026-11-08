# 本机能力盘点

- 时间：2026-10-19 晚（第 3 轮走查会话）；系统：Darwin arm64；项目：~/IdeaProjects/today_echo（**主开发机**）
- 结论：**工具链齐全**。stable `Flutter` 3.47.7（version-fox 管理）、windowing 轨道 `~/development/flutter_main`、`Xcode.app`、CocoaPods、`dependency_overrides` 指向的 `~/development/patches/nativeapi` 均在；`pub get` / `analyze` / `test` / `build macos` 可直接执行（见 CONTRIBUTING.md「本机工具链」）。
- 本文件 14:26 版记录的是另一台无工具链机器（`~/CodeProjects/today_echo`，体检第 1 轮所用）；第 2 轮真机验证已换回本机，当时未追平，本次更正。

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
| computer-use | **可用（本轮关键能力）** | **仅主智能体**，操作 macOS 桌面 App；上轮走查因「无图像输入 + windowing 不暴露 AX」移交的 UI 视觉与真实点击走查，本轮由它承接（截图 + 坐标点击不依赖 AX） |
| android-dev | 可用 | 模拟器/真机安装、点击、截图；**本轮无设备连接（`adb devices` 为空）** |
| visualize | 可用 | 在对话里内嵌 HTML |

## 开发工具链（实测）

| 工具 | 状态 |
|---|---|
| flutter / dart（stable 3.47.7，version-fox） | 可用（PATH 默认） |
| `~/development/flutter_main`（windowing 轨道） | **不再需要**（2026-11-09 HUD 改 desktop_multi_window，仓库整体回 stable；`tool/use-flutter-main.sh` 已删除，CI runner 上的该 SDK 路径仅作 runner 既有工具沿用） |
| Xcode / CocoaPods / nativeapi 补丁 | 可用 |
| node / npm / python3 / git | 可用 |
| Android 设备 | **未连接**（Android 真机走查不可做） |

## 项目已有约定

- `AGENTS.md`：开发不落 main，功能与修复在 git worktree 开分支；交前 `dart analyze` 零告警、`dart format .` 无 diff、按包跑测试。
- `docs/PRODUCT.md`（产品事实）、`docs/DESIGN.md`（视觉规范）、`docs/CONTRIBUTING.md`（开发约定）。
- `docs/product/` 为 product-loop 产物目录；上一轮（体检+修复+真机验证+一致性核对）已交付，见 STATE.md。

## 相关技能读后结论

| 技能 | 能做什么 | 用在哪个阶段 | 替代了什么 |
|---|---|---|---|
| product-loop | 闭环体检、走查、实现、交付的完整流程 | 全程 | 无 |
| echo-qa（项目子 agent） | 跑 analyze 与按包测试，只验不改 | 修复后验收 | 手写逐包命令 |
| computer-use | 真实操作 macOS 桌面 App、截图、坐标点击 | 阶段 5 走查真产品（本轮第 3 轮主力） | 上轮「无图像输入」的 UI 走查缺口 |
| ego-browser | 带登录态的完整浏览器自动化 | 需要网页操作时 | 自写截图脚本（本轮不需要） |

## 本轮验证边界

- **能做**：macOS app 构建/运行/真实点击走查、UI 视觉验收（截图判图）、SMAppService 开机自启注册实测、麦克风 TCC 弹窗与拒绝路径实测、重启恢复监听实测。
- **不能做**：Android 真机（无设备）、LLM/飞书真实联调（无凭据）、实时降噪（待用户拍板，BACKLOG）。
