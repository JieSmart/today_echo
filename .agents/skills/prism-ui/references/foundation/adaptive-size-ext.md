# AdaptiveSizeExt

按系统文字缩放温和调整控件尺寸

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/metrics.dart#L5)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

对 `num` 调用 `ap(context)`，缩放量为系统文字缩放偏离 1 的一半。`mAp(context)` 将该缩放上限限制为 1，适合间距和内边距保持不膨胀。

```dart
final iconSize = 20.ap(context);
final padding = 16.mAp(context);
```
