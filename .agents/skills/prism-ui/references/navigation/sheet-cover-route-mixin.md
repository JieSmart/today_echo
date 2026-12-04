# SheetCoverRouteMixin

将进入 sheet 的转场动画传给被覆盖的 route。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet_navigator.dart#L27)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用途

用于 TransitionRoute 子类，使下面页面或 sheet 能在新 sheet 进入时执行退让动画。route 生命周期结束后自动解除动画关系。
