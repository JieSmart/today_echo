# SheetProvider

暴露当前 sheet 类型、嵌套弹出和关闭回调

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L133)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SheetProvider`、`SheetProvider.of`。

## 参数与用法

泛型 `T` 对应嵌套 navigator 的返回值。必填 `type` 与 `child`，可选 `nestedNavigatorPop` 接收可空结果，`onClose` 表示关闭 sheet 的动作。`copyWith` 要求提供新的 `child`，未指定的字段沿用旧值。`of(context)` 返回最近 provider。

`safeNestedPop` 执行内部 pop 语义，关闭整个 sheet 时调用 `onClose`。
