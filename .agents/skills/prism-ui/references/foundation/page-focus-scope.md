# PageFocusScope

为一页建立独立的焦点范围与边界行为

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/focus.dart#L17)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`PageFocusScope`。

## 用法

用 `child` 包裹页面焦点区域。其 scope 节点设置为向父 scope 交接遍历边界，dispose 时释放节点。
