# textSelectionColorOf

从颜色方案计算选中文本背景色。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/text_selection_controls.dart#L14)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`textSelectionColorOf`。

## 返回值
使用 `colorScheme.primary`，浅色主题透明度为 0.2，深色主题为 0.35。用于和 Prism 输入框或选择区域保持一致。

```dart
final selection = prism.textSelectionColorOf(prism.Theme.of(context).colorScheme);
```
