# product-loop 进度
当前阶段：6 收尾交付（第 1 轮核对中）
终点：today_echo 界面全量迁移到 Prism UI（chen08209/prism_ui）并采用其液态玻璃风格——普通用户打开 App，看到的不再是 Material 体系界面，而是 Prism 组件构成的液态玻璃风格界面，且从今天页到总结、搜索、设置的每条路径都和迁移前一样能走通。
目标用户：作者本人（非技术型中文用户）；平台：macOS / Android（Flutter）
范围：完整流程

## 已过闸门
- [x] 0 盘点与定终点（2026-11-23）
- [x] 1 调研（2026-11-23）
- [x] 2 产品定义（2026-11-23）
- [x] 3 设计与原型（2026-11-23）
- [x] 4 实现（2026-11-24：环 2-14 全部完成；环 13 清零三项 grep 归零实测、483 测试全绿、analyle 仅 gen-l10n 模板 2 条 info；环 14 文档追平）
- [ ] 5 走查通过（第 1 轮：主线界面路径全部通过、无 P0/P1；开始监听→HUD 路径 CUA 盲区待用户手点验证，未通过闸门）
- [ ] 6 交付

## 当前步骤
- 环 3-14 全部代码已提交（4 块：63dfd04 换根 / 5b136f0 主窗五页+弹窗 / bd98021 子页+HUD / dbe9c87 清零+文档）；提交后工作区干净、483 测试全绿、analyze 仅生成物模板 2 条 info
- 阶段 6 第 1 轮一致性核对完成（CONSISTENCY.md：14 环全部有代码证据、拍板与语义色纪律落地）
- **主题换蓝完成（2026-11-24 拍板：标准蓝 0xFF3B82F6，琥珀全退役）**：四轮审查闭环——亮色 Ink 档 5.8:1、录制实心底 recordingDeep 4.98:1、暗色新档 recordingInkDark 0xFF60A5FA 对 card 5.96:1/block 5.03:1、ButtonTheme 明暗两套（text/filled 槽）、应用图标蓝色全套重生成（脚本 tool/gen_icons.py 入库）、文档追平；490 测试全绿
- **用户报障两轮修复完成（2026-11-24）**：
  - ① 设置「远程转写」行文字竖排压塌——根因 SegmentedControl intrinsic 为 0（Stack+Row 全 Expanded），ListRow 误判小控件宽松布局撑满行宽；修复两处 trailing 补 SizedBox 包裹 + 4 回归测试；494 绿
  - ② 品牌名/页头日期黄色双下划线——根因 PrismApp 的 WidgetsApp.textStyle 是诊断 fallback（红字黄双下划线，提示文本应放进 surface），手写 TextStyle 未设 decoration 即继承；修复 app.dart/hud_sub_app builder 包 DefaultTextStyle(theme body) 覆盖 + 反证测试；494 绿
- 换蓝 + 两处修复 + 图标 + 轮目录文档待用户确认提交
- 等用户手点验证「开始监听 → HUD 浮出」路径（CUA 盲区）

## 用户已做的决定
- 2026-11-23：迁移范围 = 全量迁移；视觉基调 = Prism 液态玻璃；Flutter 升 3.50.x；prism_ui 以 git 引入（ref 6c47901）、组件用法参照 FlClash
- 2026-11-23（拍板 4 项）：Android 底栏 = 浮动 NavigationDock；玻璃默认档 = 双端都标准；旧主题 = 全删不留月色；textScale = 接设置页「文字大小」行
- 2026-11-23（语义色定夺）：青瓷/青灰/dangerInk 全部走页面显式色通道（UI.md §2.2a）；Banner 成功/处理中用 info 中性级；危险按钮不用 destructive 用 style 传色；界面不许出现库默认绿/橙
- 2026-11-24：环 2 提交确认（80f5d69）
- 2026-11-24：环 3-14 按 4 块提交确认（63dfd04/5b136f0/bd98021/dbe9c87）
- 2026-11-24：主题主色换蓝——标准蓝 0xFF3B82F6；琥珀全部退役（录制点/波形/计时也换蓝，界面四色=蓝/青瓷/青灰/dangerInk）

## 待用户决定
- 换蓝改动 + 蓝色图标 + 轮目录文档的提交确认
- 开始监听 → HUD 路径手点验证结果（CUA 盲区，App 已重启待验证）

## 用户指令
- 2026-11-23：参照 https://github.com/chen08209/FlClash 来使用，prism_ui 使用git（已处理）

## 下一步
- 阶段 6 第 1 轮：loop-product 一致性核对（PRODUCT 主线/验收 vs 代码）
- 用户手点验证 HUD 后：阶段 5 闸门关闭 → 阶段 6 复走受影响路径 → 交付
- 用户确认后提交环 3-14（建议按环拆多个小提交）
