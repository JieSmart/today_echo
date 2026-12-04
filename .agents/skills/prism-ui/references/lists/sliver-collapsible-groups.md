# SliverCollapsibleGroups

在一个惰性 sliver 列表中显示多个可独立折叠的分组。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/collapsible_section.dart#L74)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SliverCollapsibleGroups`。

## 构建与开合

必传 `groups` 和 `itemBuilder(context, group, index)`，其中 `group` 是当前分组下标，`index` 是组内行号。默认分组折叠且可独立开合，根据 `CollapsibleGroup.key` 保持切换状态。`initiallyExpanded` 提供默认展开基准，`collapsible: false` 显示全部组。

稳定状态由惰性列表构建标题和行。开合期间构建屏高范围内的一段行来播放过渡，`estimatedItemExtent` 默认为 `64.0`，估值还会影响淡入次序。

```dart
prism.SliverCollapsibleGroups(
  groups: [prism.CollapsibleGroup(key: 'inbox', label: '收件箱', itemCount: names.length)],
  itemBuilder: (_, group, index) => Text(names[index]),
)
```
