# measureAtRest

在同步执行闭包期间让卡片转场测量按静止状态计算。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/page_transition.dart#L76)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`measureAtRest<T>`。

## 示例

```dart
final size = prism.measureAtRest(() => renderBox.size);
```
