# controlSingleActivator

生成遵循 macOS Command 和其他平台 Control 习惯的单键组合

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/keyboard.dart#L6)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`controlSingleActivator`。

## 参数与用法

接收触发键。macOS 使用 meta 修饰键，其他平台使用 control。

```dart
final selectAll = prism.controlSingleActivator(LogicalKeyboardKey.keyA);
```
