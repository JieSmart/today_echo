# 调研：UI 从 Prism 迁到 shadcn_ui（Flutter 版）

日期：2026-12-03
说明：本调研在方案阶段由总指挥完成（含 pub.dev API、源码解包与官方文档），结论已用于 plan mode 拍板。

## 结论（先看这里）

- **推荐做法**：用 `shadcn_ui 0.61.2`（nank1ro）替换 `prism_ui`，配 `material_ui ^1.11.1`（shadcn_ui 0.60 起的 Material/Cupertino 底座），`gpt_markdown` 升 `^1.4.1`；主题走 zinc 中性、无蓝；导航侧栏/dock 因库里没有对应物，由应用侧重建。
- **最值得借鉴的 3 点**：
  1. shadcn 的 token 体系（background/foreground/card/muted/accent/border/ring/destructive）比自研 glass token 更容易保持一致性；
  2. 官方首发就把「语义色」当规则（primary/secondary/destructive 变体），天然适合无蓝单色体系；
  3. shadcn_ui 的组件级主题（40+ `Shad*Theme`）可以只在 `ShadThemeData` 一处收口高度、圆角、输入框与弹窗。
- **要避开的坑**：ShadApp 会铺 `ColoredBox` 背景（HUD 必须显式 transparent）；没有 Sidebar/Dock/Skeleton/Spinner；Switch/Slider/Popover/Select 有构造断言；ShadApp 的主题切换有 200ms 插值。

## 同类与相邻产品（包）对比

| 方案 | 怎么解决同一问题 | 做得好的地方 | 用户抱怨/风险 | 来源 |
|---|---|---|---|---|
| **shadcn_ui 0.61.2**（nank1ro） | shadcn/ui 的 Flutter 一比一移植，组件源码级可定制 | 984 likes、月下载 106,623；组件覆盖 Accordion/Alert/Dialog/Sheet/Select/Tabs/ToggleGroup/Sonner 等；持续 248 个版本迭代 | 无 Sidebar/Dock/Skeleton/Spinner；依赖 `material_ui/cupertino_ui`（0.60 breaking） | https://pub.dev/packages/shadcn_ui |
| shadcn_flutter 0.0.55（sunarya-thito） | 主张「shadcn 生态」而非一比一移植 | 478 likes、月下载 38,315；纯 widgets 依赖；有 Material/Cupertino interop 包 | 风格不标准；其 README 自己推荐用 shadcn_ui 做默认 shadcn 风格 | https://pub.dev/packages/shadcn_flutter |
| shad 1.0.2（serverpod） | 高保真移植 + 8 套风格/16 配色，零 Material 依赖 | Flutter 3.41+ 兼容；组件多 | 18 likes、月下载 3,625，社区极小，文档与生态风险高 | https://pub.dev/packages/shad |
| Flutter 官方 material_ui 1.11.1 | Flutter 3.47 起把 Material/Cupertino 拆成独立包 | 官方维护；ShadApp 自动注入其本地化与 Theme | 旧 `flutter/material.dart` 依赖与 material_ui 类型不互通，需要迁移或桥 | https://pub.dev/packages/material_ui |

## 技术路线

| 方案 | 优点 | 缺点 | 成本/门槛 | 推荐度 | 来源 |
|---|---|---|---|---|---|
| shadcn_ui + 应用侧导航重建 | 组件最全、社区最大、主题收口清晰；可保持现有行为与断点 | 侧栏/dock 要自写；要处理 ShadApp 背景/构造断言 | 中 | ★★★★★ | pub.dev 数据 + 源码解包 |
| shadcn_flutter | 纯 widgets、无 Material 类型 | 非标准 shadcn 风格，迁移映射成本高 | 中 | ★★ | pub README |
| shad | 零 Material、风格多 | 生态小、长期维护风险 | 中高 | ★★ | pub.dev |
| 自研 shadcn 风格组件 | 完全可控 | 重复造轮子，组件覆盖与可访问性成本高 | 高 | ★ | 本项目 prism 的经验 |

## 普通用户的痛点（本次迁移必须盯住）

1. **状态辨识**：去掉蓝色后，录制/监听/处理中/已确认不能只靠色相区分，需要形状（实心点/细环/条纹）、文字层级与徽章变体补足；否则用户分不清机器是否在听。依据：现有 `DESIGN.md` 状态色语义 + better-layout「控件/内容可区分」。
2. **中英混排与数字跳动**：Geist 无中文字形，必须配 PingFang SC/Noto Sans CJK 回退；计时/时间戳必须等宽数字，否则读数跳动。依据：现有 `EchoFonts` 约定 + 本项目 35 处 `tabularFigures`。
3. **主题一致性**：prism 的 GlassMode/token 与页面裸色导致同一语义多处取色；迁移后页面只允许 `EchoTokens`/`EchoTextStyle`，否则新体系会重新碎片化。依据：本轮盘点（98 处 `ColorScheme.of`、29 处 `ButtonStyle`）。

## 风险：隐私、合规、平台限制、成本

- shadcn_ui 为 MIT；material_ui 为 Flutter 官方包；均不联网、不上传数据，隐私红线不变。
- HUD 透明窗依赖原生 NSVisualEffectView，shadcn_ui 不提供玻璃——保留原生层即可，不能改用 Flutter 模糊替代。
- Android 与 macOS 共用同一套 widget；桌面侧栏/dock 的几何常量需在应用侧保留，避免断点与命中回归。

## 建议新增的环节（交给产品经理决定）

| 环节 | 为什么需要 | 依据 |
|---|---|---|
| 应用图标去蓝 | 界面已无蓝，图标仍是蓝声纹会造成品牌与界面割裂 | `tool/gen_icons.py` 的 `WAVE_RGB #3B82F6` |
| 组件/token 展示页 | 迁移期对齐 token 与状态矩阵，减少走查返工 | shadcn design-system 实践 |

## 未查到 / 不确定

- shadcn_ui 没有官方 Sidebar/Dock；社区第三方导航块质量未逐一核验，本轮采用应用侧实现。
- ShadApp 在 transparent 根下的真实透明表现需 macOS 实机验证（widget 测试无法证明窗口透明）。
