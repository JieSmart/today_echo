# PageTransitionSwitcherLayoutBuilder

定义如何排列当前与仍在退出的过渡组件。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/fade_through.dart#L31)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 回调输入

接收 `List<Widget> entries`，其中每项已封装过渡并带内部键。列表可能为空，快速切换时可能同时保留多个退出项。默认策略是居中叠放，见 `PageTransitionSwitcher.defaultLayoutBuilder`。
