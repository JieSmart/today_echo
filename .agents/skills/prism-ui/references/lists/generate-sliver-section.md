# generateSliverSection

生成只构建可视行的列表区段 sliver。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/list.dart#L187)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`generateSliverSection<T>`。

## 惰性构建

`items`、`itemBuilder` 必传，`itemBuilder` 只接收当前对象。空列表返回空 sliver。非空区段由标题适配器、[`SliverPrismList`](sliver-prism-list.md) 和可选尾注组成，每行会带上 [`ItemPositionProvider`](../foundation/item-position-provider.md)。`title`、`actions`、`footer` 与 [`generateSection`](generate-section.md) 对应。

```dart
generateSliverSection(
  title: '下载中',
  items: downloads,
  itemBuilder: (item) => prism.DecorationListItem(title: Text(item.name)),
)
```
