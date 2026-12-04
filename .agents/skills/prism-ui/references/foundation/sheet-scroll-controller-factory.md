# SheetScrollControllerFactory

创建带初始滚动偏移的 sheet 页面控制器

[组件索引](../components.md) · [固定版本源码](https://github.com/chen08209/prism_ui/blob/6c47901cc80b5325bdb9650579ca2e000a60b39e/lib/inherited.dart#L247)

导入：`import 'package:prism_ui/prism_ui.dart' as prism;`

## 用法

函数接收命名参数 `initialScrollOffset` 并返回 `ScrollController`。sheet 内每个 route 应获得独立控制器，避免共用控制器触发 scrollbar 的单一位置约束。
