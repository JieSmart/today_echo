# sheetScrollController

按所在页面环境创建可交给滚动视图的控制器

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L250)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`sheetScrollController`。

## 参数与用法

接收 `BuildContext` 和可选 `initialScrollOffset`，默认 0。sheet 页面使用 scope 提供的控制器，其他页面采用带初始像素范围处理的控制器。调用方仍负责 dispose 返回控制器。

```dart
final controller = prism.sheetScrollController(context);
```
