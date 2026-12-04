# ScaffoldBar

在应用栏内容外层放置监听重建、顶部浮层和加载指示条。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scaffold.dart#L214)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ScaffoldBar`。

## 参数

`isCompact` 决定是否采用 sheet 紧凑高度和浮动渐隐头部。`listenable` 变化时调用 `builder`，`loading` 控制应用栏下沿的加载指示，`backgroundColor` 提供渐隐底色。

```dart
prism.ScaffoldBar(
  isCompact: false,
  listenable: controller,
  loading: isSaving,
  builder: (context) => const prism.AppBar(title: Text('首页')),
)
```
