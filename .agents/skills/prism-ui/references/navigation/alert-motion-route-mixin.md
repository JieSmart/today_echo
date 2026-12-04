# AlertMotionRouteMixin

为 PopupRoute 提供弹窗缩放转场和玻璃遮罩动画。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/dialog.dart#L100)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 扩展

自定义 route 可覆盖 `scaleOrigin` 决定弹窗从何处放大，`onBarrierDismiss` 接管遮罩点击。标准弹窗使用 404 毫秒弹簧动画。
