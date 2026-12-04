# FadeScaleEnterBox

在子树首次挂载时播放一次淡入和缩放。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_box.dart#L100)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FadeScaleEnterBox`。

## 生命周期

必传 `child`，内部提供 300 毫秒动画。相同状态对象后续更新时维持已入场状态。若需为另一项重播，可为盒子更换键。启用减少动态效果时直接显示子树，测试覆盖了这一分支的静止状态。

```dart
prism.FadeScaleEnterBox(key: ValueKey(noticeId), child: notice)
```
