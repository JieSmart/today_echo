# ActivityPresence

向页面级加载指示器传递切换动画进度。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/loading.dart#L11)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ActivityPresence`、`ActivityPresence.maybeOf`。

## 作用域

必传 `animation` 和 `child`。`ActivityIndicator.page` 会读取最近的作用域，在页面由加载态切换出去时随该动画收回绘制。普通子组件可以忽略该作用域。通过 `maybeOf(context)` 读取，未找到时返回 `null`。

```dart
prism.ActivityPresence(animation: pageTransition, child: page)
```
