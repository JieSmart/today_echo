# SkeletonPill

绘制指定尺寸并与其他占位同步呼吸的骨架胶囊。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/skeleton.dart#L41)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`SkeletonPill`。

## 动画

`width` 与 `height` 必传。动画从墙上时钟对齐，不同时间挂载的占位仍保持同一脉冲相位。颜色取主题最高表面容器色，减少动态效果时停止在静态外观。组件排除语义。

```dart
const prism.SkeletonPill(width: double.infinity, height: 20)
```
