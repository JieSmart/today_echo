# showFormSheet

在移动设备以底部 sheet、宽屏以居中表单卡片打开编辑流程。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet.dart#L110)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`showFormSheet<T>`。

## 路由行为

接受 `context`、`builder` 和可选 [`SheetProps`](sheet-props.md)。移动端使用 sheet navigator 的底部 sheet，宽屏使用可点外部关闭的表单 route。需要 [`UiLocalizations`](../foundation/ui-localizations.md) 中的 `close` 文案作为无障碍 barrier 标签。关闭结果可为空。
