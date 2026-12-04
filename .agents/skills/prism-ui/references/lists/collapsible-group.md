# CollapsibleGroup

描述一个折叠分组的标识、标题、条目数量和标题附加内容。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/collapsible_section.dart#L52)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`CollapsibleGroup`。

## 字段

`key` 用来关联分组展开状态，应在分组重新排序或更新时保持稳定且在组间唯一。`label` 与 `itemCount` 提供标题和计数。可选 `leading` 只有布局宽度大于零时才占用标题前间距，`trailing` 提供标题尾部内容。见 [`SliverCollapsibleGroups`](sliver-collapsible-groups.md)。
