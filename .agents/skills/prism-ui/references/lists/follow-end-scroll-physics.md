# FollowEndScrollPhysics

在列表跟随末尾时把新增内容的视口位置留在末端。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/scroll_behavior.dart#L153)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`FollowEndScrollPhysics`、`FollowEndScrollPhysics.isAtEnd`。

## 跟随回调

必传 `isFollowing`，可选 `parent`。当旧尺寸已在末尾且回调返回真时，新尺寸直接选择新的 `maxScrollExtent`。其他情况沿用 [`NextClampingScrollPhysics`](next-clamping-scroll-physics.md) 的调整。静态方法 `isAtEnd(metrics)` 使用精度容差判断是否在末端。

```dart
physics: prism.FollowEndScrollPhysics(
  isFollowing: () => followsNewest,
)
```
