# ListHeader

渲染列表区段的标题、说明、尾部内容和操作按钮。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list.dart#L31)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`
图标另需：`import 'package:prism_ui/icons/icons.dart' as icons;`

公开入口：`ListHeader`。

## 区段布局

`title` 必传，`caption` 可放在标题下方，`trailing` 放在操作区前，`actions` 最多前两个按钮会合并为按钮组。`padding` 默认由主题提供，标题最多两行并省略溢出。组件在 [`MeasureScope`](measure-scope.md) 中测量标题高度，使有无操作时的垂直位置保持一致。

```dart
import 'package:prism_ui/icons/icons.dart' as icons;

prism.ListHeader(
  title: '最近项目',
  caption: '按更新时间排序',
  actions: [
    prism.IconButtonData(glyph: icons.Glyphs.more, onPressed: addItem),
  ],
)
```
