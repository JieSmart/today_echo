# MemoBuilder

在输入逐项相等时保留已构建的组件。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/builder.dart#L50)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`MemoBuilder`。

## 缓存失效

必传 `inputs` 和 `builder`。输入逐项以相等性比较，构建上下文的继承依赖发生变化或热重载也会清空缓存。将回调捕获的外部值列入 `inputs`，用新的输入列表表达更新。单独改变回调身份会沿用原缓存。

```dart
prism.MemoBuilder(inputs: [label], builder: (_) => Text(label))
```
