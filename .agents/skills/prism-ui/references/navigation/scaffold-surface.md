# ScaffoldSurface

从当前 sheet 环境概括页面表面类型及紧凑布局属性。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scaffold.dart#L24)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`ScaffoldSurface.of`。

## 用途

通过 `ScaffoldSurface.of(context)` 读取 `provider`、`isModal`、`isCompact` 与 `hasDragHandle`，供自定义 scaffold 或应用栏选择布局。

## 示例

```dart
final surface = prism.ScaffoldSurface.of(context);
if (surface.hasDragHandle) {
  return const prism.SheetDragHandle();
}
```
