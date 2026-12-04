# sheetNavigatorOf

查找 sheet 外层负责呈现该 sheet 的 Navigator。

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/sheet_navigator.dart#L13)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

公开入口：`sheetNavigatorOf`。

## 用途

从嵌套 sheet 页面中向外回溯到真正承载 modal sheet 的 Navigator。上下文必须在某个 Navigator 内。
