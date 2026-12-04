# AppInputBorder

以连续超椭圆圆角绘制输入框边框

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/shape.dart#L110)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AppInputBorder`。

## 参数与用法

构造器可传 `borderSide` 和 `borderRadius`，默认使用 `AppRadius.md`。它是 outline 型 [`InputBorder`](../controls/input-border.md)，支持复制、缩放、绘制和插值。

```dart
const border = prism.AppInputBorder(borderRadius: prism.AppRadius.sm);
```
