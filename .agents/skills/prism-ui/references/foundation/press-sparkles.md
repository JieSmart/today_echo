# PressSparkles

管理按压时产生的短暂粒子并将其绘制到画布

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/press_sparkle.dart#L8)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法与限制

`start(origin, vsync:, timing:)` 创建一段 sparkle，origin 可空，timing 用于尊重系统动画偏好。`paint` 在 shader 已载入后绘制，未载入时当前帧不画。`clear` 立即释放全部粒子，使用完毕需 dispose。

```dart
final sparkles = prism.PressSparkles();
sparkles.start(origin, vsync: this, timing: context.motionDuration);
```
