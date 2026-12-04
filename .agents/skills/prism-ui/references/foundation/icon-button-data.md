# IconButtonData

保存图标按钮展示、点击、提示与加载选择状态

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/models.dart#L8)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`IconButtonData`。

## 字段

`glyph` 与可空 `onPressed` 必填，`tooltip` 可选，`isLoading` 默认 false。`isSelected` 非空时表示切换按钮并携带选中状态。此数据类经 Freezed 生成值相等与 copyWith 行为。
