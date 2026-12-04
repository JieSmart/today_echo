# ActivityIndicator

显示与图标尺寸一致的循环加载弧线或页面加载插画。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/loading.dart#L28)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ActivityIndicator`、`ActivityIndicator.page`。

## 两种构造

默认构造可传 `size`、`color` 和 `semanticLabel`。省略 `size` 时读取环境 `IconTheme`，再省略时使用 Prism 图标默认尺寸。`.page` 使用空状态插画尺寸的 80%，适合页面首次加载，并读取 [`ActivityPresence`](activity-presence.md) 完成离场。`semanticLabel` 传入语义树，减少动态效果设置会停止视觉动画。

```dart
const prism.ActivityIndicator(size: 20, semanticLabel: '正在加载')
const prism.ActivityIndicator.page()
```
