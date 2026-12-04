# UI 视觉验收（loop-ui，第一轮）

- 方式：代码级 + macOS demo 真机截图（亮/暗、600/840/1120）
- 截图：`walkthrough/ui-acceptance/`（35 张）
- 结论：**需修复后复验**；无 P0，P1×2，P2×7，P3×10

## P1

1. 归置「最近删除」行整块水平居中、与标题不共左缘（`sort_page.dart:458` 外层 Column 默认 center）。
2. 首启通知授权后显示「麦克风已授权」（`onboarding_page.dart:504` `_PermRow` 固定 l10n）。

## P2

3. 设置→隐私「重看首启隐私说明」不关设置弹窗，引导在背后（`settings_dialog.dart:213-218`）。
4. 今天首载仍用 spinner，`EchoSkeleton` 零消费（`today_page.dart:113-117`）。
5. 今天时间线与 UI.md §4.5 的紧凑行不一致（**决定：保留可展开 ClipCard 流，行为不变；收尾回写 UI.md**）。
6. 归置列表缺 card+border+8 分组容器（`sort_page.dart:124-129/399-404`）。
7. 录音状态卡布局与 UI.md §4.5 不一致（点 10 vs 8、无左侧停止/提示）（`recording_status_card.dart:114-199`）。
8. 错误态直接显示原始 `$error`（today/search/settings/summary 多处）。
9. 行内控件命中 <44：设置步进器 32、归置播放 32、搜索清除 24、状态卡开关 40。

## P3（摘录）

页头日期 22/29 → 24/32；日期格式统一「M月d日 · EEE」；波形 gap 2→3 且起点；HUD 纱用 background 74%、点 7；引导步骤圆圈 20→30 + 限宽 720；「sha256 校验通过」技术词；总结显示原始路径；行内数字 mono；840 后仍停在设置 Tab。

## 已核对通过

无蓝/无青瓷/无青灰/无绿/无橙；唯一彩色 destructive 红；无裸 `Color(0x…)`；token 覆写（selection/input/mutedForeground/destructive）；840/4+设置/5 dock；字体三角色；状态矩阵形状可辨；主操作每屏一个；危险色边界；图标已去蓝；HUD 代码层（原生玻璃/透明根/270×270/固定 1.0）。

## Not verified

HUD 实机（demo 不初始化 HUD，生产入口会碰真实数据/录音）；textScale 2.0 截图；Android 真机；部分状态（生成中/失败、搜索含最近删除、模型下载中/失败、暂停横幅/历史日期、关于）未逐状态截图。
