# sheetSearchMinItemCount

给出搜索字段用于列表筛选的建议最小条目数。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/search_field.dart#L15)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 使用
值为 `10`，表示少于此数量的条目通常无需加入搜索框。该常量本身不控制组件显隐，由调用方据此决定是否显示搜索。

```dart
if (items.length >= prism.sheetSearchMinItemCount) const prism.SearchField()
```
