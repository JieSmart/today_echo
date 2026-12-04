# FadeScaleEnterTransition

用外部动画将子组件淡入并从七成尺寸放大到原尺寸。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_box.dart#L203)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FadeScaleEnterTransition`。

## 动画输入

传入标准 `0` 到 `1` 的 `animation`，可选 `child`。透明度在前 30% 的进度完成，缩放继续减速到完整尺寸。可直接复用页面动画，或交给 [`FadeScaleEnterBox`](fade-scale-enter-box.md) 创建一次性控制器。

```dart
prism.FadeScaleEnterTransition(animation: entrance, child: preview)
```
