# generateSection

生成带标题、分组行、操作按钮和尾注的普通列表区段。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list.dart#L168)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`generateSection`。

## 参数

`items` 必传，空列表会省略标题、间距和尾注。传 `title` 时使用 [`ListHeader`](list-header.md)，省略时使用 [`ListSectionGap`](list-section-gap.md)。`actions` 传给标题，`footer` 在非空区段下方生成 [`ListFooter`](list-footer.md)。

```dart
generateSection(
  title: '收藏',
  items: favoriteRows,
  footer: '本地保存',
)
```
