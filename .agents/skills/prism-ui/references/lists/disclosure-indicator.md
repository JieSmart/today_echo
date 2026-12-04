# DisclosureIndicator

提供与排序把手等宽的行尾进入箭头。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sortable.dart#L115)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`DisclosureIndicator`。

## 尺寸

无参数常量构造，占用 [`kMinInteractiveDimension`](../foundation/k-min-interactive-dimension.md) 的方形区域并在中心绘制向右箭头。适合普通模式下的详情入口，确保切换排序态时尾部中心不移动。

```dart
const prism.DisclosureIndicator()
```
