# Info

封装卡片信息标题的文本与可选图标。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/card.dart#L21)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`Info`。

## 字段

`label` 为必选字符串，`glyph` 为可选 [`Glyph`](../foundation/glyph.md)。需要自行构造或引用 Prism 图标时，额外导入 `package:prism_ui/icons/icons.dart`。显示方式见 [`InfoHeader`](info-header.md)。
