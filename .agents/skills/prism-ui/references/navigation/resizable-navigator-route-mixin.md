# ResizableNavigatorRouteMixin

为拖动返回路由添加尺寸报告和页面尺寸过渡支持。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigator_resizable.dart#L77)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用途

应用到继承 `DragBackRouteMixin<T>` 的 Route。`resizableContent(child)` 包裹页面内容，路由生命周期中自动与祖先 [`NavigatorResizable`](navigator-resizable.md) 注册。每个当前页的可测量内容应放在边界中。
