# BarItemGlyph

为匹配栏位的图标播放原位缩放和淡化过渡。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/bar_item_presence.dart#L835)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`BarItemGlyph`。

## 栏位配合

将图标放入必选的 `child` 并置于默认构造的 [`BarItemPresence`](bar-item-presence.md) 下。同一导航器中，离场与入场栏位的静止矩形近乎重合，且双方都各有一个 `BarItemGlyph` 时，可以交接图标。若图标不同，旧图标缩小淡出，新图标放大淡入。超高质量液态玻璃主题下会叠加模糊。单独使用时直接呈现子组件。

```dart
prism.BarItemPresence(child: prism.BarItemGlyph(child: toolbarIcon))
```
