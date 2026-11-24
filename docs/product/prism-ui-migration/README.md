# prism-ui-migration — 将 UI 改为 Prism UI

- 提出时间：2026-11-23
- 想法原话：「将 UI 改为 prism_ui」
- 终点（阶段 0 确认）：today_echo 的界面从 Material 体系整体迁移到 Prism UI（chen08209/prism_ui）设计系统，采用其液态玻璃风格；从今天页到总结、搜索、设置的每条路径迁移后原样走通。后续追加拍板：主题主色换蓝（标准蓝 0xFF3B82F6，琥珀全退役）。
- 状态：**已合并 main（2026-11-24，592df58）**

## 结果（2026-11-24）

**做到哪一步**：阶段 0-4 完成 + 阶段 6 两轮收尾；阶段 5 真机走查第 1 轮主线界面路径全部通过（冷启动/5 Tab/设置/搜索/总结入口/弹窗），第 2 轮（用户手点反馈修复后）复走通过——侧栏 4 项 + 左下角设置、HUD 玻璃小窗 + 置顶切换（CGWindow layer 3→0→3 实测）。分支 `feat/prism-ui-migration` 7 个提交经 `--no-ff` 合并入 main（592df58），合并后 496 测试全绿、analyze 零告警（仅 gen-l10n 生成物 2 条既有 info）。第 2 轮改动在 `feat/hud-polish`（待用户确认提交）。

**主线交付**：
1. **换根**：MaterialApp.router → PrismApp（三委托+textScale 钳制+liquidGlass 三档+AppViewScope 840 断点）；go_router 一次性退役（9 文件改 Prism 原生导航）；壳层 NavigationSidebar（桌面）/NavigationDock（浮动玻璃 dock，拍板 1）
2. **五页全迁移**：今天/归置/总结/搜索/设置 + 片段详情/模型页 + HUD 子窗（独立 PrismApp、暗色；第 2 轮起用 Prism 玻璃 pane）
3. **弹窗体系**：showDialog×11 → showFloatingDialog+AlertDialog，SnackBar×3 → BannerHost（成功/处理中 info 中性级），加载指示/工具提示全换
4. **Material 清零（里程碑二）**：material import 0、MaterialLocalizations 0、go_router 0；Material 桥/EchoTheme/EchoPalette/SplitRow 全删
5. **主题换蓝（2026-11-24 拍板）**：标准蓝 0xFF3B82F6，琥珀全退役；四轮审查闭环（亮色 Ink 档 5.8:1、实心底 deep 4.98:1、暗色 recordingInkDark 0xFF60A5FA 双表面 5.96/5.03:1、ButtonTheme 明暗两套）；应用图标蓝色全套重生成（12 张，脚本 tool/gen_icons.py 入库可复现）
6. **真机报障四修**（用户手跑发现）：设置行 SegmentedControl 压塌（intrinsic 缺陷 → SizedBox 包裹）、品牌名/日期黄双下划线（Prism 诊断 fallback → DefaultTextStyle 覆盖）、品牌区启动溢出 10px（宽度自适应）、侧栏图标裁切（收缩宽 48→70 与库同口径）
7. **文档追平**：DESIGN.md 重写为 Prism 液态玻璃规范（旧灯下誊写全删）、PRODUCT/AGENTS/CONTRIBUTING/UI.md/TECH 同步

**关键决策**：prism_ui git 锁 ref 6c47901（不跟 main）；语义色青瓷/青灰/dangerInk 走页面显式色通道（库固定 success/warning/destructive 绿/橙/iOS 红禁用）；玻璃双端默认 standard；旧主题全删。

**第 2 轮（2026-11-24，用户手点反馈）**：① 样张页整体下线（`ui/showcase/` + 测试 + 规格删除，调试入口移除）；② 桌面侧栏设置入口挪左下角（导航收 4 项，Android dock 不变）；③④ HUD 换 Prism 玻璃 pane（去自绘暗色描边；透明窗无真模糊，壁纸经 tint 透出）；⑤ 新增右上角置顶开关（默认置顶，点击切 NSWindow.level floating↔normal，经 `today_echo/hud_window` 通道）。真机复走与审查证据见 WALKTHROUGH 第 2 轮；改动在 `feat/hud-polish` 待提交。

**产物索引**：PRODUCT.md（14 环主线+验收+异常表）、UI.md（液态玻璃规范）、TECH.md（技术方案）、RESEARCH.md（调研）、CONSISTENCY.md（一致性核对）、WALKTHROUGH.md（走查记录，两轮）、BACKLOG.md（P2/P3 待办）。验收样张规格已随样张下线删除。

**遗留（BACKLOG 在案）**：Android 真机玻璃稳定性（M2 必验项）、启动恢复监听时 HUD 不自动浮出（keeper 基线竞态，第 2 轮走查复现）、P2/P3 若干（textScale 档位外值回落、飞书下拉补测试、linkHoverColor 等）。
