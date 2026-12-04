# BarItemPresence

让栏位内容随 Prism 卡片路由过渡保留占位并进入浮层。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/bar_item_presence.dart#L97)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`BarItemPresence`、`BarItemPresence.held`、`BarItemPresence.title`、`BarItemPresence.foot`、`BarItemPresence.of`、`BarItemPresence.filledOf`。

## 选用栏位

每个构造方式都必传 `child`。默认构造适用于工具栏按钮，`.held` 适用于缩放期间需要留在原位并淡出的栏，`.title` 用于随推入移动且在缩放时原位淡化的标题，`.foot` 用于推入时随页移动、缩放时留位的底部玻璃。过渡读取最近的 [`CardRouteMixin`](../navigation/card-route-mixin.md)，浮层由 `Overlay` 提供。普通路由中内容保持正常显示。

子树可用 `of(context)` 获取呈现动画，或用 `filledOf(context)` 获取是否应保持填充的可监听值，两者离开作用域后均返回 `null`。需要在相同栏位交换图标时，参见 [`BarItemGlyph`](bar-item-glyph.md)。

```dart
prism.BarItemPresence.title(child: const Text('本周记录'))
```
