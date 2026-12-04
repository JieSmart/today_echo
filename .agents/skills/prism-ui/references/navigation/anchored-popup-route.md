# AnchoredPopupRoute

创建附着于控件或指针点的 popup route，负责定位、变形和关闭层。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/popup.dart#L147)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`AnchoredPopupRoute`。

## 参数

`builder` 构建 popup，`anchorOf` 延迟返回锚点矩形，`barrierLabel` 提供无障碍关闭名。`placement` 默认在锚点末端展开。`elevated` 表示源自 sheet 的提升表面。`sourceColor`、`sourceImage` 与 `bareSource` 描述展开来源外观。`modal` 默认 true，关闭时阻止并处理外部点击，false 时外部触摸传给页面且焦点保留。`avoid` 是有空间时应避开的矩形。
