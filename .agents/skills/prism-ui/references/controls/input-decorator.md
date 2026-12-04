# InputDecorator

独立布局输入内容周围的边框、图标、提示、错误和计数。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_field.dart#L329)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`InputDecorator`。

## 用法
必需 `decoration`，`child` 可空，通常传入编辑控件。`isFocused`、`isHovering`、`isEmpty` 描述当前状态；`expands` 使输入占据可用竖向空间；可指定基准样式和对齐。错误优先于 helper 文本，计数与说明在底部并列。若 decoration 为折叠模式，则不强加通常的最小字段高度。

```dart
prism.InputDecorator(
  decoration: const prism.InputDecoration(hintText: '标题'),
  isFocused: true,
  child: const prism.TextField(),
)
```
