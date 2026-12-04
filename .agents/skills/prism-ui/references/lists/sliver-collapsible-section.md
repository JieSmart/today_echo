# SliverCollapsibleSection

在 sliver 滚动视图中显示一个带标题和计数的折叠列表区段。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/collapsible_section.dart#L21)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SliverCollapsibleSection`。

## 参数

传入 `label`、`itemCount` 和按索引构建行的 `itemBuilder`，放入 `CustomScrollView.slivers`。默认可折叠且初始展开。`collapsible: false` 强制打开并停用标题切换。行组件可读取分组位置，用于显示首尾圆角。

```dart
CustomScrollView(slivers: [
  prism.SliverCollapsibleSection(
    label: '历史归档',
    initiallyExpanded: false,
    itemCount: files.length,
    itemBuilder: (_, index) => Text(files[index]),
  ),
])
```
