# FadeScaleBox

在子组件替换时同时过渡透明度与缩放比例。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_box.dart#L66)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FadeScaleBox`。

## 切换参数

必传 `child`，`alignment` 默认居中。组件以键或类型识别替换，对切换组件使用带回弹的曲线，缩放补间起始值为 `0.4`，结束值为 `1.0`。实现直接使用 300 毫秒时长，需要服从减少动态效果时可由上层选择静态内容。

```dart
prism.FadeScaleBox(child: Text(badge, key: ValueKey(badge)))
```
