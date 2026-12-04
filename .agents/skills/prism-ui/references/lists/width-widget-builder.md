# WidthWidgetBuilder

定义接收构建上下文和最大可用宽度的组件构建函数。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/builder.dart#L4)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 回调输入

参数依次为 `BuildContext` 和 `double width`，返回一个 `Widget`。宽度来自父约束的 `maxWidth`，支持无限宽约束的调用方需要处理 `width.isFinite` 为假的情况。见 [`WidthBuilder`](width-builder.md)。
