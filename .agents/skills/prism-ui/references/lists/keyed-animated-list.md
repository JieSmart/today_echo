# KeyedAnimatedList

逐行惰性构建列表，并按键为增删和移位播放动画。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/keyed_animated_list.dart#L14)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`KeyedAnimatedList`。

## 数据更新

传入 `items`、稳定且唯一的 `keyOf` 和接收对象的 `itemBuilder`。用新的 `List` 实例提交更新，数据首次出现时直接显示。插入项展开淡入，删除项收拢后移除，保留项可从原位置滑入。更新期间再次提交会先结束未完成的增删过渡，单轮增删超过 50 项时整批直接替换。

可选 `separator` 放在相邻行之间，`controller`、`padding`、`scrollCacheExtent` 传给内部 [`PrismListView`](prism-list-view.md)。`duration` 默认 300 毫秒，`estimatedItemExtent` 默认 `64.0`。

```dart
prism.KeyedAnimatedList<String>(
  items: messages,
  keyOf: (message) => message,
  itemBuilder: (_, message) => Text(message),
  separator: const SizedBox(height: 8),
)
```
