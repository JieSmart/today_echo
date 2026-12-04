# 本轮计划摘要（plan mode 已批准，2026-12-03）

- 目标：把「今日回响」全量 UI 从 Prism 液态玻璃迁到 shadcn_ui（Flutter 版），视觉改为纯 shadcn 中性、**无蓝**；产品行为与主线不变，macOS + Android 双端。
- 主线怎么走：打开 App → 隐私确认与麦克风/后台授权 → 自动监听与录音、实时字幕 → 停止后三分类归置 → 点击总结生成当日总结/周视图 → 搜索与留存 → 设置与模型配置 → HUD 常驻浮窗随时可看可停。
- 每步产出：
  - 阶段 0-2：轮次产物（STATE/ENV/STACK/TEAM/RESEARCH/AUDIT/PRODUCT/PLAN），进度看板与甘特可用；
  - 阶段 3：UI.md（无蓝 token/字体/状态矩阵/组件规范）+ 单页 token 展示稿；
  - 阶段 4：依赖替换（shadcn_ui 0.61.2、material_ui、gpt_markdown 1.4.1）、ShadApp 壳、主题与共享组件、导航侧栏/dock 重建、全部页面迁移、HUD 内容换皮、测试与图标去蓝；
  - 阶段 5：macOS 真机逐屏走查（亮/暗、600/840/1120/1536、textScale 2.0、HUD 透明/毛玻璃/置顶/拖动），修到主线与相关异常通过；
  - 阶段 6：一致性核对、最终复走与独立复检、交付说明。
- 不做什么：不改产品行为/交互流程/数据 schema/录音转写总结逻辑/托盘与窗口机制；不恢复玻璃档位；不引回 Material 页面组件；不做新功能；不 commit/push。
- 已拍板分歧：shadcn_ui（而非 shad/shadcn_flutter）；纯中性无蓝（唯一彩色 destructive 红）；HUD 保留原生玻璃只换内容；UI 无衬线 + 标题衬线；gpt_markdown 升 1.4.1；单 worktree、单模块流程、不 commit。
- 验收口径：`dart analyze` 零告警、`dart format` 无 diff、`apps/today_echo` 全量 `flutter test` 全绿；macOS 真机截图走查主线；better-layout 检查；无法实测项（Android 实机、RTL）明确标注。
