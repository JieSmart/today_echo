# MeasureScope

将共享的 `Measure` 实例放入继承作用域供列表布局读取。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/measure.dart#L90)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`MeasureScope`、`MeasureScope.of`。

## 查找方式

必传 `measure` 和 `child`。`MeasureScope.of(context)` 默认建立依赖，传 `listen: false` 只读取当前作用域。没有祖先作用域时会触发断言。[`PrismApp`](../navigation/prism-app.md) 根据文本缩放自动创建并更新该作用域。

```dart
final measure = prism.MeasureScope.of(context, listen: false);
```
