# appBarActionInset

返回应用栏填充按钮距离栏边缘的布局 inset。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scaffold.dart#L442)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`appBarActionInset`。

## 参数

`compact` 为真时返回紧凑布局间距，否则返回常规宽度间距。

```dart
final inset = prism.appBarActionInset(context.isMobileView);
```
