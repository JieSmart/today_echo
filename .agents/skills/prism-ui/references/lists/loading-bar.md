# LoadingBar

在页面顶栏下方绘制不占布局空间的循环加载条。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/loading.dart#L336)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`LoadingBar`。

## 活跃状态

`active` 必传。关闭时组件树中没有绘制器，开启时从边缘伸出并循环运行。状态切换使用进入 240 毫秒和退出 200 毫秒的过渡，`extent` 为固定的 `3.0` 逻辑像素，适合通过定位覆盖在页面内容上方。组件忽略指针事件。

```dart
Positioned(top: 0, left: 0, right: 0, child: prism.LoadingBar(active: loading))
```
