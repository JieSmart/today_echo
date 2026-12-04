# CollapsibleHeader

显示分组标题、计数和随展开进度转动的箭头。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/collapsible_section.dart#L261)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`CollapsibleHeader`。

## 自定义标题

`label`、`count`、`unfold` 必传。`unfold` 从 `0` 到 `1` 时，箭头从侧向旋转到向下。`onToggle` 启用点击、键盘激活、焦点提示和展开语义。`leading` 与 `trailing` 可布置补充信息。也可由 [`SliverCollapsibleGroups`](sliver-collapsible-groups.md) 自动构建。

```dart
prism.CollapsibleHeader(
  label: '归档', count: 4, unfold: unfoldAnimation, onToggle: toggleArchive,
)
```
