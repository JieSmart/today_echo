# ElasticPressHandle

以全局坐标驱动 ElasticPress 的按压、拖动、释放和悬停状态。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/navigation_dock.dart#L504)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用途

由 `ElasticPress.maybeOf` 返回。调用 `press` 开始接触，`drag` 更新位置，`release` 结束按压，`hover` 切换悬停状态。正常情况下由 [`ElasticPress`](elastic-press.md) 内部手势维护。
