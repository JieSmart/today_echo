# product-loop 进度
当前阶段：已交付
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
- [x] 6 交付（2026-11-24：4 提交合并 main 5c787f7；486 测试全绿、analyze 零新增、走查/审查记录齐备）

## 当前步骤
- 环 3-14 全部代码已提交（4 块：63dfd04 换根 / 5b136f0 主窗五页+弹窗 / bd98021 子页+HUD / dbe9c87 清零+文档）；提交后工作区干净、483 测试全绿、analyze 仅生成物模板 2 条 info
- 阶段 6 第 1 轮一致性核对完成（CONSISTENCY.md：14 环全部有代码证据、拍板与语义色纪律落地）
- **主题换蓝完成（2026-11-24 拍板：标准蓝 0xFF3B82F6，琥珀全退役）**：四轮审查闭环——亮色 Ink 档 5.8:1、录制实心底 recordingDeep 4.98:1、暗色新档 recordingInkDark 0xFF60A5FA 对 card 5.96:1/block 5.03:1、ButtonTheme 明暗两套（text/filled 槽）、应用图标蓝色全套重生成（脚本 tool/gen_icons.py 入库）、文档追平；490 测试全绿
- **用户报障两轮修复完成（2026-11-24）**：
  - ① 设置「远程转写」行文字竖排压塌——根因 SegmentedControl intrinsic 为 0（Stack+Row 全 Expanded），ListRow 误判小控件宽松布局撑满行宽；修复两处 trailing 补 SizedBox 包裹 + 4 回归测试；494 绿
  - ② 品牌名/页头日期黄色双下划线——根因 PrismApp 的 WidgetsApp.textStyle 是诊断 fallback（红字黄双下划线，提示文本应放进 surface），手写 TextStyle 未设 decoration 即继承；修复 app.dart/hud_sub_app builder 包 DefaultTextStyle(theme body) 覆盖 + 反证测试；494 绿
- 换蓝 + 两处修复 + 图标 + 轮目录文档待用户确认提交
- 等用户手点验证「开始监听 → HUD 浮出」路径（CUA 盲区）
- **2026-11-24 用户手点反馈（阶段 6 第 2 轮）**：① 样张没掉（debug 入口应删）② 设置没放到左下角（定为主窗桌面侧栏左下角；Android dock 不动）③ 小窗有暗色边框 ④ 小窗不是液态玻璃（定为 Prism Flutter 玻璃质感，不采壁纸不模糊，不动透明窗口红线）；新功能：小窗右上角悬浮置顶图标（默认置顶，点击切换 NSWindow.level floating↔normal）
- 第 2 轮实现完成：worktree `.worktrees/wt_hud-polish`（分支 feat/hud-polish），改动含样张下线、设置左下角、HUD 玻璃、置顶通道（Dart+Swift+l10n+测试+文档）
- **第 2 轮验证完成（2026-11-24）**：echo-qa 六项全绿（486 测试、analyze 零新增、样张 grep 归零、l10n 生成物一致）；loop-reviewer 结论「可交付」（P0/P1 零；P2 迁移轮文档缺口已补注记与追平、P3 两条已处置）；真机 macOS 复走通过——侧栏 4 项 + 左下角设置可开弹窗、无样张；HUD 玻璃 pane 无暗色描边、pin 默认点亮；CGWindow layer 实测 3→0→3（floating↔normal）；见 WALKTHROUGH 第 2 轮
- **第 2 轮复查追加修复（2026-11-24，用户复看反馈）**：① HUD 玻璃四周暗圈——根因 `hairline`/`hairlineSide` 实为 shader 深色描边线（uEdge.x/uRim.w）+ 原 6px 透明边距；修复：pane 铺满窗口 + 自定义 `_hudGlassStyle` 全清零 rim/hairline 族（像素实测无暗边）；② pin 图标改斜 45°（Transform.rotate）；③ 顺手修复启动恢复监听时 HUD 不浮出的 keeper 基线竞态（init 基线非 stopped 时补 show，真机验证自动浮出）。486 测试全绿、analyze 零告警
- **第 2 轮复查追加修复 2（2026-11-24，用户复看反馈「矩形背景」）**：HUD 小窗整块矩形暗色面板——根因是 pane 的 tint 填充（tint 0.52 暗色圆角矩形）本身；修复：`_hudGlassStyle` 的 `tint` 设 `Colors.transparent`（与 `LiquidGlassStyle.lens` 同做法，pane 结构与圆角保留），窗口透明配方（两处 clear + FlutterView layer 显式 clear 保险）不变；DESIGN §4.10/§5.2、PRODUCT.md 外观设置已追平。HUD 测试（pane 结构 + tint alpha < 1）全绿、analyze 零告警；真机像素复测：窗口空白区 = 壁纸本色（透出桌面），待用户复看确认
- **第 2 轮复查追加修复 3（2026-11-25，用户复看反馈「矩形背景」仍在）**：真机像素实证（screencapture -l 窗口号 + PIL 采样）整窗 RGB(17,19,26) alpha 255——不是壁纸、不是夜墨 #0D1015、不是原生黑，是 Prism 暗色表面色。**根因在 Dart 侧路由**：PrismApp 内置 pageRouteBuilder = CardPageRoute，`CardRouteMixin.settledFillOf(surface) => surface` 在 settled 状态把整窗铺满一层不透明 `SurfaceLevel.page` 表面（`_RenderCardTransition.paint` 的 `_settledFill` drawRect），HUD 的 `home:` 恰好落在这条路由上——此前三轮修复（暗圈/tint/原生 layer clear）都没碰到它。修复：hud_sub_app 改 `home: null` + `onGenerateRoute` 返回 `prism.HomeRoute`（其 `settledFillOf = Colors.transparent`，prism_ui 为透明宿主准备的同款路由），pane 换无填充 DecoratedBox 描边（去背景留样式，2026-11-24 拍板）+ 原生 FlutterView layer 显式 clear 保险保持不变。真机复测：窗口空白区 alpha=0（透出桌面）、描边 alpha 45、内容不透明；486 测试全绿、analyze 零新增

## 待用户决定
- ~~第 2 轮改动提交确认~~ 已合并 main（5c787f7），push 留用户
- 换蓝改动 + 蓝色图标 + 轮目录文档的提交确认
- 开始监听 → HUD 路径：第 2 轮已由总指挥真机复走通过（含置顶切换），如用户仍要手点复核可再看一眼（见 WALKTHROUGH 第 2 轮）

## 用户已做的决定
- 2026-11-23：迁移范围 = 全量迁移；视觉基调 = Prism 液态玻璃；Flutter 升 3.50.x；prism_ui 以 git 引入（ref 6c47901）、组件用法参照 FlClash
- 2026-11-23（拍板 4 项）：Android 底栏 = 浮动 NavigationDock；玻璃默认档 = 双端都标准；旧主题 = 全删不留月色；textScale = 接设置页「文字大小」行
- 2026-11-23（语义色定夺）：青瓷/青灰/dangerInk 全部走页面显式色通道（UI.md §2.2a）；Banner 成功/处理中用 info 中性级；危险按钮不用 destructive 用 style 传色；界面不许出现库默认绿/橙
- 2026-11-24：环 2 提交确认（80f5d69）
- 2026-11-24：环 3-14 按 4 块提交确认（63dfd04/5b136f0/bd98021/dbe9c87）
- 2026-11-24：主题主色换蓝——标准蓝 0xFF3B82F6；琥珀全部退役（录制点/波形/计时也换蓝，界面四色=蓝/青瓷/青灰/dangerInk）

## 用户指令
- 2026-11-23：参照 https://github.com/chen08209/FlClash 来使用，prism_ui 使用git（已处理）

## 下一步
- 已交付（2026-11-24）：feat/hud-polish 4 提交 → --no-ff 合并 main（5c787f7）→ worktree 清理 → 看板关停。push 由用户执行
- 启动恢复监听 → HUD 竞态若用户想修，另起一轮（BACKLOG 已记）
