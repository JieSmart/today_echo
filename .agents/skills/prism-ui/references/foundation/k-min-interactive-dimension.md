# kMinInteractiveDimension

交互控件建议采用的最小尺寸常量

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/theme_data.dart#L11)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

值为 48 逻辑像素，可作为宽高约束的下限。紧凑按钮与显式 tap target 的选择仍由组件布局负责。

```dart
const minimum = BoxConstraints(
  minWidth: prism.kMinInteractiveDimension,
  minHeight: prism.kMinInteractiveDimension,
);
```
