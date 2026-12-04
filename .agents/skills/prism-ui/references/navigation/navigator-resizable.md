# NavigatorResizable

让 Navigator 的外框随当前路由页面内容尺寸变化。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator_resizable.dart#L36)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`NavigatorResizable`。

## 环境与用法

包装需要按内容调整尺寸的 Navigator。其子页面路由还需混入 [`ResizableNavigatorRouteMixin`](resizable-navigator-route-mixin.md) 并在页面上调用 `resizableContent`。尺寸过渡会跟随 push、pop 和拖动返回。

```dart
prism.NavigatorResizable(child: Navigator(pages: pages, onPopPage: onPopPage))
```
