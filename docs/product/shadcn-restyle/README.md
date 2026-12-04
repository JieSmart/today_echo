# UI 迁移到 shadcn_ui（中性无蓝版）

- 想法原话：「改UI 使用 shadcn/ui flutter 版本，然后 使用 better-layout」「蓝色不要了，还是，使用 product-loop 配合 甘特图」
- 日期：2026-12-03 起
- 终点：用户打开今日回响，看到一套统一、干净的中性 shadcn 界面，从录音、归置、总结到搜索、留存的整条主线照常走通（macOS + Android）。

## 本轮做到哪一步
进行中（阶段 0 已完成，进入阶段 1）

## 关键决定
- 2026-12-03：包选 `shadcn_ui 0.61.2`（Flutter 版 shadcn/ui 的事实标准，984 likes / 月下载 10.6 万；shad/shadcn_flutter 均因社区或风格差异落选）。
- 2026-12-03：视觉走纯 shadcn 中性风；**蓝色全部移除**，录制/选中/实时状态用前景色与灰阶层级表达；唯一彩色为 shadcn destructive 红（删除/错误）；青瓷/青灰也一并退役；说话人改为 5 级中性灰。
- 2026-12-03：HUD 保留原生 NSVisualEffectView 毛玻璃与透明窗机制，只换内部内容。
- 2026-12-03：字体 UI 无衬线（Geist + PingFang/Noto Sans CJK 回退），品牌/页标题/日期保留 NotoSerifSC，数字 JetBrainsMono 等宽。
- 2026-12-03：升级 gpt_markdown 至 ^1.4.1（已改用 material_ui，与 ShadApp 同底座，免 Material 桥）。
- 2026-12-03：遵守 Git 铁律，不 commit/push；全部改动落 worktree `.worktrees/wt_shadcn`（分支 `restyle/shadcn-ui`），走 product-loop 单模块路径。

## 产物索引
- STATE.md — 进度与闸门
- ENV.md — 本机能力盘点
- STACK.md — 技术栈与命令
- TEAM.md — 专家身份卡
- RESEARCH.md — 包选型与布局要点（阶段 1）
- AUDIT.md — 现有产品闭环体检（阶段 2）
- PRODUCT.md — 本轮产品定义（阶段 2）
- PLAN.md — 已批准计划摘要（阶段 2）
- UI.md — shadcn 中性规范（阶段 3）
- TECH.md — 模块边界与批次（阶段 4）
- WALKTHROUGH.md — 走查记录（阶段 5）
- BACKLOG.md — 以后再说
- `.progress-server.json` / `.agent-events.jsonl` — 看板与甘特运行时

## 结果
（交付时补：一句话结论 + 没能验证的环节）
