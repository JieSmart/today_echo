# AGENTS.md — 今日回响 · Agent 工作手册

> 本文件面向在本仓库干活的 AI agent（主 agent 与子 agent）。产品事实见 `docs/PRODUCT.md`，视觉规范见 `docs/DESIGN.md`，开发约定见 `docs/CONTRIBUTING.md`；本文件不重复其全部内容，只写 agent 必须遵守的流程铁律与已踩过的坑。与 CONTRIBUTING 冲突时，以本文件的 worktree 流程为准。

## 仓库结构（pub workspace）

Flutter monorepo，共享一个 `pubspec.lock`：`apps/today_echo`（Android + macOS App）+ `packages/` 下 7 个包（core / audio / speech / data / summary / platform / acceptance）。模块之间只通过 `echo_core` 的契约通信。职责分表见 `docs/CONTRIBUTING.md`。

## 铁律：一切开发都在 git worktree 进行

**新功能开发和问题修复一律在 git worktree 里做，不在主仓 main 上直接改。**主仓 main 只做两件事：验收合并、以及合并前把工作区 WIP commit 清干净。

标准流程（主 agent 视角）：

1. main 工作区有未提交改动时先 WIP commit，保证 main 干净；
2. `git worktree add ../today_echo_wt_<主题> -b feat/<主题>`（修复用 `fix/<主题>`，重构用 `restyle/<主题>`）；
3. 单任务派一个子 agent 进 worktree 干活；多个可并行任务各建一个 worktree，文件域互不重叠，互不进入对方的 worktree；
4. 子 agent 完成后回 worktree 分支 commit，**不自行合并回 main**；
5. 主 agent 统一验收：merge → 全量验证（见下）→ 必要时截图/像素验证；
6. 合并完成后 `git worktree remove` 并删除已合并分支，不留残目录（用 `git worktree list` 复查）。

需要改 `echo_core` 契约（`packages/echo_core/lib/src/contracts`）的任务：子 agent 可以改，但必须在汇报里单独说明改了什么、为什么，由主 agent 合并时统一把关。根 `pubspec.lock` 冲突以 `flutter pub get` 结果为准。

只有一个例外：纯文档改动、单行级 trivial 修正可直接在 main 上做。

## 验证门槛（合并回 main 前必须全过）

- `dart analyze` 零告警（仓库开了 strict-casts / strict-inference / strict-raw-types）；
- `dart format .` 无 diff（page_width 100）；
- 按包分测试运行器：**纯 Dart 包（echo_summary）用 `dart test`；依赖 Flutter 的包（apps/today_echo、echo_acceptance）必须 `flutter test`**——后者用 dart test 会报 `dart:ui is not available`；
- 每个公开类有测试；音频相关逻辑用 WAV 文件或合成采样做确定性测试；echo_acceptance 全量较慢，可后台跑。

## 已知陷阱（本项目踩过的坑，别再踩）

- **l10n**：只改 `.arb` 源文件（中英两份都要），`app_localizations*.dart` 是生成物，不手改。
- **LLM 层是 Claude 协议**（Anthropic Messages 兼容，`/v1/messages`）：baseUrl 必须带 `/v1`（缺了网关会返回 HTML 导致 ParseException）；maxTokens 给足（≥128000），否则 thinking 块吃满预算导致空 content。
- **FittedBox + 定宽子级会恒定缩小**（不随空间恢复）：FittedBox 子级必须自然宽；行式条目折行用 Wrap，不用 Row。
- **视觉硬约束**（详见 DESIGN.md）：无绿色（青瓷一族是唯一豁免）、无多色渐变、琥珀=录制与主动、青瓷=监听/确认/成功、靛紫只做交互态；不使用 Material 默认设计语言（纸感、描边块、发丝线）；色值只从主题 token（EchoColors/Aurora）取。
- **桌面 840px 断点**起双栏布局；大字号（textScaler 2.0）与窄宽度下不溢出是硬要求。
- **InkWell 需要 Material 祖先**，无 Material 处点击静默失效。
- **文档分工**：UI/视觉信息只进 DESIGN.md，产品层只进 PRODUCT.md，两者不混写；交互行为以 `docs/今日回响 产品设计原型/` 为最终基准。

## 常用子 agent（`.zcode/agents/`）

按任务派发，不必事事主 agent 亲自做：

- **worktree-dev** — 通用开发子 agent：在指定 worktree 里完成一个功能或修复，做到可合并状态；
- **echo-qa** — 验收子 agent：全量 analyze / format / 按包测试，出可判定的通过/失败清单，只验证不修码；
- **ui-polish** — UI 子 agent：按 DESIGN.md「灯下誊写」规范与原型做界面实现与视觉对齐；
- **docs-sync** — 文档子 agent：代码变更后回写 PRODUCT / DESIGN / CONTRIBUTING 三文档。

并行开发时优先「worktree-dev × N + echo-qa 收尾」的组合；视觉类任务直接用 ui-polish（同样在 worktree 里干）。
